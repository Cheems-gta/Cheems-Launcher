"""Download and check pinned public engine dependencies in a disposable cache."""
import concurrent.futures
import hashlib
import json
from pathlib import Path
import subprocess
import sys
from zipfile import ZipFile

ASSETS = Path(__file__).resolve().parents[2]/'cheems_ui/assets/forge'


def verify(pin):
    f = pin['file']
    assert f['url'].startswith('https://cdn.modrinth.com/data/')
    assert Path(f['filename']).name == f['filename']
    target = cache/f['filename']
    if not target.exists():
        subprocess.run(['curl', '--proto', '=https', '--proto-redir', '=https', '--max-time', '60',
                        '--retry', '2', '-fsSL', f['url'], '-o', target], check=True)
    data = target.read_bytes()
    if len(data)!=f['size'] or hashlib.sha512(data).hexdigest()!=f['hashes']['sha512']:
        raise ValueError(target)
    with ZipFile(target) as z:
        if z.testzip() is not None:
            raise ValueError(target)
    alias = cache/(pin['id']+'.jar')
    if not alias.exists():
        alias.hardlink_to(target)
    if alias.read_bytes()!=data:
        raise ValueError(alias)
    return {'file': f['filename'], 'version': pin['id'], 'bytes': len(data),
            'sha512': f['hashes']['sha512']}


if __name__ == '__main__':
    cache = Path(sys.argv[1])
    cache.mkdir(parents=True, exist_ok=True)
    pins = {}
    for catalog in ['shaders.json', 'neoculus.json']:
        for items in json.loads((ASSETS/catalog).read_text()).values():
            for pin in items:
                assert pins.setdefault(pin['id'],pin)==pin
    with concurrent.futures.ThreadPoolExecutor(5) as pool:
        results = list(pool.map(verify, pins.values()))
    (cache/'verified.json').write_text(json.dumps(results, indent=2)+'\n')
    print(len(results),'release archives matched size, SHA512 and ZIP CRC')
