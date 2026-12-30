"""Separate renderer retest from Maven outages. Only populate disposable CI staging.
No replacements in the app, no artifact or checksum changes. The installer checks
every cached dependency again. Do not count this as an online download pass.
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import hashlib
import json
import os
import subprocess
import tempfile

assert os.environ['MODE']=='pickforge12' and os.environ['STAGE']=='reopen'
game=os.environ['GAME']
profile={'1.16.5':'1.16.5-forge-36.2.41','1.18.2':'1.18.2-forge-40.3.11',
         '1.19':'1.19-forge','1.19.2':'1.19.2-forge'}[game]
files=json.loads(Path('cheems_ui/assets/forge/'+profile+'.json').read_text())['files']
base=Path(os.environ['RUNNER_TEMP'])/'data/libraries'
maven='https://maven.minecraftforge.net/'


def stage(key):
    url,size,digest=files[key]
    assert 0<size<=128*1024*1024 and url==maven+key
    algo={40:hashlib.sha1,64:hashlib.sha256}[len(digest)]
    target=base/key
    assert target.resolve().is_relative_to(base.resolve())
    def valid(f):
        return f.is_file() and f.stat().st_size==size and algo(f.read_bytes()).hexdigest()==digest
    if valid(target):
        return 1
    assert not target.exists()
    target.parent.mkdir(exist_ok=True,parents=True)
    for mirror in (maven,'https://repo.maven.apache.org/maven2/',
                   'https://maven.neoforged.net/releases/','https://bmclapi2.bangbang93.com/maven/'):
        with tempfile.TemporaryDirectory(dir=target.parent) as tmp:
            part=Path(tmp)/'pending'
            r=subprocess.run(['curl','-fsL','--proto','=https','--max-redirs','4','--max-time','25',
                              '--max-filesize',str(size),'-o',str(part),'-w','%{http_code}',mirror+key],
                             stdout=subprocess.PIPE,text=True)
            if r.returncode==0 and valid(part):
                part.rename(target)
                return 1
            print('Cache miss',key,mirror,r.stdout,r.returncode,flush=True)
    print('Missing verified library',key,flush=True)
    return 0


keys=[k for k,v in files.items() if v[0].startswith(maven)]
with ThreadPoolExecutor(4) as workers:
    n=sum(workers.map(stage,keys))
print('Verified Forge render cache',profile,n,'of',len(keys),flush=True)
# Remaining misses must go through the regular installer, never mark them ready.
