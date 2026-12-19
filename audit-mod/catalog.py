"""Validate real pinned ordinary Mod files. Only read archives, never execute their classes."""
import csv, sys, json, subprocess, hashlib, zipfile, concurrent.futures
from pathlib import Path
src,root=map(Path,sys.argv[1:])
cache=root/'mod-cache'
cache.mkdir(exist_ok=True,parents=True)
items=json.loads((src/'cheems_ui/assets/forge/components.json').read_text())
tasks={}
cases=[]
for key,parts in items.items():
    for name,choices in parts.items():
        if name in ('BSL','Complementary Reimagined'):continue
        for v in choices:
            j=v['file']
            assert j['url'].startswith('https://cdn.modrinth.com/') and j['size']<256*1024*1024
            h=j['hashes']['sha512']
            tasks[h]=j
            cases.append([*key.split('-'),name,j['filename'],h])
def check(h):
    j=tasks[h]
    f=cache/(h+'.jar')
    if not f.is_file():
        p=subprocess.run(['curl','--proto','=https','--max-time','35','-fsSL','--retry','2','--max-filesize',str(j['size']),j['url'],'-o',str(f)],capture_output=True)
        if p.returncode:
            f.unlink(missing_ok=True)
            return 'HTTP '+p.stderr.decode().splitlines()[-1][:90]
    if f.stat().st_size!=j['size'] or hashlib.sha512(f.read_bytes()).hexdigest()!=h: return 'Digest error'
    try:
        with zipfile.ZipFile(f) as z:
            if z.testzip() is not None:return 'Bad ZIP'
    except zipfile.BadZipFile:return 'Bad ZIP'
    return 'verified'
with concurrent.futures.ThreadPoolExecutor(6) as pool:
    results=dict(zip(tasks,pool.map(check,tasks)))
with (root/'files.tsv').open('w') as f:
    for row in cases: print(*row,results[row[-1]],sep='\t',file=f)
print(len(cases),'choices',len(results),'unique',list(results.values()).count('verified'),'verified')
