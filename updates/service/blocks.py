"""Produce the temporary, digest-pinned list of blocks from a verified public APK."""
import hashlib, json, pathlib, sys
release=json.loads(pathlib.Path(sys.argv[1]).read_text())
path=pathlib.Path(sys.argv[2])
digest=hashlib.sha256()
blocks=[]
with path.open('rb') as f:
    while part:=f.read(16*1024*1024):
        digest.update(part)
        blocks.append(hashlib.sha256(part).hexdigest())
if path.stat().st_size!=release['size'] or digest.hexdigest()!=release['sha256']:
    raise ValueError('APK does not match public manifest')
print(json.dumps(dict(release, blocks=blocks)))
