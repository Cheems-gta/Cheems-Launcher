"""Check exact cached Modrinth <version_id>.jar files, including nested Fabric modules."""
import hashlib
import io
import json
from pathlib import Path
import sys
import zipfile

ASSETS = Path(__file__).resolve().parents[2] / 'cheems_ui/assets/forge'
API = 'P7dR8mSH'


def scan(archive, provided, required, depth=0):
    if depth > 6:
        raise ValueError("Unexpected jar nesting")
    manifest = json.loads(archive.read('fabric.mod.json'))
    provided.add(manifest['id'])
    provided.update(manifest.get('provides', []))
    required.update(manifest.get('depends', {}))
    for entry in manifest.get('jars', []):
        with zipfile.ZipFile(io.BytesIO(archive.read(entry['file']))) as nested:
            if 'fabric.mod.json' in nested.namelist():
                scan(nested, provided, required, depth + 1)


def check(cache):
    metadata = json.loads((ASSETS/'shader-metadata.json').read_text())
    count = 0
    for key, files in json.loads((ASSETS/'shaders.json').read_text()).items():
        if not key.endswith(('-fabric', '-quilt')):
            continue
        provided = {'minecraft', 'java', 'fabricloader'}
        required = set()
        needs_api = False
        for pin in files:
            if pin['project_id'] == API:
                continue
            release = metadata[pin['id']]
            data = (cache/(pin['id']+'.jar')).read_bytes()
            digest = hashlib.sha512(data).hexdigest()
            if digest != release['sha512'] or digest != pin['file']['hashes']['sha512']:
                raise ValueError(key)
            with zipfile.ZipFile(io.BytesIO(data)) as archive:
                scan(archive, provided, required)
            needs_api |= any(d['dependency_type']=='required' and d['project_id']==API
                             for d in release['dependencies'])
        missing = required - provided
        if any(m != 'fabric' and not m.startswith('fabric-') for m in missing):
            raise ValueError((key, missing))
        if (needs_api or bool(missing)) != any(pin['project_id']==API for pin in files):
            raise ValueError((key, 'Review external Fabric API', missing))
        count += 1
    print(count, "Fabric/Quilt recipes checked against pinned archives and required dependencies")


if __name__ == '__main__':
    check(Path(sys.argv[1]))
