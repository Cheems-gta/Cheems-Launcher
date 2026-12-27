"""Exercise clean installs and damaged-cache recovery on disposable copies only.

Input must contain a trusted locally built cheems-bootstrap.jar, compiled
ForgeInstallProbe.class, checksum-verified libraries and official vanilla jars.
No installed profile or original library is modified.
"""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
SOURCE = Path(sys.argv[1]).resolve()


def copy(root, name):
    target = root/name
    target.parent.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(SOURCE/name, target)


def verify(root, case):
    spec = case['profile']
    plan = json.loads((ROOT / 'cheems_ui/assets/forge' / (spec+'.json')).read_text())
    game = plan['game']
    for file in ('cheems-bootstrap.jar','ForgeInstallProbe.class', f'versions/{game}/{game}.jar'):
        copy(root, file)
    for path, (_, size, digest) in plan['files'].items():
        file = 'libraries/'+path
        copy(root, file)
        data = (root/file).read_bytes()
        algorithm = {40:'sha1',64:'sha256',128:'sha512'}[len(digest)]
        if len(data)!=size or hashlib.new(algorithm,data).hexdigest()!=digest:
            raise ValueError(path)
    libs = root/'libraries'
    # Seed partial files plus a stale local marker consistent with those partial files.
    # The independently pinned installer outputs must still force a full repair.
    output = [libs/path for path in plan['outputs']]
    partial = b'interrupted'
    for path in output+[libs/path for path in plan.get('embedded',{})]:
        path.parent.mkdir(parents=True,exist_ok=True)
        path.write_bytes(partial)
    (libs/(plan['installer']+'.ready')).write_text(
        (hashlib.sha256(partial).hexdigest()+'\n')*len(output))
    run = root/'instances'/spec
    run.mkdir(parents=True)
    with (run/'test.log').open('w') as log:
        subprocess.run(['java','-XX:ActiveProcessorCount=3','-Xmx1200m',
                        '-cp','../../cheems-bootstrap.jar:../..','-Dcheems.forge='+spec,
                        '-DlibraryDirectory=../../libraries','ForgeInstallProbe'],
                       cwd=run, stdout=log, stderr=subprocess.STDOUT,timeout=180,check=True)
    for path,digest in plan.get('embedded',{}).items():
        if hashlib.sha256((libs/path).read_bytes()).hexdigest()!=digest:
            raise ValueError(path)
    if [hashlib.sha1(p.read_bytes()).hexdigest() for p in output]!=plan['outputSha1']:
        raise ValueError('Unrepaired output')
    print(spec,'recovered partial outputs and reused verified cache',flush=True)


for case in json.loads(Path(__file__).with_name('verification-39.25.json').read_text())['forge']:
    if 'processors' in case:
        with tempfile.TemporaryDirectory() as tmp:
            verify(Path(tmp),case)
