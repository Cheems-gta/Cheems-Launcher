"""Only for isolated Lab test devices. Install unmodified author archives, never repack."""
from pathlib import Path
from hashlib import sha512
import os, json, subprocess, sys, zipfile, re

# Iris 1.1 may log successful pack selection before the first world draw.
# The old pipeline then reports a vanilla fallback without disabling the setting.
FAILURE_WORDS = (
    "shader compilation failed", "shader program linking failed", "failed to create shader rendering pipeline",
    "failed to load shaderpack", "failed to compile shader", "shaderpack disabled", "using fallback",
    "shaderpack has been disabled", "shaders disabled", "shaderpack is disabled", "failed to link shader",
    "falling back to vanilla shaders", "couldn't load newworldrenderingpipeline", "couldn't compile vertex program",
    "couldn't compile fragment program", "invalid shaders/core/", "shadercompileexception", "disabling shaders",
    "source=shader compiler, type=error", "failed to compile program", "program link log for sodium:",
    "unable to compile shader", "failed to link program",
)


def fetch(url, target):
    subprocess.run(['curl','-A','CheemsLauncher/AndroidLab (github.com/Cheems-gta/Cheems-Launcher)',
                    '-fsSL','--proto','=https','--retry','3','--max-time','75',url,'-o',str(target)],check=True)

def prepare(plan, base):
    game=os.environ['GAME']
    assert game in ('1.17','1.17.1','1.18','1.18.1','1.20.1','1.21.1','1.16.5')
    assert not plan.get('geometry') and not plan.get('chunkControl')
    pin=json.loads(Path('audit/loader_matrix/third-party-pins.json').read_text())[plan['pack']]
    key=pin['id']
    meta=base/'pack-version.json'
    fetch('https://api.modrinth.com/v2/version/'+key,meta)
    rec=json.loads(meta.read_text())
    assert rec['id']==key and rec['project_id']==pin['project_id'] and rec['version_type']=='release'
    assert game in rec['game_versions'] and 'iris' in rec['loaders']
    f,=[f for f in rec['files'] if f['primary']]
    name=pin['filename']
    assert re.fullmatch(r'[A-Za-z0-9_.+-]+\.zip',name)
    url=f"https://cdn.modrinth.com/data/{pin['project_id']}/versions/{key}/{name}"
    assert f['url']==url and f['filename']==name and f['hashes']['sha512']==pin['sha512']
    target=base/name
    fetch(url,target)
    assert f['size']==pin['size']==target.stat().st_size and sha512(target.read_bytes()).hexdigest()==pin['sha512']
    with zipfile.ZipFile(target) as z:
        assert z.testzip() is None and any(p.endswith('/gbuffers_terrain.vsh') for p in z.namelist())
    print('Verified author pack',game,key,url,pin['sha512'],flush=True)
    shell=base/'independent-test.sh'
    s=shell.read_text()
    test='python3 host/test-shader.py "$dest/shaderpacks/CheemsTest.zip"'
    assert s.count(test)==3 and s.count('shaderPack=CheemsTest.zip')==1
    s=s.replace(test,'cp "host/'+name+'" "$dest/shaderpacks/'+name+'"',1).replace('shaderPack=CheemsTest.zip','shaderPack='+name)
    shell.write_text(s)
    ui=base/'independent-test.py'
    ui.write_text(ui.read_text().replace('CheemsTest.zip',name))
    path=base/'local-singleplayer.py'
    s=path.read_text().replace('CheemsTest.zip',name)
    # Unmodified releases have no Cheems colour markers. Require the actual
    # archive digest on device, both load messages and distinct views instead.
    a=s.index('    deadline=time.monotonic()+130')
    b=s.index('    capture(f"joined-{n}")',a)
    s=s[:a]+'''    wait_ui("疾跑",180)
    time.sleep(30)
    assert ui["same_process"](pid)
'''+s[b:]
    a=s.index('        raw=subprocess.check_output',s.index('    capture(f"joined-{n}")'))
    b=s.index('    if mode=="keyboard":',a)
    s=s[:a]+'''        import hashlib
        filename=PACK_NAME
        installed=log.rsplit("/logs/",1)[0]+"/shaderpacks/"+filename
        digest=hashlib.sha512(subprocess.check_output(["adb","exec-out","cat",installed],timeout=30)).hexdigest()
        assert digest==PACK_DIGEST
        loaded=[l for l in proof.splitlines() if "Using shaderpack: "+filename in l]
        bad=[l for l in proof.splitlines() if any(word in l.lower() for word in FAILURE_WORDS)]
        print("Author shader log",n,loaded,bad[:4],flush=True)
        assert loaded and not bad
        print("Verified active archive",n,filename,digest,flush=True)
'''.replace('FAILURE_WORDS', repr(FAILURE_WORDS)).replace('PACK_NAME',repr(name)).replace('PACK_DIGEST',repr(pin['sha512']))+s[b:]
    compile(s,str(path),'exec')
    path.write_text(s)

def check(folder):
    from render_evidence import sample, world_pair
    for n in (1,2):
        views={}
        for stem in ('initial','joined','look','behind','front','inventory','restored','pause','saved','quit'):
            p=folder/f'{stem}-{n}.png'
            views[p.name]=sample(p)
        print('Author pack frames',n,json.dumps(views),flush=True)
        assert world_pair(views,False), 'Missing distinct textured views'
    print('Author pack capture complete. Manual review of effects required.')

if __name__=='__main__':
    if len(sys.argv)>1:
        check(Path(sys.argv[1]))
    else:
        prepare(json.loads(Path('audit/loader_matrix/render-run.json').read_text()),Path('device/host'))
