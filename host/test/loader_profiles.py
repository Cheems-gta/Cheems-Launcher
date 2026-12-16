"""Check the loader catalog without networking. Optional argument: local shader JAR cache."""
import hashlib
import json
import re
import sys
import zipfile
from pathlib import Path
from urllib.parse import urlsplit

root = Path(__file__).resolve().parents[2]
assets = root / 'cheems_ui/assets/forge'
pins = json.loads((root / 'runtime/installers.json').read_text())
libraries = {}
for key, (url, digest) in pins.items():
    profile = json.loads((assets / (key + '.json')).read_text())
    assert profile['game'] + '-' + profile['loader'] == '-'.join(key.split('-')[:2])
    assert profile['files'][profile['installer']][::2] == [url, digest]
    for name, (source, size, checksum) in profile['files'].items():
        assert libraries.setdefault(name, (size, checksum)) == (size, checksum), name
        assert all(re.fullmatch('[A-Za-z0-9._+@-]+', part) and not part.endswith('.')
                   for part in name.split('/')), name
        assert source.startswith('https://') and urlsplit(source).hostname in {
            'maven.neoforged.net', 'maven.minecraftforge.net', 'piston-data.mojang.com',
            'libraries.minecraft.net', 'launcher.mojang.com'}
        assert 0 < size <= 128 * 1024**2
        assert re.fullmatch('([0-9a-f]{40}|[0-9a-f]{64})', checksum)
    for path in profile['classpath'] + profile['modules']:
        assert path in profile['files'] and path.endswith('.jar')
    for processor in profile['processors']:
        assert set(processor['cp']) <= profile['files'].keys()
        assert all('{' not in arg and '}' not in arg for arg in processor['args'])
print(len(pins), 'loader profiles,', len(libraries), 'unique download paths')
recipes = json.loads((assets / 'shaders.json').read_text())
files = {}
for key, mods in recipes.items():
    game, loader = key.split('-')
    assert loader in {'fabric', 'quilt'} or key in pins
    assert len(set(m['project_id'] for m in mods)) == len(mods)
    names = [m['file']['filename'].lower() for m in mods]
    assert any(n.startswith(('iris-', 'oculus-')) for n in names)
    # Iris 1.1.1 ships its own Sodium fork. A newer standalone JAR overrides
    # the nested mod and fails Iris's compatibility check during startup.
    bundled = 'iris-mc1.17-1.1.1.jar' in names
    if bundled:
        assert not any(n.startswith('sodium-') for n in names)
    else:
        assert any(n.startswith(('sodium-', 'embeddium-', 'rubidium-')) for n in names)
    for m in mods:
        f = m['file']
        name = f['filename']
        assert '/' not in name and '\\' not in name and name.endswith('.jar')
        assert files.setdefault(name, f) == f
        if len(sys.argv) == 2:
            path = Path(sys.argv[1]) / name
            assert path.stat().st_size == f['size']
            assert hashlib.sha512(path.read_bytes()).hexdigest() == f['hashes']['sha512']
            with zipfile.ZipFile(path) as jar:
                assert jar.testzip() is None
                if name.startswith('iris-') and loader in ('fabric', 'quilt'):
                    nested = json.loads(jar.read('fabric.mod.json')).get('jars', [])
                    forks = [i['file'] for i in nested if '/sodium-fabric-' in i['file']]
                    assert bool(forks) == bundled
                    assert all(f in jar.namelist() for f in forks)
# Iris 1.8.8 declares sodium 0.6.x. Later releases also target 1.21.1.
for loader in ('fabric', 'quilt', 'neoforge'):
    names = [m['file']['filename'].lower() for m in recipes['1.21.1-' + loader]]
    if any('iris' in n and '1.8.8+' in n for n in names):
        assert any('sodium' in n and '0.6.' in n for n in names)
print(len(recipes), 'shader profiles,', len(files), 'unique JARs')
