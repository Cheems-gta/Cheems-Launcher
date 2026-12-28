"""Independently check Cheems' pinned 1.17.1 digests using upstream tools.

Pass a directory with verified libraries/ and versions/1.17.1/1.17.1.jar.
Runs unmodified and --stable Vignette as two external Java invocations.
No Cheems bootstrap classes are used. Never rewrites shipped digests.
"""
from pathlib import Path
import hashlib
import json
import subprocess
import sys
import tempfile
from zipfile import ZipFile
from probe_forge117 import CLIENT_HASH, CLIENT_SIZE, ROOT, copy


def invoke(libs, step, flags=()):
    cp = step['cp']
    with ZipFile(libs/cp[0]) as z:
        manifest = z.read('META-INF/MANIFEST.MF').decode()
        main = manifest.split('Main-Class: ')[1].splitlines()[0]
    subprocess.run(['java', '-XX:ActiveProcessorCount=3', '-Xmx1200m',
                    '-cp', ':'.join(cp), main, *step['args'], *flags],
                   cwd=libs, stdout=subprocess.DEVNULL, check=True, timeout=180)


def compare(source, base):
    pins = json.loads((ROOT/'runtime/forge-117-stable.json').read_text())
    comparison = json.loads((ROOT/'audit/loader_matrix/forge-117-comparison.json').read_text())
    copy(source, base, 'versions/1.17.1/1.17.1.jar', CLIENT_SIZE, CLIENT_HASH)
    libs = base/'libraries'
    plans = []
    for key in pins:
        plan = json.loads((ROOT/'cheems_ui/assets/forge'/f'{key}.json').read_text())
        for path, (_, size, digest) in plan['files'].items():
            copy(source, base, 'libraries/'+path, size, digest)
        installer = libs/plan['installer']
        with ZipFile(installer) as z:
            Path(str(installer)+'.lzma').write_bytes(z.read('data/client.lzma'))
        plans.append((key, plan))
    shared = plans[0][1]['processors'][:4]
    assert all(p['processors'][:4] == shared for _, p in plans)
    for step in shared[:3]:
        invoke(libs, step)
    srg = libs/shared[3]['args'][shared[3]['args'].index('--jar-out')+1]
    entries = {}
    for flags in [[], ['--stable']]:
        srg.unlink(missing_ok=True)
        invoke(libs, shared[3], flags)
        for key, plan in plans:
            jar = libs/plan['outputs'][0]
            jar.unlink(missing_ok=True)
            invoke(libs, plan['processors'][4])
            with ZipFile(jar) as z:
                content = {e.filename: hashlib.sha256(z.read(e)).hexdigest() for e in z.infolist()}
                assert len(content) == len(z.infolist()) == comparison[key]['entries']
            if not flags:
                entries[key] = content
                continue
            assert entries[key] == content
            assert hashlib.sha256(json.dumps(content, sort_keys=True).encode()).hexdigest() == comparison[key]['entriesSha256']
            assert hashlib.sha256(jar.read_bytes()).hexdigest() == pins[key] == comparison[key]['stableSha256']
            print(key, len(content), 'identical entries, upstream --stable SHA256 verified', flush=True)


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as tmp:
        compare(Path(sys.argv[1]).resolve(), Path(tmp))
