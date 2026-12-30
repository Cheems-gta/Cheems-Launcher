"""Check actual pinned archives, without running third-party bytecode or installing."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha512
from pathlib import Path
from urllib.parse import urlparse
import json
import subprocess
import sys
import zipfile

ASSETS=Path(__file__).resolve().parents[2]/'cheems_ui/assets/forge'
ENGINES={'YL57xq9U':'Iris','GchcoXML':'Oculus','ndV543Q3':'NeOculus'}


def verify(file,cache):
    digest=file['hashes']['sha512']
    assert len(digest)==128 and all(c in '0123456789abcdef' for c in digest)
    path=cache/digest
    url=urlparse(file['url'])
    assert url.scheme=='https' and url.netloc=='cdn.modrinth.com'
    result={'name':file['filename'],'sha512':digest,'ok':False}
    try:
        if not path.exists():
            subprocess.run(['curl','--fail','--silent','--show-error','--retry','2',
                            '--max-time','40','--max-filesize',str(file['size']),
                            '-o',str(path),file['url']],check=True)
        if path.stat().st_size!=file['size'] or sha512(path.read_bytes()).hexdigest()!=digest:
            raise ValueError('Size or SHA-512 mismatch')
        with zipfile.ZipFile(path) as jar:
            entries=jar.namelist()
            if sum(i.file_size for i in jar.infolist())>300000000:
                raise ValueError('Audit size limit')
            bad=jar.testzip()
            if bad:
                raise ValueError('CRC failure '+bad)
            result['metadata']=[s for s in ('fabric.mod.json','quilt.mod.json','META-INF/mods.toml',
                                           'META-INF/neoforge.mods.toml') if s in entries]
            result['chunkMixin']=any('mixin/features/chunk_rendering/' in s for s in entries)
            result['oldPatcher']=any(s.endswith('/TriforcePatcher.class') for s in entries)
            result['colorConversion']='colorSpace.csh' in entries
            if 'fabric.mod.json' in entries:
                doc=json.loads(jar.read('fabric.mod.json'))
                result['fabricDepends']=doc.get('depends',{})
                result['nested']=[x['file'] for x in doc.get('jars',[]) if x['file'] in entries]
        result['ok']=True
    except (OSError,ValueError,subprocess.CalledProcessError,zipfile.BadZipFile) as e:
        result['error']=str(e)
        path.unlink(missing_ok=True)
    return result


def run(cache,dest):
    cache.mkdir(parents=True,exist_ok=True)
    routes=[]
    files={}
    for source in ('shaders','neoculus'):
        for key,recipe in json.loads((ASSETS/(source+'.json')).read_text()).items():
            game,loader=key.rsplit('-',1)
            engine,=[ENGINES[a['project_id']] for a in recipe if a['project_id'] in ENGINES]
            for a in recipe:
                file=a['file']
                if a['id'] in files:
                    assert file['hashes']==files[a['id']]['hashes']
                files[a['id']]=file
            routes.append(dict(game=game,loader=loader,engine=engine,files=[a['id'] for a in recipe]))
    with ThreadPoolExecutor(4) as pool:
        records=dict(zip(files,pool.map(lambda f:verify(f,cache),files.values())))
    dest.write_text(json.dumps(dict(files=records,routes=routes),ensure_ascii=False,indent=2)+'\n')
    print(len(routes),'recipes',len(records),'distinct releases',sum(r['ok'] for r in records.values()),'verified')


if __name__=='__main__':
    run(*map(Path,sys.argv[1:]))
