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
    for node in ET.fromstring(xml).iter("node"):
        if label not in node.get("content-desc", "") + node.get("text", "") or node.get("enabled") != "true":
            continue
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds")))
        capture("home" if label == "开始游戏" else "setup")
        adb("input", "tap", str((x1+x2)//2), str((y1+y2)//2))
        return True
    return False

pkg = "win.cheems.launcher.debug"
mode = os.environ["MODE"]
version = mode if mode[0].isdigit() else "1.21.1"
instance = "/sdcard/Cheems/.minecraft/versions/" + version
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
    wait_for(pid, "joined the game", 300)
    time.sleep(18)
    capture(f"joined-{number}")
    tap(797, 526)  # The demo instructions also appear on re-entry.
    time.sleep(5)
    capture(f"controls-{number}")
    adb("input", "swipe", "175", "566", "175", "452", "1400")  # left stick
    time.sleep(2)
    adb("input", "swipe", "515", "370", "754", "387", "550")
    time.sleep(3)
    capture(f"look-{number}")
    tap(72, 65)  # Cheems Esc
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
    tap(785, 534 if mode == "26.1" else 606)  # Quit Game
    for _ in range(30):
        time.sleep(2)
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
    for label in (["同意并继续"] if number == 1 else []) + ["开始游戏"]:
        for _ in range(15):
            if click(label):
                break
            time.sleep(1)
        else:
            raise RuntimeError("Unavailable control " + label)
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
        if step in (4, 12, 24, 45, 65, 90):
            capture("stage-" + str(step))
        if mode == "26.1":
            # Modern rendering no longer emits the older atlas marker.
            # Require the built-in MobileGlues driver and a clean Quit Game
            # button round-trip. Review the menu screenshot independently.
            if step == 35:
                assert pid and "[MobileGlues]" in adb("tail", "-500", "/sdcard/Cheems/log/latest_game.log")
                capture("rendered-1")
                quit_game(parent, number)
                return
            time.sleep(3)
            continue
        latest = adb("tail", "-120", log)
        if "Created:" in latest and ("atlas" in latest.lower() or "textures/" in latest.lower()):
            time.sleep(16)
            assert adb("pidof", pkg + ":game") == pid and pid
            capture(f"rendered-{number}")
            print("Client created textures and survived initial resource loading", flush=True)
            if mode == "fabric":
                assert "Fabric Loader 0.16.14" in adb("head", "-100", log)
                print("Verified Fabric Loader 0.16.14 startup", flush=True)
                return
            if mode[0].isdigit():
                return  # Validate menu on the screenshot before recording an outcome.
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
    logs = adb("logcat", "-d", "-t", "2500")
    for line in logs.splitlines():
        if re.search(r"FATAL EXCEPTION|Fatal signal|Caused by:|E AndroidRuntime: .*Exception|E AndroidRuntime: .*com.tungsten|UnsatisfiedLinkError|GLFW error",line):
            print(line[:240])
    game = adb("tail", "-300", "/sdcard/Cheems/log/latest_game.log")
    for line in game.splitlines():
        if re.search(r"Exception|[Ee]rror|Failed|OpenGL|LWJGL|[Ss]hader|MobileGlues|JRE version|Java version|Minecraft version|Renderer:|OpenJDK exited",line) and "argument:" not in line:
            print(line[:220])
