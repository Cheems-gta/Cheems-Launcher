"""Check the desktop fixture against Mojang's pinned version and asset index."""
import argparse, hashlib, json
from pathlib import Path
from urllib.request import urlopen

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("root",type=Path)
parser.add_argument("--mode",choices=["vanilla","fabric","iris"],default="fabric")
args=parser.parse_args()
root=args.root
name="1.21.1-"+("vanilla" if args.mode=="vanilla" else "fabric")
def verify(data, label, meta):
    if len(data) != meta.get('size',len(data)) or hashlib.sha1(data).hexdigest()!=meta['sha1']:
        raise ValueError('Invalid resource '+label)
    return data

sha='46a0d7e24a0c94496e0390bbe6e6c416d1ee16be'
with urlopen('https://piston-meta.mojang.com/v1/packages/'+sha+'/1.21.1.json',timeout=25) as f:
    metadata=json.loads(verify(f.read(),'version',{'sha1':sha}))
instance=root/'versions'/name
client=metadata['downloads']['client']
verify((instance/(name+'.jar')).read_bytes(),'client',client)
print('Verified Mojang client',client['sha1'])
index=metadata['assetIndex']
raw=verify((root/'assets'/'indexes'/(index['id']+'.json')).read_bytes(),'index',index)
items={v['hash']:v['size'] for v in json.loads(raw)['objects'].values()}
for digest,size in items.items():
    verify((root/'assets'/'objects'/digest[:2]/digest).read_bytes(),digest,{'size':size,'sha1':digest})
print('Verified',len(items),'distinct assets by size and SHA-1 against index',index['id'])

if args.mode=="iris":
    catalog=Path(__file__).resolve().parents[2]
    shaders=json.loads((catalog/'cheems_ui/assets/forge/shaders.json').read_text())
    packs=json.loads((catalog/'audit/loader_matrix/third-party-pins.json').read_text())
    expected=[]
    for item in shaders['1.21.1-fabric']:
        f=item['file']
        expected.append(('mods',f['filename'],f['size'],f['hashes']['sha512']))
    pack=packs['mini2']
    expected.append(('shaderpacks',pack['filename'],pack['size'],pack['sha512']))
    for folder,filename,size,digest in expected:
        data=(instance/folder/filename).read_bytes()
        if len(data)!=size or hashlib.sha512(data).hexdigest()!=digest:
            raise ValueError('Invalid component '+filename)
        print('Verified',filename,digest)
elif args.mode=="vanilla":
    if any((instance/'mods').glob("*.jar")):
        raise ValueError('Vanilla control contains mods')
    print('No mods in vanilla control')
