"""Build a minimal loader integration probe. Never package compile-time API declarations."""
import sys, json, subprocess, tempfile, zipfile
from pathlib import Path
version,loader,destination=sys.argv[1:]
name="LiteModCheemsAudit" if loader=="liteloader" else "CheemsAudit"
method='''public static void record(){
    try { java.nio.file.Files.write(java.nio.file.Paths.get("cheems-audit-init.txt"),
           "VERSION-LOADER".getBytes(java.nio.charset.StandardCharsets.UTF_8)); }
    catch(java.io.IOException e){throw new RuntimeException(e);}
}'''.replace('VERSION',version).replace('LOADER',loader)
assert version.replace('.','').isdigit()
metadata={}
if loader in ('fabric','legacyfabric','quilt','ornithe'):
    pkg,api='net.fabricmc.api','ModInitializer'
    decl='public interface ModInitializer {void onInitialize();}'
    body='public class CheemsAudit implements net.fabricmc.api.ModInitializer { public void onInitialize(){record();}'
    metadata['fabric.mod.json']=dict(schemaVersion=1,version='1.0.0',id='cheemsaudit',name='Cheems audit',entrypoints={'main':['checks.CheemsAudit']})
    if loader=='fabric' and version=='1.21.1' and __import__('os').getenv('SAF_TEST')=='true':
        metadata['fabric.mod.json']['depends']={'fabric-api':'*'}
elif loader=='liteloader':
    pkg,api='com.mumfrey.liteloader','LiteMod'
    decl='public interface LiteMod {}'
    body='''public class LiteModCheemsAudit implements com.mumfrey.liteloader.LiteMod {
    public String getName(){return "Cheems audit";}
    public String getVersion(){return "1.0.0";}
    public void init(java.io.File dir){record();}
    public void upgradeSettings(String v, java.io.File current, java.io.File old){}'''
    metadata['litemod.json']=dict(name='CheemsAudit',mcversion=version,version='1.0.0',revision='1')
elif loader in ('forge','neoforge'):
    if loader == 'forge' and version != '1.12.2':
        # Forge treats missing pack.mcmeta as a user-facing warning.
        formats = {'1.19':9,'1.19.1':9,'1.19.2':9,'1.19.3':12,'1.19.4':13,'1.20':15,'1.20.1':15,
                   '1.20.2':18,'1.20.3':22,'1.20.4':22,'1.20.5':32,'1.20.6':32,'1.21':34,'1.21.1':34,
                   '1.21.3':42,'1.21.4':46,'1.21.5':55,'1.21.6':63,'1.21.7':64,'1.21.8':64}
        fmt=formats.get(version,69)
        pack={'description':'Cheems audit','pack_format':fmt}
        if fmt >= 69: pack.update(min_format=fmt,max_format=fmt)
        metadata['pack.mcmeta']={'pack': pack}
    api='Mod'
    neo=loader=='neoforge' and version!='1.20.1'
    old=version=='1.12.2'
    pkg='net.neoforged.fml.common' if neo else 'net.minecraftforge.fml.common'
    decl='@java.lang.annotation.Retention(java.lang.annotation.RetentionPolicy.RUNTIME) public @interface Mod {String value();}'
    if old:
        decl=decl.replace('String value();','String modid(); String name(); String version();')
        args='modid="cheemsaudit",name="Cheems audit",version="1.0.0"'
        metadata['mcmod.info']=[dict(modid="cheemsaudit",name="Cheems audit",version="1.0.0",mcversion=version)]
    else:
        args='"cheemsaudit"'
        filename='neoforge.mods.toml' if neo and not version.startswith('1.20.') or neo and version in ('1.20.5','1.20.6') else 'mods.toml'
        metadata['META-INF/'+filename]='''modLoader="javafml"
loaderVersion="[1,)"
license="MIT"
[[mods]]
modId="cheemsaudit"
version="1.0.0"
displayName="Cheems audit"
'''
    body='@'+pkg+'.Mod('+args+') public class CheemsAudit { public CheemsAudit(){record();}'
else: raise ValueError(loader)
with tempfile.TemporaryDirectory() as tmp:
    work=Path(tmp)
    (work/(api+'.java')).write_text('package '+pkg+';'+decl)
    (work/(name+'.java')).write_text('package checks;'+body+method+'}')
    subprocess.run(['java','-m','jdk.compiler/com.sun.tools.javac.Main','-source','8','-target','8','-Xlint:-options','-d',str(work),*map(str,work.glob('*.java'))],check=True)
    with zipfile.ZipFile(destination,'w') as jar:
        jar.write(work/'checks'/(name+'.class'),'checks/'+name+'.class')
        for k,v in metadata.items():jar.writestr(k,v if isinstance(v,str) else json.dumps(v))
