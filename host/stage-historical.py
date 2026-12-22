import re,os,subprocess,hashlib,ast
from urllib.parse import quote
from pathlib import Path
game=os.environ["MODE"]
loader=os.environ["PROFILE"]
base=Path(os.environ["RUNNER_TEMP"])/"data"
legacy=loader!='fabric'
source=Path('lib/loader_support.dart').read_text()
lib_list=Path('lib/fabric.dart').read_text().split("const fabricLibraries = <Library>",1)[1] if legacy else source.split("const newFabricLibraries = ",1)[1]
pins=ast.literal_eval(lib_list.split(";",1)[0].strip())
assert len(pins)==7
mapping=source if legacy else Path('lib/snapshot_fabric.dart').read_text()
coords=ast.literal_eval(mapping.split("'"+game+"': ",1)[1].split('),',1)[0]+')')
pins.append(coords)
for path,size,sha in pins:
    dest=base/'libraries'/path
    dest.parent.mkdir(parents=True,exist_ok=True)
    host='https://maven.ornithemc.net/releases/' if path.startswith('net/ornithemc/') else 'https://repo.legacyfabric.net/legacyfabric/' if path.startswith('net/legacyfabric/') else 'https://maven.fabricmc.net/'
    subprocess.run(['curl','--proto','=https','--retry','3','-fsS',host+quote(path,safe='/+'),'-o',str(dest)],check=True)
    assert dest.stat().st_size==size and hashlib.sha256(dest.read_bytes()).hexdigest()==sha
    print('Verified',path)
target=base/'instances'/(game+'-'+loader)
target.mkdir(parents=True,exist_ok=True)
(target/'options.txt').write_text('onboardAccessibility:false\n')
