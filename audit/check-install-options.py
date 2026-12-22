"""Validate installation choices and optionally re-download the pinned upstream files.

Run from the repository root. Network mode reads JAR/ZIP data, never executes it.
"""
from concurrent.futures import ThreadPoolExecutor
import hashlib
import io
import json
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import unquote, urlsplit
from zipfile import ZipFile

assets = Path(__file__).resolve().parents[1] / 'cheems_ui' / 'assets' / 'forge'
components = json.loads((assets / 'components.json').read_text())
engines = json.loads((assets / 'shaders.json').read_text())
versions = json.loads((assets / 'loader-builds.json').read_text())
pins = json.loads((assets.parents[2] / 'runtime' / 'installers.json').read_text())
files = {}
kinds = {}


def register(url, size, alg, digest, kind):
    assert 0 < size <= 256 * 1024 * 1024
    assert re.fullmatch('[0-9a-f]{%s}' % (hashlib.new(alg).digest_size * 2), digest)
    assert files.setdefault(url, (size, alg, digest)) == (size, alg, digest)
    kinds.setdefault(url, set()).add(kind)


def modrinth(item, kind):
    file = item['file']
    source = urlsplit(file['url'])
    assert source.scheme == 'https' and source.netloc == 'cdn.modrinth.com'
    # Earlier Modrinth links used a human-readable version in the URL.
    slug = {
        'rR8ZrdCw': '1.19-1.2.5a', 'w6asrex4': '0.6.1',
        '6YGRDUVT': 'mc1.18-0.40-alpha5', 'Hw3w5BnI': 'mc1.18-1.1.3',
        'I6p5WO3q': '1.18.x/v1.2.0',
    }.get(item['id'], item['id'])
    assert source.path.startswith('/data/' + item['project_id'] + '/versions/'), source
    version_path, remote_name = source.path.split('/versions/', 1)[1].rsplit('/', 1)
    assert unquote(version_path) in (slug, item.get('version')), source
    assert unquote(remote_name) == file['filename'].replace('%2B', '+'), source
    name = file['filename']
    assert '/' not in name and '\\' not in name and name.endswith('.zip' if kind == 'pack' else '.jar')
    register(file['url'], file['size'], 'sha512', file['hashes']['sha512'], kind)


assert set(engines) <= set(components)
for key, options in components.items():
    game, loader = key.split('-')
    if loader in ('forge', 'neoforge'):
        assert key in pins
    for title, choices in options.items():
        pack = title in ('BSL', 'Complementary Reimagined')
        assert not pack or key in engines
        assert choices and len({item['id'] for item in choices}) == len(choices)
        for item in choices:
            modrinth(item, 'pack' if pack else loader)
    for item in engines.get(key, []):
        modrinth(item, loader)

for loader, choices in versions.items():
    for revision, libraries in choices.items():
        assert any(path.endswith(f'/{loader}-loader-{revision}.jar') for path, _, _ in libraries)
        for path, size, digest in libraries:
            assert all(re.fullmatch('[A-Za-z0-9._+@-]+', s) and not s.endswith('.') for s in path.split('/'))
            origin = ('https://maven.quiltmc.org/repository/release/'
                      if path.startswith('org/quiltmc/') else 'https://maven.fabricmc.net/')
            register(origin + path, size, 'sha256', digest, 'library')

print(len(components), 'combinations,', len(engines), 'shader recipes,', len(files), 'unique files')


def verify(url):
    size, alg, digest = files[url]
    data = subprocess.check_output(['curl', '-fsS', '--proto', '=https', '--max-time', '60',
                                    '--retry', '2', '--max-filesize', str(size), url])
    assert len(data) == size and hashlib.new(alg, data).hexdigest() == digest, url
    with ZipFile(io.BytesIO(data)) as jar:
        assert jar.testzip() is None, url
        entries = set(jar.namelist())
        for kind in kinds[url]:
            if kind == 'pack':
                assert any(n.startswith('shaders/') for n in entries), url
            if kind == 'fabric':
                assert 'fabric.mod.json' in entries, url
            if kind == 'quilt':
                assert entries & {'fabric.mod.json', 'quilt.mod.json'}, url
            if kind in ('forge', 'neoforge'):
                assert entries & {'META-INF/mods.toml', 'META-INF/neoforge.mods.toml'}, url


if '--download' in sys.argv:
    with ThreadPoolExecutor(5) as pool:
        list(pool.map(verify, files))
    print('All archives and hashes verified')
