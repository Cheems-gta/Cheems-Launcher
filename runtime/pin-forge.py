"""Regenerate client-only loader profiles from pinned upstream installer archives."""
from pathlib import Path
from zipfile import ZipFile
import json, hashlib, urllib.request, re, sys
root = Path(__file__).resolve().parents[1]
pins = [
 ('neo','net/neoforged/neoforge/21.1.172/neoforge-21.1.172','3fd19389ffc21d528ce5411a7e650d09201c9d7c911578362a17fa94559eb894'),
 ('forge','net/minecraftforge/forge/1.20.1-47.4.0/forge-1.20.1-47.4.0','f3f57465e2cbdc328193f77ba7f0c94cb64405f31ed556753d9275e8bdc06e2c'),
 ('forge19','net/minecraftforge/forge/1.19.2-43.4.0/forge-1.19.2-43.4.0','13200fcc4b00959734cd7bb193cb4e5e6ea756635cdc9e61c23ec45ac632880e')]
def path(coord):
    name, _, ext = coord.partition('@')
    group, artifact, version, *classifier = name.split(':')
    return '/'.join([group.replace('.','/'), artifact, version, '-'.join([artifact,version]+classifier)+'.'+(ext or 'jar')])
for name, coord, digest in pins:
    neo = name == 'neo'
    base = 'https://maven.neoforged.net/releases/' if neo else 'https://maven.minecraftforge.net/'
    installer = coord+'-installer.jar'
    jar = Path(sys.argv[1])/(name+'.jar')
    if not jar.exists(): urllib.request.urlretrieve(base+installer,jar)
    assert hashlib.sha256(jar.read_bytes()).hexdigest()==digest
    with ZipFile(jar) as z:
        a,v=[json.loads(z.read(k+'.json')) for k in ('install_profile','version')]
    game=a['minecraft']
    url=re.search(r"GameVersion\('"+re.escape(game)+r"'.*?url: '([^']+)'",(root/'cheems_ui/lib/catalog.dart').read_text(),re.S)[1]
    data=urllib.request.urlopen(url).read()
    assert hashlib.sha1(data).hexdigest() in url
    mapping=json.loads(data)['downloads']['client_mappings']
    values={k:path(x['client'][1:-1]) for k,x in a['data'].items() if x['client'].startswith('[')}
    values.update(BINPATCH=installer+'.lzma',MINECRAFT_JAR=f'../versions/{game}/{game}.jar')
    def resolve(x):
        if x.startswith('{'): return values[x[1:-1]]
        if x.startswith('['): return path(x[1:-1])
        return x
    processors=[]
    for proc in a['processors']:
        if 'client' not in proc.get('sides',['client']) or 'DOWNLOAD_MOJMAPS' in proc['args']: continue
        processors.append(dict(cp=list(dict.fromkeys(map(path,[proc['jar']]+proc['classpath']))),args=list(map(resolve,proc['args']))))
    files={installer:[base+installer,jar.stat().st_size,digest],values['MOJMAPS']:[mapping['url'],mapping['size'],mapping['sha1']]}
    for item in a['libraries']+v['libraries']:
        info=item['downloads']['artifact']
        assert path(item['name'])==info['path'],item
        files[info['path']]=[info['url'],info['size'],info['sha1']]
    flags=v['arguments']['jvm']
    modules=flags[flags.index('-p')+1].replace('${library_directory}/','').split('${classpath_separator}')
    cp=[path(l['name']) for l in v['libraries'] if path(l['name']) not in modules]
    result=dict(game=game,loader='neoforge' if neo else 'forge',files=files,installer=installer,
        outputs=[values['PATCHED'],values['MC_EXTRA']],processors=processors,classpath=cp,
        modules=modules,arguments=v['arguments']['game'],properties=[s.replace('${version_name}',game) for s in flags if s.startswith(('-DignoreList','-DmergeModules'))])
    assert all(k in files for k in cp+modules+sum([p['cp'] for p in processors],[]))
    (root/f'cheems_ui/assets/forge/{game}.json').write_text(json.dumps(result,indent=1)+'\n')
