"""Check early Forge ZIP distributions listed by the publisher, without installing them."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha1, sha256
from io import BytesIO
import json
import re
from zipfile import ZipFile
from forge_inspect import ROOT, read
from mods import FORGE_MAVEN


def inspect(item):
    game, info = item
    index = f'https://files.minecraftforge.net/net/minecraftforge/forge/index_{game}.html'
    coordinate = info['url'].split('/')[-2]
    if not coordinate.startswith(game+'-') or not re.fullmatch(r'[.0-9a-zA-Z+-]+', coordinate):
        raise ValueError(game)
    html = read(index, 8 * 1024**2).decode()
    prefix = f'{FORGE_MAVEN}/{coordinate}/forge-{coordinate}-'
    options = set(re.findall(r'href="('+re.escape(prefix)+r'(?:universal|client)\.zip)"'
                             r' title="Direct Download">(?:(?!</div>).)*?'
                             r'<strong>SHA1:</strong>\s*([0-9a-f]{40})\b', html, re.S))
    if len(options)!=1:
        return game, dict(index=index, error='no unique client or universal ZIP')
    url, digest = options.pop()
    data = read(url, 16*1024**2)
    if sha1(data).hexdigest()!=digest:
        raise ValueError('Archive digest mismatch for '+game)
    with ZipFile(BytesIO(data)) as jar:
        if sum(entry.file_size for entry in jar.infolist())>64*1024**2 or jar.testzip() is not None:
            raise ValueError('Invalid ZIP for '+game)
        class_count = sum(e.endswith('.class') for e in jar.namelist())
        if not class_count:
            raise ValueError('Missing class files for '+game)
        return game, dict(index=index, url=url, sha1=digest, sha256=sha256(data).hexdigest(),
                          size=len(data), classes=class_count, installer='install_profile.json' in jar.namelist())


if __name__ == '__main__':
    probes = json.loads((ROOT/'forge-39.25.json').read_text())
    targets = [(game, item) for game, item in probes.items() if item.get('error')=='HTTP 404']
    with ThreadPoolExecutor(4) as pool:
        print(json.dumps(dict(pool.map(inspect, targets)), indent=2))
