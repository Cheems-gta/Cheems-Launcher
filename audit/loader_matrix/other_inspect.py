"""Read mapping JARs and NeoForge profiles for historical gaps, never execute them."""
import concurrent.futures
import hashlib
import io
import json
import urllib.error
import zipfile

from forge_inspect import ROOT, profile, read
from mods import META, NEO_MAVEN


def check(item):
    key, evidence = item
    mc, loader = key.split('/')
    neo = loader == 'NeoForge'
    if neo:
        version = evidence['release']
        url = f'{NEO_MAVEN}/neoforge/{version}/neoforge-{version}-installer.jar'
    else:
        _, _, repo, coordinate = META[loader]
        group, artifact = coordinate.split(':')
        if coordinate + ':' + mc not in evidence['dependencies']:
            raise ValueError(key)
        url = f"{repo}/{group.replace('.', '/')}/{artifact}/{mc}/{artifact}-{mc}.jar"
    result = dict(url=url, stage='sha1')
    try:
        digest = read(url + '.sha1', 256).decode().strip().split()[0]
        result['stage'] = 'jar'
        data = read(url, 24 * 1024 * 1024)
        if hashlib.sha1(data).hexdigest() != digest:
            raise ValueError('digest mismatch')
        result.update(sha1=digest, bytes=len(data), stage='profile')
        with zipfile.ZipFile(io.BytesIO(data)) as jar:
            if neo:
                info = profile(jar, 'install_profile.json')
                launch = profile(jar, 'version.json')
                result.update(target=info.get('minecraft'), main=launch.get('mainClass'),
                              processors=len(info.get('processors', [])))
                if (result['target'] != mc or launch.get('inheritsFrom') != mc
                        or not result['main']):
                    raise ValueError('unconfirmed target or entry')
            else:
                with jar.open('mappings/mappings.tiny') as stream:
                    result['header'] = stream.readline(512).decode().strip()
                    if 'intermediary' not in result['header'] or not stream.readline(512):
                        raise ValueError('unknown mapping namespace')
            result['stage'] = 'matched'
    except urllib.error.HTTPError as err:
        result['error'] = 'HTTP ' + str(err.code)
    except (OSError, KeyError, IndexError, ValueError, zipfile.BadZipFile) as err:
        result['error'] = str(err)[:120]
    return key, result


if __name__ == '__main__':
    old = json.loads((ROOT/'inventory-39.23.json').read_text())
    delta = json.loads((ROOT/'refresh-39.25.json').read_text())
    items = {}
    for row in json.loads((ROOT/'evidence.json').read_text()):
        key = row['mc']+'/'+row['loader']
        if (row['loader'] in ('Legacy Fabric', 'Ornithe', 'NeoForge') and
                row['evidence'] and not old[key]['routes']):
            items[key] = delta.get(key, row['evidence'])[0]
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        print(json.dumps(dict(pool.map(check, items.items())), ensure_ascii=False, indent=2))
