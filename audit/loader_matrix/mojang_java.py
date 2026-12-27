"""Collect the base game's Java requirement, independently from the launcher's JVM."""
import concurrent.futures
import hashlib
import json
from review import baseline, manifest_url
from upstream import fetch


def inspect(row):
    data = fetch(row['url'])
    if hashlib.sha1(data).hexdigest() != row['sha1']:
        raise ValueError('Version metadata checksum mismatch')
    meta = json.loads(data)
    if meta['id'] != row['id']:
        raise ValueError('Version id mismatch')
    return row['id'], dict(url=row['url'], sha1=row['sha1'], main=meta['mainClass'],
                           java=meta.get('javaVersion', {}).get('majorVersion'))


if __name__ == '__main__':
    games = {r['mc'] for r in baseline}
    targets = [v for v in json.loads(fetch(manifest_url))['versions']
               if v['type'] == 'release' and v['id'] in games]
    with concurrent.futures.ThreadPoolExecutor(5) as pool:
        print(json.dumps(dict(pool.map(inspect, targets)), indent=2))
