"""Extend the pinned disposable Android fixture. No edits to packaged controls."""
from pathlib import Path
import os

assert os.environ['MODE'] in ('pickrender','pickrenderforge') or (
    os.environ['MODE']=='pickforge12' and os.environ['GAME'] in ('1.16.5','1.18.2','1.19','1.19.1','1.19.2'))
base=Path('device/host')
p=base/'local-singleplayer.py'
source=p.read_text()


def change(old,new):
    global source
    assert source.count(old)==1,old
    source=source.replace(old,new)


# Accessibility onboarding is a different screen even if the title has
# already been logged. Match both lower rows before tapping Continue.
change('    capture(f"menu-{n}")','''    capture(f"menu-{n}")
    xs=[438,453,467,478,490,797,811,825,836,844]
    entry=buttons(xs)
    if any(570<y<610 for y in entry) and any(655<y<686 for y in entry):
        print("Observed onboarding",entry,flush=True)
        tap(632,entry[-1])
        for _ in range(30):
            time.sleep(1)
            assert ui["same_process"](pid)
            if any(abs(y-354)<10 or abs(y-309)<10 for y in buttons(xs)):
                break
        else: raise AssertionError("No title after accessibility setup")
        capture(f"after-onboarding-{n}")''')

# Save the initial frame even when world meshes arrive late. Use independent
# screenshots after warmup; never overwrite or discard the initial frame.
change('    capture(f"joined-{n}")','''    capture(f"initial-{n}")
    # Server join precedes the first rendered client frame, especially
    # on software rasterizers. Keep the original independent final checks.
    deadline=time.monotonic()+130
    while True:
        assert ui["same_process"](pid)
        raw=subprocess.check_output(["adb","exec-out","screencap"],timeout=20)
        offset=len(raw)-1280*720*4
        assert offset in (12,16)
        def pixel(x):
            i=offset+4*(1280*360+x)
            return raw[i:i+3]
        a,b=pixel(304),pixel(336)
        if min(a[0],a[2],b[1],b[2])>220 and max(a[1],b[0])<40:
            print("Observed shader frame",n,round(130+time.monotonic()-deadline,2),flush=True)
            time.sleep(20)
            break
        if time.monotonic()>=deadline:
            break
        time.sleep(3)
    capture(f"joined-{n}")''')
change('    capture(f"look-{n}")','''    time.sleep(6)
    capture(f"look-{n}")
    # Keep real world views separate from the player model in the
    # inventory. Old clients may reset key bindings on first startup.
    for camera in ("behind","front","restored"):
        tap(1100,634)
        time.sleep(5)
        capture(f"{camera}-{n}")
    tap(998,634)
    time.sleep(8)
    capture(f"inventory-{n}")
    tap(102,72)
    time.sleep(8)
    capture(f"resumed-{n}")
    controls_visible(True,playing=True)''')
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
