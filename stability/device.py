"""Smoke test on an empty emulator with the official trial profile."""
from pathlib import Path
import re
import subprocess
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

def run():
    for label in ["同意并继续", "开始游戏"]:
        for _ in range(15):
            if click(label):
                break
            time.sleep(1)
        else:
            raise RuntimeError("Unavailable control " + label)
    pkg = "win.cheems.launcher.debug"
    parent = adb("pidof", pkg)
    log = "/sdcard/Cheems/.minecraft/versions/1.21.1/logs/latest.log"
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
        latest = adb("tail", "-120", log)
        if "Created:" in latest and "atlas" in latest.lower():
            time.sleep(16)
            assert adb("pidof", pkg + ":game") == pid and pid
            capture("rendered")
            print("Client created textures and survived initial resource loading", flush=True)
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
    run()
finally:
    capture("last")
    logs = adb("logcat", "-d", "-t", "2500")
    for line in logs.splitlines():
        if re.search(r"FATAL EXCEPTION|Fatal signal|Caused by:|E AndroidRuntime: .*Exception|E AndroidRuntime: .*com.tungsten|UnsatisfiedLinkError|GLFW error",line):
            print(line[:240])
    game = adb("tail", "-90", "/sdcard/Cheems/log/latest_game.log")
    for line in game.splitlines():
        if re.search(r"Exception|[Ee]rror|Failed|OpenGL|LWJGL|JRE version|Java version|Minecraft version|Renderer:|OpenJDK exited",line) and "argument:" not in line:
            print(line[:220])
