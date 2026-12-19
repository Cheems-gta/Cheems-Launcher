"""Pick the first pinned public component for this exact game and loader."""
import hashlib,json,subprocess,sys,zipfile
from pathlib import Path
key,folder,output=sys.argv[1:]
db=json.loads(Path('app/cheems_ui/assets/forge/components.json').read_text())
names=['Fabric API','Cloth Config','Legacy Fabric API']
options=db.get(key,{})
name=next((n for n in names if n in options),None)
if not name:sys.exit(0)
j=options[name][0]['file']
url=j['url']
assert url.startswith('https://cdn.modrinth.com/') and 0<j['size']<256*1024**2
target=Path(folder)/j['filename']
assert target.parent==Path(folder) and target.suffix=='.jar' and not target.exists()
data=subprocess.check_output(['curl','--proto','=https','--max-time','40','-fsSL','--retry','2','--max-filesize',str(j['size']),url])
assert len(data)==j['size'] and hashlib.sha512(data).hexdigest()==j['hashes']['sha512']
target.write_bytes(data)
with zipfile.ZipFile(target) as z:
    assert z.testzip() is None
    modid=json.loads(z.read('fabric.mod.json'))['id'] if 'fabric.mod.json' in z.namelist() else 'cloth_config'
Path(output).write_text(json.dumps(dict(name=name,filename=j['filename'],id=modid,sha512=j['hashes']['sha512'])))
