"""Read small public release documents. Cache only on explicit request, never as a live fallback."""
from hashlib import sha256
from pathlib import Path
from urllib.parse import urlsplit
from urllib.request import urlopen, Request
import os, time, threading

_locks = [threading.Lock() for _ in range(61)]
def fetch(url):
    if urlsplit(url).scheme != 'https':
        raise ValueError('HTTPS required')
    fingerprint = sha256(url.encode()).hexdigest()
    directory = os.environ.get('CHEEMS_META_CACHE')
    path = Path(directory) / fingerprint if directory else None
    with _locks[int(fingerprint[:6],16)%len(_locks)]:
        if path and path.is_file():
            return path.read_bytes()
        for attempt in range(3):
            try:
                req=Request(url, headers={'User-Agent':'Cheems-gta/Cheems-Launcher/39.22 (https://github.com/Cheems-gta/Cheems-Launcher)'})
                with urlopen(req,timeout=16) as r:
                    if r.status != 200 or r.url!=url:
                        raise ValueError('unexpected status or redirected URL')
                    data=r.read(16*1024**2 + 1)
                    if not data or len(data)>16*1024**2:
                        raise ValueError('invalid size')
                break
            except OSError as error:
                if getattr(error,'code',0) in (401,403,404,410) or attempt==2: raise
                time.sleep(1+attempt)
        if path:
            path.parent.mkdir(parents=True,exist_ok=True)
            stage = path.with_suffix('.'+str(os.getpid())+'.part')
            stage.write_bytes(data)
            stage.replace(path)
        return data
