"""Verify the pinned Android processor path on a disposable Java 21 fixture.
Usage: python audit/loader_matrix/probe_forge117.py STAGING
STAGING contains cheems-bootstrap.jar, ForgeInstallProbe.class and the
verified official libraries/ and versions/1.17.1/1.17.1.jar. Never writes there.
"""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
# Mojang 1.17.1 descriptor e0e7ab5ed6f55bbd874ef95be3c9356d67e64b57
CLIENT_SIZE = 19546842
CLIENT_HASH = '8d9b65467c7913fcf6f5b2e729d44a1e00fde150'


def copy(source, root, name, size=None, digest=None):
    data = (source/name).read_bytes()
    if digest:
        h = hashlib.new({40: 'sha1', 64: 'sha256', 128: 'sha512'}[len(digest)], data)
        if len(data) != size or h.hexdigest() != digest:
            raise ValueError(name)
    dest = root/name
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(data)


def verify(source, root, key):
    plan = json.loads((ROOT/'cheems_ui/assets/forge'/f'{key}.json').read_text())
    for name in ['cheems-bootstrap.jar', 'ForgeInstallProbe.class']:
        copy(source, root, name)
    copy(source, root, 'versions/1.17.1/1.17.1.jar', CLIENT_SIZE, CLIENT_HASH)
    for name, (_, size, digest) in plan['files'].items():
        copy(source, root, 'libraries/'+name, size, digest)
    libs = root/'libraries'
    outputs = [libs/p for p in plan['outputs']]
    with ZipFile(libs/plan['installer']) as z:
        meta = json.loads(z.read('install_profile.json'))
    assert not meta['processors'][-1].get('outputs')
    expected = [meta['data'][k]['client'].strip("'") for k in ('MC_EXTRA_SHA', 'MC_SLIM_SHA')]
    pin = json.loads((ROOT/'runtime/forge-117-stable.json').read_text())[key]
    assert plan['outputDigests'] == [pin, *expected]
    # Make even the local .ready marker agree with the broken outputs.
    for p in outputs:
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(b'incomplete')
    marker = libs/(plan['installer']+'.ready')
    marker.write_text((hashlib.sha256(b'incomplete').hexdigest()+'\n')*len(outputs))
    work = root/'instances'/key
    work.mkdir(parents=True)
    proc = subprocess.run(['java', '-XX:ActiveProcessorCount=3', '-Xmx1200m',
                           '-cp', '../../cheems-bootstrap.jar:../..', '-Dcheems.forge='+key,
                           '-DlibraryDirectory=../../libraries', 'ForgeInstallProbe'],
                          cwd=work, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=240)
    if proc.returncode or b'PASS processors and cache reuse' not in proc.stdout:
        raise RuntimeError(proc.stdout.decode(errors='replace')[-1200:])
    assert hashlib.sha256(outputs[0].read_bytes()).hexdigest() == pin
    assert [hashlib.sha1(p.read_bytes()).hexdigest() for p in outputs[1:]] == expected
    assert marker.read_text().splitlines() == [hashlib.sha256(p.read_bytes()).hexdigest() for p in outputs]
    print(key, 'PASS corrupted cache rejected, repaired and reused', pin, flush=True)


if __name__ == '__main__':
    for profile in json.loads((ROOT/'runtime/forge-117-stable.json').read_text()):
        with tempfile.TemporaryDirectory() as tmp:
            verify(Path(sys.argv[1]).resolve(), Path(tmp), profile)
