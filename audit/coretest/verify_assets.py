"""Check the desktop fixture against Mojang's pinned version and asset index."""
import hashlib, json, sys
from pathlib import Path
from urllib.request import urlopen

root = Path(sys.argv[1])
def verify(data, label, meta):
    if len(data) != meta.get('size',len(data)) or hashlib.sha1(data).hexdigest()!=meta['sha1']:
        raise ValueError('Invalid resource '+label)
    return data

sha='46a0d7e24a0c94496e0390bbe6e6c416d1ee16be'
with urlopen('https://piston-meta.mojang.com/v1/packages/'+sha+'/1.21.1.json',timeout=25) as f:
    metadata=json.loads(verify(f.read(),'version',{'sha1':sha}))
instance=root/'versions'/'1.21.1-fabric'
client=metadata['downloads']['client']
verify((instance/'1.21.1-fabric.jar').read_bytes(),'client',client)
print('Verified Mojang client',client['sha1'])
index=metadata['assetIndex']
raw=verify((root/'assets'/'indexes'/(index['id']+'.json')).read_bytes(),'index',index)
items={v['hash']:v['size'] for v in json.loads(raw)['objects'].values()}
for digest,size in items.items():
    verify((root/'assets'/'objects'/digest[:2]/digest).read_bytes(),digest,{'size':size,'sha1':digest})
print('Verified',len(items),'distinct assets by size and SHA-1 against index',index['id'])
