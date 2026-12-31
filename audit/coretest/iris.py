import hashlib, json, os, subprocess
from pathlib import Path

game = Path(os.environ['RUNNER_TEMP'])/'data/instances/1.21.1-fabric'
def install(directory, name, url, count, sha):
    dest = game/directory/name
    assert dest.parent == game/directory and url.startswith("https://cdn.modrinth.com/data/")
    dest.parent.mkdir(parents=True,exist_ok=True)
    subprocess.run(['curl','-fsSL','--proto','=https','--retry','3','-o',str(dest),url],check=True)
    if dest.stat().st_size != count or hashlib.sha512(dest.read_bytes()).hexdigest() != sha:
        raise ValueError(name)
    print('Verified',name,sha)

for item in json.loads(Path('cheems_ui/assets/forge/shaders.json').read_text())['1.21.1-fabric']:
    f = item['file']
    install('mods',f['filename'],f['url'],f['size'],f['hashes']['sha512'])
p = json.loads(Path('audit/loader_matrix/third-party-pins.json').read_text())['mini2']
install('shaderpacks',p['filename'],'https://cdn.modrinth.com/data/{project_id}/versions/{id}/{filename}'.format(**p),p['size'],p['sha512'])
(game/'config').mkdir(exist_ok=True)
(game/'config/iris.properties').write_text('enableShaders=true\nshaderPack='+p['filename']+'\n')
