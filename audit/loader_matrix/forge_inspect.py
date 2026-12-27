"""Inspect upstream Forge installers in memory. Does not run code or write game files."""
import concurrent.futures
import hashlib
import io
import json
import re
import sys
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

from mods import FORGE_MAVEN

ROOT = Path(__file__).resolve().parent


def read(url, limit):
    req = urllib.request.Request(url, headers={
        'User-Agent': 'Cheems-Launcher/39.25 (https://github.com/Cheems-gta/Cheems-Launcher)'})
    with urllib.request.urlopen(req, timeout=30) as response:
        data = response.read(limit + 1)
    if len(data) > limit:
        raise ValueError('oversize')
    return data


def profile(archive, name):
    if archive.getinfo(name).file_size > 4_000_000:
        raise ValueError('profile too large')
    return json.loads(archive.read(name))


def inspect(row):
    game = row['mc']
    version = game + '-' + row['evidence'][0]['release']
    if not re.fullmatch(r'[A-Za-z0-9._+-]+', version):
        raise ValueError(version)
    url = f'{FORGE_MAVEN}/{version}/forge-{version}-installer.jar'
    result = dict(url=url, stage='sha1')
    try:
        digest = read(url + '.sha1', 256).decode().strip()
        result['stage'] = 'jar'
        data = read(url, 24 * 1024 * 1024)
        if hashlib.sha1(data).hexdigest() != digest:
            raise ValueError('digest mismatch')
        result.update(sha1=digest, bytes=len(data), stage='profile')
        with zipfile.ZipFile(io.BytesIO(data)) as jar:
            info = profile(jar, 'install_profile.json')
            launch = profile(jar, 'version.json') if 'version.json' in jar.namelist() else info['versionInfo']
            target = info.get('minecraft') or info.get('install', {}).get('minecraft')
            result.update(target=target, main=launch.get('mainClass'),
                          libraries=len(launch.get('libraries', [])),
                          processors=len(info.get('processors', [])))
            if target != game or launch.get('inheritsFrom', game) != game or not result['main']:
                raise ValueError('unconfirmed target or entry')
            result['stage'] = 'matched'
    except urllib.error.HTTPError as err:
        result['error'] = 'HTTP ' + str(err.code)
    except (OSError, KeyError, ValueError, zipfile.BadZipFile) as err:
        result['error'] = str(err)[:120]
    return game, result


if __name__ == '__main__':
    inventory = json.loads((ROOT/'inventory-39.23.json').read_text())
    records = json.loads(Path(sys.argv[1]).read_text())
    gaps = [r for r in records if r['loader'] == 'Forge' and r['evidence']
            and not inventory[r['mc']+'/Forge']['routes']]
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        print(json.dumps(dict(pool.map(inspect, gaps)), ensure_ascii=False, indent=2))
