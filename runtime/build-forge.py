"""Compile only Cheems code. Embed processor recipes, never game or loader jars."""
import json, subprocess, sys, zipfile
from pathlib import Path
out=Path(sys.argv[1])
classes=out/'bootstrap'
classes.mkdir(exist_ok=True)
subprocess.run(['javac','-d',classes,'runtime/ForgeClient.java'],check=True)
with zipfile.ZipFile(out/'cheems-bootstrap.jar','w',zipfile.ZIP_DEFLATED) as jar, (out/'forge-options.h').open('w') as header:
    for p in classes.rglob('*.class'): jar.write(p,p.relative_to(classes))
    for loader_id, version in enumerate(['1.21.1','1.20.1','1.19.2'],3):
        meta=json.loads(Path('cheems_ui/assets/forge/'+version+'.json').read_text())
        assert meta['game']==version
        recipe=dict(installer=meta['installer'],outputs=meta['outputs'],game=meta['arguments'])
        for i,p in enumerate(meta['processors']):
            recipe[f'cp{i}']=p['cp']
            recipe[f'args{i}']=p['args']
        jar.writestr(version+'.properties',''.join(key+'='+('|'.join(v) if isinstance(v,list) else v)+'\n' for key,v in recipe.items()))
        flags=['-Dcheems.forge='+version,'--module-path='+':'.join('../../libraries/'+p for p in meta['modules']),
               '--add-modules=ALL-MODULE-PATH','--add-opens=java.base/java.util.jar=cpw.mods.securejarhandler',
               '--add-opens=java.base/java.lang.invoke=cpw.mods.securejarhandler',
               '--add-exports=java.base/sun.security.util=cpw.mods.securejarhandler',
               '--add-exports=jdk.naming.dns/com.sun.jndi.dns=java.naming',
               '-XX:ActiveProcessorCount=3']+meta['properties']
        assert len(flags)<=12
        print('if (startup->loader == %d) {'%loader_id,file=header)
        for flag in flags:
            print('    options[option_count++].optionString = '+json.dumps(flag)+';',file=header)
        print('}',file=header)
