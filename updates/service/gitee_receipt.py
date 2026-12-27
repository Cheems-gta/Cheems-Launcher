"""Independently verify public Gitee release bytes when a Worker hits its CPU limit.
This read-only tool never uses a Gitee token. Only place the result in the
private sync KV after checking the release signature and the origin manifest.
"""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

from gitee_release import prepare, REPOSITORY
from gitee_sync import api, read_back, SyncError


def receipt(manifest, apk):
    with TemporaryDirectory() as tmp:
        root = Path(tmp)/'volumes'
        feed = prepare(manifest, apk, root)
        version = feed['version']
        release = api('/releases/tags/'+version)
        if release['tag_name'] != version:
            raise SyncError('Release tag mismatch')
        endpoint = '/releases/'+str(int(release['id']))+'/attach_files?per_page=100'
        def listing():
            return sorted((a['name'],a['size'],a['id']) for a in api(endpoint))
        before = listing()
        paths = sorted(root.glob('*.apk.???'))
        if [(name,size) for name,size,_ in before] != [(p.name,p.stat().st_size) for p in paths]:
            raise SyncError('Unexpected attachments')
        with ThreadPoolExecutor(3) as pool:
            list(pool.map(lambda p: read_back(p,version),paths))
        if before != listing():
            raise SyncError('Attachment list changed while downloading')
        parts = [dict(id=identity,name=name,size=size,sha256=sha256((root/name).read_bytes()).hexdigest())
                 for name,size,identity in before]
        return dict(repository=REPOSITORY,releaseId=release['id'],**feed,parts=parts)


if __name__ == '__main__':
    manifest, apk, output = map(Path,sys.argv[1:])
    verified = receipt(json.loads(manifest.read_text()),apk)
    with output.open('x') as f:
        json.dump(verified,f,indent=2)
