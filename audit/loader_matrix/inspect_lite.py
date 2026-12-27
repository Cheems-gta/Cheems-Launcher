"""Check only publisher URLs explicitly listed in the pinned HMCL resource."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
import io
import json
from urllib.error import HTTPError
from zipfile import ZipFile, BadZipFile
from test_delta_3925 import rows
from upstream import fetch

SHA = 'fddc1324c4f91e07fa9237719866c0416a9f33d9'
FILE = 'HMCLCore/src/main/resources/assets/liteloader/versions.json'
INDEX = 'https://raw.githubusercontent.com/HMCL-dev/HMCL/'+SHA+'/'+FILE


def probe(r):
    game = r['mc']
    version = r['evidence'][0]['release'].replace('-', '_',1)
    result = dict(index=INDEX, version=version)
    record, = [v for v in candidates if v['gameVersion']==game and v['version']==version and not v['snapshot']]
    url = record['url']
    if not url.startswith('https://dl.liteloader.com/versions/com/mumfrey/liteloader/'+game+'/'):
        raise ValueError(url)
    result.update(source=url, tweak=record['tweakClass'],libraries=[i['name'] for i in record['libraries']])
    try:
        data = fetch(url)
        with ZipFile(io.BytesIO(data)) as jar:
            result.update(bytes=len(data), localSha256=sha256(data).hexdigest(),
                          hasTweaker=record['tweakClass'].replace('.','/')+'.class' in jar.namelist())
    except HTTPError as e:
        result['error']='HTTP '+str(e.code)
    except (BadZipFile, ValueError, OSError) as e:
        result['error']=type(e).__name__
    return game,result


if __name__=='__main__':
    candidates=json.loads(fetch(INDEX))
    targets=[r for r in rows() if r['loader']=='LiteLoader' and r['evidence'] and not r['before']]
    with ThreadPoolExecutor(3) as pool:
        print(json.dumps(dict(pool.map(probe,targets)),indent=2))
