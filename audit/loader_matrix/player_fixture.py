"""Set the options format of a disposable Lab camera fixture from its official client."""
import json
import os
from pathlib import Path
from zipfile import ZipFile

assert os.environ['STAGE']=='reopen'
game=os.environ['GAME']
assert game.replace('.','').isdigit()
with ZipFile(Path(os.environ['RUNNER_TEMP'])/'data/versions'/game/(game+'.jar')) as z:
    metadata=json.loads(z.read('version.json'))
assert metadata['id']==game
version=metadata['world_version']
assert isinstance(version,int) and version>0
# Missing DataVersion imports legacy numeric bindings on some clients.
# Provide the same initial view distances as a fresh software instance.
options=f'version:{version}\\n'
if game in ('1.20.1','1.21','1.21.1'):
    options+='renderDistance:4\\nsimulationDistance:5\\n'
p=Path('device/host/independent-test.sh')
s=p.read_text()
key='onboardAccessibility:false'
assert s.count(key)==1
p.write_text(s.replace(key,options+key))
print('Verified camera fixture data version',game,version,flush=True)
