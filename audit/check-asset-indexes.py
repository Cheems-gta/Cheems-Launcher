"""Validate the indexed asset metadata for every pinned release, including legacy names."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha1
import re,json,sys,subprocess
from urllib.parse import unquote

source=Path('cheems_ui/lib/catalog.dart').read_text()+Path('cheems_ui/lib/snapshot_pins.dart').read_text()
pins=re.findall(r'https://piston-meta.mojang.com/v1/packages/(\w{40})/([^/\']+)[.]json',source)
assert len(pins)==933
cache=Path(sys.argv[1])
indexes={}
for digest,encoded in pins:
    version=unquote(encoded)
    assert re.fullmatch('[a-zA-Z0-9][a-zA-Z0-9._+ -]{0,100}',version) and '..' not in version
    raw=(cache/(version+'.json')).read_bytes()
    assert sha1(raw).hexdigest()==digest
    index=json.loads(raw)['assetIndex']
    assert indexes.setdefault(index['id'],index)['sha1']==index['sha1']
def check(index):
    assert re.match('https://(piston-meta|launchermeta)[.]mojang[.]com/',index['url'])
    raw=subprocess.check_output(['curl','--proto','=https','--max-time','30','--retry','2','-fsS',index['url']])
    assert len(raw)==index['size'] and sha1(raw).hexdigest()==index['sha1']
    obj=json.loads(raw)
    if index['id']=='pre-1.6':assert obj['map_to_resources'] is True
    if index['id']=='legacy':assert obj['virtual'] is True
    for name,record in obj['objects'].items():
        if index['id'] in ('legacy','pre-1.6'):
            assert all(re.fullmatch('[A-Za-z0-9_+@.-][A-Za-z0-9_+@. -]*',p) and not p.endswith(('.',' ')) for p in name.split('/'))
        assert re.fullmatch('[0-9a-f]{40}',record['hash']) and record['size']>=0
    return len(obj['objects'])
with ThreadPoolExecutor(max_workers=5) as pool:
    counts=list(pool.map(check,indexes.values()))
print(len(indexes),'asset indexes verified,',sum(counts),'asset references validated')
