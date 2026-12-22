import re, os, json, hashlib, subprocess
from pathlib import Path
root=Path(os.environ['RUNNER_TEMP'])/'data'
game=os.environ['MODE']+'-fabric'
def get(url, path, size, algo, digest):
    path.parent.mkdir(parents=True,exist_ok=True)
    subprocess.run(['curl','--proto','=https','--retry','3','-fsSL',url,'-o',str(path)],check=True)
    assert path.stat().st_size==int(size) and hashlib.new(algo,path.read_bytes()).hexdigest()==digest, path.name
    print('Verified',path.name,flush=True)
libs=Path('lib/loader_support.dart').read_text().split('const newFabricLibraries = [',1)[1].split('];',1)[0]
pins=re.findall(r"\('([^']+)', (\d+), '([0-9a-f]{64})'\)",libs)
assert len(pins)==7
for name,size,digest in pins:
    get('https://maven.fabricmc.net/'+name, root/'libraries'/name, size,'sha256',digest)
dest=root/'instances'/game
jars=[json.loads(Path('assets/forge/components.json').read_text())[game]['Fabric API'][0]]
if os.environ['PROFILE']=='iris':
    jars+=json.loads(Path('assets/forge/shaders.json').read_text())[game]
    (dest/"shaderpacks").mkdir(parents=True,exist_ok=True)
    subprocess.run(['python3','../../host/test-shader.py',str(dest/'shaderpacks'/'CheemsTest.zip')],check=True)
    (dest/'config').mkdir(exist_ok=True,parents=True)
    (dest/'config'/'iris.properties').write_text('enableShaders=true\nshaderPack=CheemsTest.zip\n')
for row in jars:
    f=row['file']
    assert Path(f['filename']).name==f['filename'] and f['url'].startswith('https://cdn.modrinth.com/')
    get(f['url'],dest/'mods'/f['filename'],f['size'],'sha512',f['hashes']['sha512'])
(dest/'options.txt').write_text('onboardAccessibility:false\n')
