"""Verify the seven Ornithe Gen 1 pins against the public Fabric profiles."""
import hashlib
import io
import json
import re
import zipfile
from pathlib import Path
from urllib.request import urlopen

def read(url):
    with urlopen(url,timeout=20) as response:
        return response.read(4*1024*1024)

source=Path('cheems_ui/lib/loader_support.dart').read_text()
pins=re.findall(r"'([0-9.]+)': \('(net/ornithemc/[^']+)', (\d+), '([0-9a-f]{64})'\)",source)
assert len(pins)==7
for game,path,size,digest in pins:
    for revision in ['0.16.14','0.18.4']:
        meta=json.loads(read(f'https://meta.ornithemc.net/v3/versions/gen1/fabric-loader/{game}/{revision}/profile/json'))
        assert meta['mainClass']=='net.fabricmc.loader.impl.launch.knot.KnotClient'
        names=[item['name'] for item in meta['libraries']]
        assert 'net.ornithemc:calamus-intermediary:'+game in names
        assert 'net.fabricmc:fabric-loader:'+revision in names
    jar=read('https://maven.ornithemc.net/releases/'+path)
    assert len(jar)==int(size) and hashlib.sha256(jar).hexdigest()==digest
    with zipfile.ZipFile(io.BytesIO(jar)) as z:
        assert z.read('mappings/mappings.tiny').splitlines()[0]==b'v1\tofficial\tintermediary'
    print('checked',game)
