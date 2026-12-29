"""Stage a fresh copy of the same Lab save and inspect before/after frames."""
from pathlib import Path
import os
import tarfile
import hashlib

stage = os.environ['STAGE']
mode = os.environ['MODE']
assert os.environ['GAME'] == '1.21.1'
assert (stage,mode) in [('vanilla','pickvanilla'), ('loader','pickbarefabric'),
                        ('before','pickrender'), ('after','pickrender'), ('disabled','pickrender'), ('staging','pickrender'),
                        ('sodium','pickrender'), ('angle','pickrender'), ('softpipe','pickrender'), ('softwait','pickrender'), ('wait','pickrender'), ('culling','pickrender')]
base = Path('device/host')
local = base/'local-singleplayer.py'
ui = base/'independent-test.py'
shell = base/'independent-test.sh'

def patch(file, old, new):
    source = file.read_text()
    if source.count(old)!=1:
        raise ValueError((file,old))
    file.write_text(source.replace(old,new))

def import_save(archive,folder):
    with tarfile.open(archive,'r:') as tar:
        for member in tar:
            parts=Path(member.name).parts
            if not parts or parts[0]!='New World' or '..' in parts or not (member.isdir() or member.isfile()):
                raise ValueError(member.name)
        tar.extractall(folder,filter='data')
    world=folder/'New World'
    assert (world/'level.dat').stat().st_size>0 and any((world/'region').glob('*.mca'))
    print('QA save level.dat SHA256',hashlib.sha256((world/'level.dat').read_bytes()).hexdigest())

if stage=='loader':
    patch(ui,'"pickbarefabric":"Fabric 0.19.5"', '"pickbarefabric":"Fabric 0.16.14"')
    patch(local,'if mode in ("pickrender","pickrenderforge","pickfabric",',
                'if mode in ("pickbarefabric","pickrender","pickrenderforge","pickfabric",')
if stage in ('disabled','sodium'):
    patch(shell,"printf 'enableShaders=true", "printf 'enableShaders=false")
    patch(local,'        assert "CheemsTest.zip" in adb("cat",log)',
          '''        assert "Using shaderpack: CheemsTest.zip" not in adb("cat",log)
        assert "enableShaders=false" in adb("cat",instance+"/config/iris.properties")''')
    patch(local,'    if mode in ("iris","oculus","pickrender","pickrenderforge"):\n        proof=adb("cat",log)',
          '    if mode in ("iris","oculus","pickrenderforge"):\n        proof=adb("cat",log)')
patch(local,'    assert not adb("find",instance+"/saves","-name","level.dat")',
      '''    assert adb("find",instance+"/saves","-name","level.dat")==instance+"/saves/New World/level.dat"
    print("Device level.dat SHA256",adb("sha256sum",shlex.quote(instance+"/saves/New World/level.dat")),flush=True)''')
patch(local,'            join(pid,1)\n        else:\n            ui["quit_game"](parent,1)',
      '''            assert ui["same_process"](pid)
            if mode=="pickbarefabric":
                assert "fabric loader 0.16.14" in proof and not adb("find",instance+"/mods","-name","*.jar")
            if mode=="pickrender":
                assert "iris 1.8.8" in proof and "sodium 0.6.13" in proof
            join(pid,2)
        else:
            ui["quit_game"](parent,1)''')
patch(local,'    capture(f"joined-{n}")','''    capture(f"joined-{n}")
    assert ui["same_process"](pid), "Process exited after login"
    controls_visible(True,playing=True)
    time.sleep(15)
    capture("settled")
    assert ui["same_process"](pid)''')
patch(local,'    capture(f"look-{n}")','''    capture(f"look-{n}")
    adb("input","swipe","514","238","515","528","640")
    time.sleep(6)
    capture("ground")
    assert ui["same_process"](pid)
    controls_visible(True,playing=True)''')
folder=Path(os.environ['RUNNER_TEMP'])/'data/instances'/('1.21.1' if stage=='vanilla' else '1.21.1-fabric')/'saves'
import_save(Path('fixture/world.tar'),folder)

if stage in ('staging','culling'):
    # Isolated control, not a change to the app or an existing user's options.
    config=folder.parent/'config'/'sodium-options.json'
    config.parent.mkdir(exist_ok=True)
    if stage=='culling':
        config.open('x').write('{"performance":{"use_block_face_culling":false,"use_fog_occlusion":false}}')
    else:
        config.open('x').write('{"advanced":{"use_advanced_staging_buffers":false}}')

    patch(local,'            join(pid,2)', '''            print("Sodium config",adb("cat",instance+"/config/sodium-options.json"),flush=True)
            join(pid,2)''')

if stage=='sodium':
    # Only after verifying both downloaded JARs, in the disposable Lab sandbox.
    patch(local,'    offline()\n    assert adb("find",instance+"/saves"', '''    offline()
    assert instance=="/data/user/0/win.cheems.launcher.lab/files/instances/1.21.1-fabric"
    iris=instance+"/mods/iris-fabric-1.8.8+mc1.21.1.jar"
    adb("mv",iris,iris+".disabled")
    assert adb("ls",instance+"/mods/*.jar")==instance+"/mods/sodium-fabric-0.6.13+mc1.21.1.jar"
    assert adb("find",instance+"/saves"''')
    patch(local, 'assert "iris 1.8.8" in proof and "sodium 0.6.13" in proof',
          '''assert "iris 1.8.8" not in proof and "sodium 0.6.13" in proof
                print("Confirmed only Sodium 0.6.13, Iris disabled",flush=True)''')

if stage in ('wait','softwait'):
    # Slow drivers can still show Loading terrain after the server join.
    patch(local,'    capture(f"joined-{n}")',
          '''    wait_ui("疾跑",160)
    time.sleep(5)
    capture(f"joined-{n}")''')
