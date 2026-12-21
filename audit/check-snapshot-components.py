import json,hashlib,io,zipfile,time
from urllib.request import urlopen,Request
from concurrent.futures import ThreadPoolExecutor
versions={x['id']:x['file'] for c in json.load(open('cheems_ui/assets/forge/snapshot-components.json')).values() for x in c['Fabric API']}
def get(k):
    f=versions[k]
    for i in range(3):
        try:
            with urlopen(Request(f['url'],headers={'User-Agent':'Cheems-gta/Cheems-Launcher/39.18'}),timeout=18) as r:
                if r.geturl()!=f['url']:raise ValueError('redirect')
                data=r.read(f['size']+1)
            if len(data)!=f['size'] or hashlib.sha512(data).hexdigest()!=f['hashes']['sha512']:raise ValueError('hash')
            with zipfile.ZipFile(io.BytesIO(data)) as z:
                m=json.loads(z.read('fabric.mod.json'))
            return k,m.get('id'),m.get('depends',{}).get('fabricloader','')
        except Exception as e:
            if i==2:return k,'error',str(e)
            time.sleep(.4+i)
print(len(versions),flush=True)
with ThreadPoolExecutor(6) as pool:
    errors=[(k,reason) for k,name,reason in pool.map(get,versions) if name not in ('fabric','fabric-api')]
if errors: raise SystemExit(errors)
print('All sizes, SHA-512 digests and Fabric descriptors checked')
