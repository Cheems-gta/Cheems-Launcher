"""Download to memory only. Check all old_alpha and old_beta client jars against app pins."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha1
from io import BytesIO
import json, re, subprocess
from functools import lru_cache
from pathlib import Path
from zipfile import ZipFile

def download(url, digest):
    assert re.fullmatch(r'https://(?:piston-meta|piston-data|launcher)[.]mojang[.]com/[^ ]+',url)
    data=subprocess.check_output(['curl','--proto','=https','--max-time','60','--retry','2','-fsS',url])
    assert sha1(data).hexdigest()==digest
    return data

@lru_cache(maxsize=4)
def wrapper_entries(url, digest):
    assert url.startswith('https://libraries.minecraft.net/')
    data=subprocess.check_output(['curl','--proto','=https','--max-time','30','--retry','2','-fsS',url])
    assert sha1(data).hexdigest()==digest
    with ZipFile(BytesIO(data)) as archive:
        assert archive.testzip() is None
        return frozenset(archive.namelist())

def check(pin):
    game, kind, url, digest = pin
    v=json.loads(download(url,digest))
    assert (v['id'],v['type'])==(game,kind)
    client=v['downloads']['client']
    data=download(client['url'],client['sha1'])
    assert len(data)==client['size']
    with ZipFile(BytesIO(data)) as jar:
        assert jar.testzip() is None
        name=v['mainClass'].replace('.','/')+'.class'
        if name=='net/minecraft/launchwrapper/Launch.class':
            lib=next(l for l in v['libraries'] if l['name'].startswith('net.minecraft:launchwrapper:'))
            a=lib['downloads']['artifact']
            assert name in wrapper_entries(a['url'],a['sha1'])
        else: assert name in jar.namelist(),game
    print(game,kind,client['size'],client['sha1'],v['mainClass'],flush=True)

pins=re.findall(r"GameVersion\('([^']+)','(old_alpha|old_beta)','[^']+',url:'([^']+)',sha1:'([^']+)'",Path('cheems_ui/lib/snapshot_pins.dart').read_text())
assert len(pins)==61
with ThreadPoolExecutor(max_workers=5) as pool:
    list(pool.map(check,pins))
print('61 client hashes, ZIPs and declared entry points verified')
