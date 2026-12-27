"""Compile only Cheems code. Embed processor recipes, never game or loader jars."""
import json, subprocess, sys, zipfile
from pathlib import Path
out=Path(sys.argv[1])
classes=out/'bootstrap'
classes.mkdir(exist_ok=True)
subprocess.run(['javac','-d',classes,'runtime/ForgeClient.java','runtime/StandaloneShaders.java'],check=True)
with zipfile.ZipFile(out/'cheems-bootstrap.jar','w',zipfile.ZIP_DEFLATED) as jar, (out/'forge-options.h').open('w') as header:
    for p in classes.rglob('*.class'): jar.write(p,p.relative_to(classes))
    for loader_id, version in enumerate(json.loads(Path('runtime/installers.json').read_text()),3):
        # Preserve published IDs. 159–161 belong to LaunchWrapper and standalone shaders.
        if loader_id >= 159: loader_id += 3
        meta=json.loads(Path('cheems_ui/assets/forge/'+version+'.json').read_text())
        assert meta['game']+'-'+meta['loader']=='-'.join(version.split('-')[:2])
        assert f'case "{version}" -> {loader_id};' in Path('host/java/ModLibrary.java').read_text()
        recipe=dict(main=meta['main'],addClient=str(meta['addClient']).lower(),installer=meta['installer'],outputs=meta['outputs'],game=meta['arguments'])
        if 'outputSha1' in meta:
            assert len(meta['outputs'])==len(meta['outputSha1'])
            recipe['outputSha1']=meta['outputSha1']
        for i,p in enumerate(meta['processors']):
            recipe[f'cp{i}']=p['cp']
            recipe[f'args{i}']=p['args']
        jar.writestr(version+'.properties',''.join(key+'='+('|'.join(v) if isinstance(v,list) else v)+'\n' for key,v in recipe.items()))
        flags=['-Dcheems.forge='+version,'-XX:ActiveProcessorCount=3']+meta['properties']
        if meta['modules']:
            flags+=['--module-path='+':'.join('../../libraries/'+p for p in meta['modules']),'--add-modules=ALL-MODULE-PATH']
        for v in meta['jvm']:
            flags.append(('--add-exports=' if 'sun.security' in v or 'jdk.naming' in v else '--add-opens=')+v)
        assert len(flags)<=12
        print('if (startup->loader == %d) {'%loader_id,file=header)
        for flag in flags:
            print('    options[option_count++].optionString = '+json.dumps(flag)+';',file=header)
        print('}',file=header)
