"""Extend the pinned disposable Android fixture. No edits to packaged controls."""
from pathlib import Path
import os

assert os.environ['MODE']=='pickrender' or (
    os.environ['MODE']=='pickforge12' and os.environ['GAME'] in ('1.16.5','1.18.2'))
base=Path('device/host')
p=base/'local-singleplayer.py'
source=p.read_text()


def change(old,new):
    global source
    assert source.count(old)==1,old
    source=source.replace(old,new)


# Save the initial frame even when world meshes arrive late. Use independent
# screenshots after warmup; never overwrite or discard the initial frame.
change('    capture(f"joined-{n}")','''    capture(f"initial-{n}")
    time.sleep(16)
    capture(f"joined-{n}")''')
change('    capture(f"look-{n}")','''    capture(f"look-{n}")
    # Perspective key assigned in the CI instance only. Capture the player
    # model, then restore the original camera before pausing.
    for camera in ("behind","front","restored"):
        tap(1100,634)
        time.sleep(5)
        capture(f"{camera}-{n}")''')
change('''    tap(102,72)
    time.sleep(4)
    capture(f"pause-{n}")
    assert ui["paused"](), "Missing pause menu"''','''    start=time.monotonic()
    tap(102,72)
    time.sleep(4)
    capture(f"pause-first-{n}")
    while time.monotonic()-start<65 and not ui["paused"]():
        assert ui["same_process"](pid)
        time.sleep(1)
    capture(f"pause-{n}")
    print("Esc sample",n,round(time.monotonic()-start,2),flush=True)
    assert ui["paused"](), "Missing pause menu"''')
# Do not repeat the Save click over the title screen (Realms is nearby).
change('''    for attempt in range(3):
        adb("input","swipe","629",save,"629",save,"380")
        time.sleep(4)
        if "Stopping server" in adb("tail","-160",log) or not ui["paused"](): break''',
       '''    adb("input","swipe","629",save,"629",save,"380")
    print("Single save tap",n,save,flush=True)''')
change('    time.sleep(15)\n    levels=', '    time.sleep(25)\n    levels=')
change('            join(pid,1)','''            first=join(pid,1)
            assert pkg=="win.cheems.launcher.lab"
            import gzip,hashlib,tempfile
            def validate_level(path):
                with tempfile.TemporaryDirectory() as tmp:
                    target=Path(tmp)/"level.dat"
                    subprocess.run(["adb","pull",path,str(target)],check=True,timeout=90)
                    data=gzip.decompress(target.read_bytes())
                    assert data.startswith(b"\\x0a") and all(k in data for k in (b"LevelName",b"Player",b"DataVersion"))
                    digest=hashlib.sha256(data).hexdigest()
                    print("Persisted world NBT",digest,flush=True)
                    return digest
            digest=validate_level(first)
            second_pid=start_local(False)
            assert validate_level(first)==digest
            assert join(second_pid,2)==first
            validate_level(first)
            print("Reopened and resaved shader world after restart",flush=True)''')
compile(source,str(p),'exec')
p.write_text(source)
p=base/'independent-test.sh'
shell=p.read_text()
old='onboardAccessibility:false\\n'
assert shell.count(old)==1
p.write_text(shell.replace(old,old+'key_key.jump:key.keyboard.unknown\\nkey_key.togglePerspective:key.keyboard.space\\n'))
