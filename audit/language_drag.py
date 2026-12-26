"""Android one-finger language scrolling on Minecraft 1.12.2, GUI scale 2."""
import struct
import subprocess
import time

def mask():
    frame = subprocess.check_output(["adb", "exec-out", "screencap"], timeout=30)
    w,h = struct.unpack_from("<II",frame)
    assert (w,h)==(1280,582)
    pixels = frame[-w*h*4:]
    # Bright glyphs only, excluding the title and button rows.
    return {i for i in range(88*w,438*w) if 466<i%w<814 and pixels[i*4]>=216
            and pixels[i*4+1]>=216 and pixels[i*4+2]>=216}

def exercise(adb,tap,capture,instance,pid,same_process):
    def lang():
        return adb("grep","^lang:",instance+"/options.txt").strip()
    def snap(label):
        time.sleep(1.1)
        capture("lang-"+label)
        assert same_process(pid)
        return mask()
    selected = lang()
    tap(412,428)  # Globe in the main menu
    time.sleep(1)
    initial = prev = snap("00-first")
    changes = []
    unexpected = []
    print("Starting language",selected,"glyph pixels",len(initial),flush=True)
    for j, (x, start, end, duration) in enumerate([
            (610,392,157,360), (682,376,142,170), (530,363,167,680),
            (733,384,167,320), (620,365,126,120),
            (606,146,375,370), (676,146,375,180), (568,145,387,700),
            (720,142,405,380), (617,126,419,350), (622,128,420,170),
            (662,125,421,190)],1):
        adb("input","swipe",str(x),str(start),str(x),str(end),str(duration))
        current = snap("%02d-%s"%(j,"up" if end<start else "down"))
        diff = len(current^prev)
        delta = len(current^initial)
        current_lang = lang()
        print("Drag",j,"duration",duration,"changed",diff,"distance to top",delta,
              "language",current_lang,flush=True)
        if current_lang and current_lang!=(selected or "lang:en_us"):
            unexpected.append(j)
        changes.append(diff)
        prev = current
    tap(736,528) # Done
    time.sleep(1.2)
    capture("lang-done")
    assert sum(v>500 for v in changes[:5])==5,changes
    assert sum(v>500 for v in changes[5:])>=2,changes
    assert len(prev^initial)<500, "not back at the first language"
    assert not unexpected, "drag changed selected language: "+str(unexpected)
