"""Smoke test on an empty emulator with the official trial profile."""
from pathlib import Path
import os
import re
import subprocess
import struct
import time
import xml.etree.ElementTree as ET

def adb(*args):
    return subprocess.run(["adb", "shell", *args], capture_output=True, timeout=30, text=True).stdout.strip()

def capture(name):
    with Path(f"evidence/{name}.png").open("wb") as file:
        subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=file, check=True)

def click(label):
    adb("uiautomator", "dump", "/sdcard/screen.xml")
    xml = adb("cat", "/sdcard/screen.xml")
    if not xml.startswith("<?xml"):
        return False
    for node in sorted(ET.fromstring(xml).iter("node"),key=lambda n:n.get("clickable")!="true"):
        if label not in node.get("content-desc", "") + node.get("text", "") or node.get("enabled") != "true":
            continue
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds")))
        capture({"开始游戏":"home", "同意并继续":"setup", "离线登录":"account", "创建并选择试玩档案":"picker"}.get(label, "screen"))
        print("Tap", label, node.get("bounds"), flush=True)
        if label == "离线登录":
            tap(943,175)  # Only in our fixed landscape/density fixture.
        else:
            tap((x1+x2)//2, (y1+y2)//2)
        return True
    return False

pkg = "win.cheems.launcher.autonomous"
mode = os.environ["MODE"]
version = mode if mode[0].isdigit() else "1.21.1"
instance = "/data/user/0/" + pkg + "/files/instances/" + version + ("-fabric" if mode == "fabric" else "")
log = instance + "/logs/latest.log"

def tap(x, y):
    adb("input", "swipe", str(x), str(y), str(x), str(y), "125")

def wait_for(pid, text, seconds=180):
    for _ in range(seconds // 3):
        assert adb("pidof", pkg + ":game") == pid
        if text in adb("tail", "-160", log):
            print("Observed", text, flush=True)
            return
        time.sleep(3)
    raise RuntimeError("No game log event: " + text)

def paused():
    # 1280 x 720 API 37 fixture. Only retry while both grey menu rows are visible.
    raw = subprocess.check_output(["adb", "exec-out", "screencap"], timeout=20)
    width, height, fmt = struct.unpack_from("<III", raw)
    assert (width, height) == (1280, 720) and fmt in (1, 2)
    offset = len(raw) - width * height * 4
    assert offset in (12, 16)
    for x, y in ((376, 238), (488, 222), (760, 224), (380, 520), (899, 522)):
        i = offset + (y * width + x) * 4
        pixel = raw[i:i+3]
        if max(pixel) - min(pixel) > 6 or not 80 < min(pixel) < 150:
            return False
    return True

def play(pid, number):
    tap(635, 353)  # Play Demo World
    time.sleep(7)
    capture(f"loading-{number}")
    wait_for(pid, "joined the game", 180)
    time.sleep(18)
    capture(f"joined-{number}")
    tap(797, 526)  # The demo instructions also appear on re-entry.
    time.sleep(5)
    capture(f"controls-{number}")
    adb("input", "swipe", "205", "525", "205", "444", "1400")  # left stick
    time.sleep(2)
    adb("input", "swipe", "515", "370", "754", "387", "550")
    time.sleep(3)
    capture(f"look-{number}")
    tap(102, 72)  # Cheems Esc
    time.sleep(4)
    capture(f"pause-{number}")
    assert paused(), "Pause menu missing"
    for attempt in range(3):
        adb("input", "swipe", "629", "523", "629", "523", "380")
        time.sleep(4)
        if "Stopping server" in adb("tail", "-160", log) or not paused():
            break
        print("Save button still visible after tap", attempt + 1, flush=True)
        capture(f"retry-{number}-{attempt}")
    wait_for(pid, "All dimensions are saved", 90)
    time.sleep(16)
    capture(f"saved-{number}")
    assert adb("ls", instance + "/saves/Demo_World/level.dat") == instance + "/saves/Demo_World/level.dat"

def quit_game(parent, number):
    tap(814, 606)  # Quit Game
    for _ in range(30):
        time.sleep(2)
        if _ == 6 and "Stopping!" not in adb("tail", "-80", log):
            capture("quit-retry")
            tap(859, 605)
        if _ == 10 and "Stopping!" not in adb("tail", "-80", log):
            adb("input", "swipe", "819", "605", "840", "605", "500")
            capture("hover")
        if not adb("pidof", pkg + ":game"):
            time.sleep(7)
            assert adb("pidof", pkg) == parent
            adb("uiautomator", "dump", "/sdcard/after.xml")
            xml = adb("cat", "/sdcard/after.xml")
            assert "开始游戏" in xml and "复制诊断" not in xml
            if mode != "26.1":
                assert "Stopping!" in adb("tail", "-80", log)
            capture(f"quit-{number}")
            print(f"Clean return to Cheems {number}", flush=True)
            return
    raise RuntimeError("Did not return to Cheems")

def run(number):
    if number > 1:
        # Archive fixture logs so a previous session cannot satisfy the texture check.
        adb("mv", log, log + f".{number-1}")
    for label in (["同意并继续", "离线登录", "创建并选择试玩档案"] if number == 1 else []) + (["原版 · 切换加载器", "Fabric 0.16.14"] if mode == "fabric" else []) + ["开始游戏"]:
        if mode.startswith("1.") and label == "开始游戏":
            time.sleep(2)
            tap(44,169)  # Versions tab
            time.sleep(2)
            assert click(version)
            time.sleep(3)
            capture("selected")
            adb("input", "keyevent", "BACK")
            time.sleep(1)
            tap(44,108)  # Home tab
            time.sleep(2)
        if label == "创建并选择试玩档案":
            time.sleep(2)
            adb("uiautomator", "dump", "/sdcard/picker.xml")
            xml = adb("cat", "/sdcard/picker.xml")
            for attempt in range(4):
                node = next((n for n in ET.fromstring(xml).iter("node") if n.get("class") == "android.widget.EditText"),None)
                if node is not None:
                    break
                if "创建并选择试玩档案" not in xml:
                    click("开始游戏")
                time.sleep(2)
                adb("uiautomator", "dump", "/sdcard/picker.xml")
                xml = adb("cat", "/sdcard/picker.xml")
            assert node is not None
            x1,y1,x2,y2 = map(int, re.findall(r"\d+", node.get("bounds")))
            tap((x1+x2)//2, (y1+y2)//2)
            time.sleep(1)
            adb("input", "text", "CheemsDemo")
            time.sleep(1)
            if "mInputShown=true" in adb("dumpsys", "input_method"):
                adb("input", "keyevent", "BACK")
            time.sleep(1)
        for _ in range(15):
            if click(label):
                break
            time.sleep(1)
        else:
            raise RuntimeError("Unavailable control " + label)
    home = adb("cat", "/sdcard/screen.xml")
    assert "CheemsDemo" in home and version in home
    parent = adb("pidof", pkg)
    pid = ""
    for step in range(105):
        current = adb("pidof", pkg + ":game")
        if pid and not current:
            time.sleep(6)
            raise RuntimeError("Unexpected game process exit")
        if current and not pid:
            pid = current
            assert parent and pid != parent
            print("Isolated game process active", flush=True)
        if not current and step in (2, 3, 5, 6, 7, 8):
            capture("preflight-" + str(step))
        if step == 25 and not current:
            raise RuntimeError("No isolated game process")
        if step in (1, 4, 12, 24, 45, 65, 90):
            capture("stage-" + str(step))
        latest = adb("tail", "-120", log)
        if "Created:" in latest and ("atlas" in latest.lower() or "textures/" in latest.lower()):
            time.sleep(16)
            assert adb("pidof", pkg + ":game") == pid and pid
            capture(f"rendered-{number}")
            print("Client created textures and survived initial resource loading", flush=True)
            if mode == "fabric":
                header = adb("head", "-80", log)
                assert "Fabric Loader 0.16.14" in header and "cheems_smoke 1.0.0" in header
                print("1.21.1 Fabric 0.16.14 discovered cheems_smoke 1.0.0", flush=True)
            if mode != "crash":
                if mode == "world":
                    play(pid, number)
                quit_game(parent, number)
                return
            assert adb("getprop", "ro.kernel.qemu") == "1" and pid.isdecimal()
            print("Injecting SIGABRT only into the disposable emulator game", flush=True)
            adb("kill", "-6", pid)
            for _ in range(9):
                time.sleep(3)
                adb("uiautomator", "dump", "/sdcard/diagnosis.xml")
                xml = adb("cat", "/sdcard/diagnosis.xml")
                if "复制诊断" in xml:
                    capture("report")
                    assert adb("pidof", pkg) == parent and not adb("pidof", pkg + ":game")
                    for label in ["Java 堆上限", "状态 6", "Android API 37", "崩溃线程", "SIGABRT"]:
                        print(label, label in xml, flush=True)
                    assert "Java 堆上限" in xml and "状态 6" in xml and "Android API 37" in xml
                    return
            raise RuntimeError("No diagnostic dialog after injected signal")
        time.sleep(3)
    raise RuntimeError("No game texture loading evidence")

try:
    for number in range(1, {"world": 2, "repeat": 10}.get(mode, 1) + 1):
        run(number)
finally:
    capture("last")
    print(adb("logcat", "-d", "-s", "CheemsInput:I"), flush=True)
    logs = adb("logcat", "-d", "-t", "2500")
    for line in logs.splitlines():
        if re.search(r"FATAL EXCEPTION|Fatal signal|Caused by:|E AndroidRuntime: .*Exception|E AndroidRuntime: .*com.tungsten|UnsatisfiedLinkError|GLFW error",line):
            print(line[:240])
    for line in adb("tail", "-100", log).splitlines():
        if re.search("Failed to load required|OpenGL|Renderer|LWJGL|OutOfMemoryError|Stopping!|UnsatisfiedLinkError",line):
            print(line[:160])
