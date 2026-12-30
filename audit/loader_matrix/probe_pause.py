"""Measure first Esc response in a fresh, isolated 1.21.1 Iris test world."""
from pathlib import Path
import os

assert os.environ['GAME']=='1.21.1' and os.environ['MODE']=='pickrender'
stage=os.environ['STAGE']
duration={'tap':125,'hold':750}[stage]
p=Path('device/host/local-singleplayer.py')
s=p.read_text()
old='''    tap(102,72)
    time.sleep(4)
    capture(f"pause-{n}")
    assert ui["paused"](), "Missing pause menu"'''
assert s.count(old)==1
s=s.replace(old,'''    start=time.monotonic()
    adb("input","swipe","102","72","102","72","@duration@")
    # No extra Esc events. Preserve the original 4-second snapshot.
    time.sleep(4)
    capture("pause-first")
    while time.monotonic()-start<60:
        if ui["paused"]():
            break
        assert ui["same_process"](pid)
        time.sleep(1)
    capture(f"pause-{n}")
    print("Esc probe @duration@ ms, sample time",round(time.monotonic()-start,2),flush=True)
    assert ui["paused"](), "Missing pause menu"'''.replace('@duration@',str(duration)))
p.write_text(s)
