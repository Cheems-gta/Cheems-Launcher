"""Regenerate client-only loader profiles from pinned upstream installer archives."""
from pathlib import Path
from zipfile import ZipFile
import json, hashlib, urllib.request, re, sys
root = Path(__file__).resolve().parents[1]
pins = json.loads((root/'runtime/installers.json').read_text())
def path(coord):
    name, _, ext = coord.partition('@')
    group, artifact, version, *classifier = name.split(':')
    return '/'.join([group.replace('.','/'), artifact, version, '-'.join([artifact,version]+classifier)+'.'+(ext or 'jar')])
for key,(url,digest) in pins.items():
    if sys.argv[2:] and key not in sys.argv[2:]: continue
    game,loader=key.split('-')[:2]
    neo = loader=='neoforge'
    base = 'https://maven.neoforged.net/releases/' if neo else 'https://maven.minecraftforge.net/'
    assert url.startswith(base)
    installer = url[len(base):]
    jar = Path(sys.argv[1])/(key+'.jar')
    if not jar.exists(): urllib.request.urlretrieve(url,jar)
    assert hashlib.sha256(jar.read_bytes()).hexdigest()==digest
    with ZipFile(jar) as z:
        a,v=[json.loads(z.read(k+'.json')) for k in ('install_profile','version')]
    assert game==a['minecraft'],key
    print(key,flush=True)
    url=re.search(r"GameVersion\('"+re.escape(game)+r"'.*?url: '([^']+)'",(root/'cheems_ui/lib/catalog.dart').read_text(),re.S)[1]
    cached=jar.parent/(game+'.json')
    if not cached.exists(): urllib.request.urlretrieve(url,cached)
    data=cached.read_bytes()
    assert hashlib.sha1(data).hexdigest() in url
    embedded_loader = not neo and game.split('.')[:2] in (['1','13'],['1','14'],['1','15'],['1','16'])
    game_info=json.loads(data)
    assert game_info['id']==game
    if embedded_loader:
        assert game_info['javaVersion']['majorVersion']==8
        assert v['inheritsFrom']==game and v['mainClass']=='cpw.mods.modlauncher.Launcher'
        assert v['arguments']['game'][v['arguments']['game'].index('--fml.mcVersion')+1]==game
    else:
        mapping=game_info['downloads']['client_mappings']
    values={k:path(x['client'][1:-1]) for k,x in a['data'].items() if x['client'].startswith('[')}
    values.update(BINPATCH=installer+'.lzma',MINECRAFT_JAR=f'../versions/{game}/{game}.jar')
    def resolve(x):
        if x=='{MCP_VERSION}': return a['data']['MCP_VERSION']['client'].strip("'")
        if x=='{ROOT}/libraries/': return './'
        if x.startswith('{'): return values[x[1:-1]]
        if x.startswith('['): return path(x[1:-1])
        return x
    processors=[]
    for proc in a['processors']:
        if 'client' not in proc.get('sides',['client']) or 'DOWNLOAD_MOJMAPS' in proc['args']: continue
        processors.append(dict(cp=list(dict.fromkeys(map(path,[proc['jar']]+proc['classpath']))),args=list(map(resolve,proc['args']))))
    files={installer:[base+installer,jar.stat().st_size,digest]}
    embedded={}
    if not embedded_loader:
        files[values['MOJMAPS']]=[mapping['url'],mapping['size'],mapping['sha1']]
    for item in a['libraries']+v['libraries']:
        info=item['downloads']['artifact']
        assert path(item['name'])==info['path'],item
        if not info['url']:
            if embedded_loader:
                name=info['path']
                assert name in [path(a['path']),path(a['path']+':universal')]
                with ZipFile(jar) as z:
                    raw=z.read('maven/'+name)
                assert len(raw)==info['size'] and hashlib.sha1(raw).hexdigest()==info['sha1']
                embedded[name]=hashlib.sha256(raw).hexdigest()
            else:
                assert info['path']==values['PATCHED']
            continue
        source=info['url']
        if embedded_loader and source.startswith('https://files.minecraftforge.net/maven/'):
            # The former Maven endpoint redirects. Preserve the installer size and digest.
            source=base+source.removeprefix('https://files.minecraftforge.net/maven/')
        files[info['path']]=[source,info['size'],info['sha1']]
    flags=v['arguments'].get('jvm',[])
    modules=flags[flags.index('-p')+1].replace('${library_directory}/','').split('${classpath_separator}') if '-p' in flags else []
    cp=[path(l['name']) for l in v['libraries'] if path(l['name']) not in modules and l['downloads']['artifact']['url']]
    result=dict(game=game,loader='neoforge' if neo else 'forge',files=files,installer=installer,
        main=v['mainClass'],addClient=any(not l['downloads']['artifact']['url'] for l in v['libraries']),
        outputs=[values[k] for k in ('PATCHED','MC_EXTRA') if k in values],processors=processors,classpath=cp,
        modules=modules,arguments=v['arguments']['game'],properties=[s.replace('${version_name}',game) for s in flags if s.startswith(('-DignoreList','-DmergeModules'))])
    result['jvm']=[s for s in flags if s.startswith(('java.base/', 'jdk.naming.'))]
    early_modules = not neo and (game in ('1.18','1.18.1') or key == '1.18.2-forge-40.2.9')
    if embedded_loader or early_modules or game=='1.17.1':
        if embedded_loader:
            assert set(embedded)=={path(a['path']),path(a['path']+':universal')}
        # These old releases cannot parse Java 21 bytecode with ASM 6.2.
        # TypeTools 0.6.0 cannot resolve EventBus listeners on Java 21.
        # Only replace the runtime dependencies, not isolated processor inputs.
        overrides=json.loads((root/'runtime/forge-java21-pins.json').read_text())
        for i,old in enumerate(cp):
            if not (old.startswith('org/apache/logging/log4j/') or
                    embedded_loader and game!='1.16.5' and old.startswith(('org/ow2/asm/','net/jodah/typetools/'))): continue
            new,=[p for p in overrides if p.split('/')[:-2]==old.split('/')[:-2]]
            if new==old: continue
            cp[i]=new
            files[new]=overrides[new]
            if not any(old in p['cp'] for p in processors): del files[old]
    # These Forge clients load coremod scripts. Their coremod provider uses
    # JDK Nashorn, removed in Java 15. Reuse Forge's own Java 15+ pair.
    if embedded_loader and game in ('1.14.4','1.15','1.15.1','1.15.2','1.16.1','1.16.2','1.16.3'):
        previous,=[p for p in cp if p.startswith('net/minecraftforge/coremods/')]
        assert all(previous not in proc['cp'] for proc in processors)
        modern=json.loads((root/'cheems_ui/assets/forge/1.16.5-forge.json').read_text())
        pair=[p for p in modern['classpath'] if p.startswith(('net/minecraftforge/coremods/',
                                                             'net/minecraftforge/nashorn-core-compat/'))]
        assert len(pair)==2 and not set(pair).intersection(cp)
        cp[cp.index(previous):cp.index(previous)+1]=pair
        del files[previous]
        for p in pair:
            files[p]=modern['files'][p]
        for p,info in overrides.items():
            if p.startswith(('org/ow2/asm/asm-util/','org/ow2/asm/asm-analysis/')) and p not in cp:
                cp.append(p)
                files[p]=info
    if embedded_loader:
        result.update(embedded=embedded,bootstrap=path(a['path']),addClient=False,
            jvm=[flag.split('=',1)[1] for flag in flags if flag.startswith(('--add-exports=','--add-opens='))],
            outputSha1=[a['data'][k]['client'].strip("'") for k in ('PATCHED_SHA','MC_EXTRA_SHA')])
    if not neo and game in ('1.16.3','1.16.4'):
        # ModLauncher 8.0.x assumes the pre-Java 17 ManifestEntryVerifier
        # constructor. Keep JAR verification enabled using Forge's 8.1.3.
        modern=json.loads((root/'cheems_ui/assets/forge/1.16.5-forge.json').read_text())
        old,=[p for p in cp if p.startswith('cpw/mods/modlauncher/')]
        new,=[p for p in modern['classpath'] if p.endswith('/modlauncher-8.1.3.jar')]
        assert not any(old in proc['cp'] for proc in processors)
        cp[cp.index(old)]=new
        del files[old]
        files[new]=modern['files'][new]
        result['jvm']=['java.base/sun.security.util=ALL-UNNAMED','java.base/java.util.jar=ALL-UNNAMED']
    if key in ('1.19.2-forge-43.2.14', '1.19.4-forge-45.1.0', '1.20.1-forge-47.2.18', '1.20.4-forge-49.0.31', '1.21.1-forge-52.0.16', '1.21.11-forge-61.0.8', '1.21.3-forge-53.0.25', '1.21.4-forge-54.0.34'):
        assert v['inheritsFrom']==game and len(result['outputs']) in (1,2)
        result['outputSha1']=[a['data'][k]['client'].strip("'") for k in ('PATCHED_SHA','MC_EXTRA_SHA')[:len(result['outputs'])]]
    if game=='1.17.1' and loader=='forge':
        # Forge 1.17.x build.gradle deliberately omits PATCHED from processor
        # outputs because Vignette writes entries in worker completion order.
        # Pin the reference created with --stable independently of the Android sorter.
        assert v['inheritsFrom']==game and v['mainClass']=='cpw.mods.bootstraplauncher.BootstrapLauncher'
        assert len(processors)==5 and processors[3]['cp'][0]==path('net.minecraftforge.lex:vignette:0.2.0.16')
        assert a['processors'][-3]['outputs']=={'{MC_SLIM}':'{MC_SLIM_SHA}','{MC_EXTRA}':'{MC_EXTRA_SHA}'}
        assert not a['processors'][-1].get('outputs')
        assert '--jar-out' in processors[3]['args']
        stable=json.loads((root/'runtime/forge-117-stable.json').read_text())[key]
        assert re.fullmatch('[0-9a-f]{64}',stable)
        result['outputs'].append(values['MC_SLIM'])
        result['outputDigests']=[stable]+[a['data'][k]['client'].strip("'") for k in ('MC_EXTRA_SHA','MC_SLIM_SHA')]
    if early_modules or game == '1.18.2':
        assert loader == 'forge' and v['inheritsFrom']==game and v['mainClass']=='cpw.mods.bootstraplauncher.BootstrapLauncher'
        assert v['arguments']['game'][v['arguments']['game'].index('--fml.mcVersion')+1]==game
        assert len(processors)==5 and len(result['outputs'])==2
        result['outputSha1']=[a['data'][k]['client'].strip("'") for k in ('PATCHED_SHA','MC_EXTRA_SHA')]
    assert all(k in files for k in cp+modules+sum([p['cp'] for p in processors],[]))
    (root/f'cheems_ui/assets/forge/{key}.json').write_text((json.dumps(result,indent=1) if key.count('-')==1 else json.dumps(result,separators=(',',':')))+'\n')
