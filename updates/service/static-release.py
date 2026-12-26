"""Prepare non-overwriting Worker assets, retaining every older KV release."""
from pathlib import Path
import argparse, hashlib, json, re
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('catalogue',type=Path)
parser.add_argument('folder',type=Path,help='Directory of verified signed APKs')
parser.add_argument('output',type=Path)
parser.add_argument('--current', required=True)
args=parser.parse_args()
records=json.loads(args.catalogue.read_text())
assets={}
versions=set()
block=16*1024**2
for r in records:
    version=r['version']
    if not re.fullmatch(r'cheems[.][0-9]{1,6}([.][0-9]{1,4})?',version) or version in versions:
        parser.error('Invalid version')
    versions.add(version)
    if (set(r)-{'version','size','code','sha256','assets'} or type(r.get('assets',False)) is not bool or
        type(r['size']) is not int or not 0<r['size']<=2**30 or type(r['code']) is not int or r['code']<1 or
        not re.fullmatch(r'[a-f0-9]{64}',r['sha256'])):
        parser.error('Invalid manifest entry')
    if not r.get('assets'):continue
    digest=hashlib.sha256()
    n=0
    with (args.folder / ('Cheems-Launcher-'+version+'.apk')).open('rb') as apk:
        while part:=apk.read(block):
            digest.update(part)
            assets['/signed/'+r['sha256']+'/'+str(n)+'.bin']={'hash':hashlib.sha256(part).hexdigest()[:32],'size':len(part)}
            n+=1
        if apk.tell()!=r['size'] or digest.hexdigest()!=r['sha256']:
            parser.error('APK mismatch for '+version)
if args.current not in versions or not assets:parser.error('Missing current version or assets')
worker=Path(__file__).with_name('worker.mjs').read_text()
worker=worker.replace('__RELEASES__',json.dumps(records,separators=(',',':'))).replace('__CURRENT__',json.dumps(args.current))
args.output.mkdir(exist_ok=True,parents=True)
(args.output/'worker.mjs').write_text(worker)
(args.output/'assets.json').write_text(json.dumps(assets))
