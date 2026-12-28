"""Compile only Cheems code. Embed processor recipes, never game or loader jars."""
import json, subprocess, sys, zipfile
from pathlib import Path
out=Path(sys.argv[1])
classes=out/'bootstrap'
classes.mkdir(exist_ok=True)
# Compile only against ASM. The adapter uses the instance's verified dependency.
import hashlib, urllib.request
asm=out/'forge-asm-compile.jar'
asm_pin=json.loads(Path('runtime/forge-java21-pins.json').read_text())['org/ow2/asm/asm/9.7.1/asm-9.7.1.jar']
if not asm.exists():
    with urllib.request.urlopen(urllib.request.Request(asm_pin[0],headers={'User-Agent':'Cheems-Launcher/build'}),timeout=45) as r:
        asm.write_bytes(r.read(asm_pin[1]+1))
if asm.stat().st_size!=asm_pin[1] or hashlib.sha1(asm.read_bytes()).hexdigest()!=asm_pin[2]:
    raise ValueError('Invalid ASM build dependency')
subprocess.run(['javac','-cp',asm,'-d',classes,'runtime/ForgeVisitor.java','runtime/ForgeClient.java','runtime/StandaloneShaders.java'],check=True)
with zipfile.ZipFile(out/'cheems-bootstrap.jar','w',zipfile.ZIP_DEFLATED) as jar, (out/'forge-options.h').open('w') as header:
    for p in classes.rglob('*.class'): jar.write(p,p.relative_to(classes))
    for loader_id, version in enumerate(json.loads(Path('runtime/installers.json').read_text()),3):
        # Preserve published IDs. 159–161 belong to LaunchWrapper and standalone shaders.
        if loader_id >= 159: loader_id += 3
        meta=json.loads(Path('cheems_ui/assets/forge/'+version+'.json').read_text())
        assert meta['game']+'-'+meta['loader']=='-'.join(version.split('-')[:2])
        assert f'case "{version}" -> {loader_id};' in Path('host/java/ModLibrary.java').read_text()
        recipe=dict(main=meta['main'],addClient=str(meta['addClient']).lower(),installer=meta['installer'],outputs=meta['outputs'],game=meta['arguments'])
        if 'embedded' in meta:
            recipe.update(embedded=list(meta['embedded']),embeddedHashes=list(meta['embedded'].values()),bootstrap=meta['bootstrap'])
        if meta['game']=='1.17.1' and meta['loader']=='forge':
            hashes=meta['outputDigests']
            assert len(meta['outputs'])==3 and list(map(len,hashes))==[64,40,40]
            assert '--jar-out' in meta['processors'][3]['args']
            recipe['outputDigests']=hashes
        if 'outputSha1' in meta:
            assert len(meta['outputs'])==len(meta['outputSha1'])
            recipe['outputSha1']=meta['outputSha1']
        for i,p in enumerate(meta['processors']):
            recipe[f'cp{i}']=p['cp']
            recipe[f'args{i}']=p['args']
        jar.writestr(version+'.properties',''.join(key+'='+('|'.join(v) if isinstance(v,list) else v)+'\n' for key,v in recipe.items()))
        flags=['-Dcheems.forge='+version,'-XX:ActiveProcessorCount=3']+meta['properties']
        if 'embedded' in meta:
            flags.append('-Djava.system.class.loader=win.cheems.bootstrap.ForgeClient$LegacySystem')
        if meta['game'] in ('1.17.1','1.18','1.18.1','1.18.2') and meta['loader']=='forge':
            # BootstrapLauncher 1.0.0 does not export its entry to our unnamed module.
            flags.append('--add-exports=cpw.mods.bootstraplauncher/cpw.mods.bootstraplauncher=ALL-UNNAMED')
        if meta['game'] in ('1.14.4','1.15','1.15.1','1.15.2','1.16.1','1.16.2','1.16.3','1.16.4') and meta['loader']=='forge':
            # Java 21 removed Unsafe.defineAnonymousClass. Use Nashorn's
            # supported class-loader path only on the affected profiles.
            assert any('/nashorn-core-compat/' in p for p in meta['classpath'])
            flags.append('-Dnashorn.args=--anonymous-classes=false')
        if meta['modules']:
            flags+=['--module-path='+':'.join('../../libraries/'+p for p in meta['modules']),'--add-modules=ALL-MODULE-PATH']
        for v in meta['jvm']:
            flags.append(('--add-exports=' if 'sun.security' in v or 'jdk.naming' in v else '--add-opens=')+v)
        assert len(flags)<=12
        print('if (startup->loader == %d) {'%loader_id,file=header)
        for flag in flags:
            print('    options[option_count++].optionString = '+json.dumps(flag)+';',file=header)
        print('}',file=header)
