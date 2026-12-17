"""Read back a pinned public release in HTTP ranges, including SHA-256 and response boundaries."""
import concurrent.futures, hashlib, json, sys, subprocess, tempfile
release=json.load(open(sys.argv[1]))
url='https://updates.cheems.win/android/Cheems-Launcher-'+release['version']+'.apk'
size=release['size']
step=16*1024*1024
def verify(i):
    start=i*step
    end=min(start+step,size)-1
    with tempfile.NamedTemporaryFile() as headers, tempfile.NamedTemporaryFile() as body:
        subprocess.check_call(['curl','--proto','=https','--fail','--silent','--show-error','--retry','4','--retry-all-errors','-o',body.name,
            '--max-time','100','--range',f'{start}-{end}','-D',headers.name,url])
        data=body.read()
        lines=headers.read().decode('latin1').lower().splitlines()
        if f'content-range: bytes {start}-{end}/{size}' not in lines:
            raise ValueError('Wrong range or redirect')
        if hashlib.sha256(data).hexdigest()!=release['blocks'][i]:raise ValueError('Wrong digest')
    print(i,len(data),'verified',flush=True)
with concurrent.futures.ThreadPoolExecutor(2) as pool:
    list(pool.map(verify,range(len(release['blocks']))))
