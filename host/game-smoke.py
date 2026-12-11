"""Start from the ordinary home screen and verify a rendered demo menu."""
import os
import re
import sys
import subprocess
import time
import xml.etree.ElementTree as ET

def adb(*args, check=True):
    return subprocess.run(["adb", *args], capture_output=True, text=True, check=check, timeout=30).stdout

def fail(message):
    print(f"::error title=Cheems game smoke::{message}", flush=True)
    sys.exit(1)

def screenshot(name):
    with open(name, "wb") as target:
        subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=target, check=True)

version = os.environ["CHEEMS_TEST_VERSION"]

# The default 1.21.1 card renders immediately, before the official catalog
# replaces its built-in metadata with the SHA used by this fixture.
for _ in range(40):
    adb("shell", "uiautomator", "dump", "/sdcard/home.xml", check=False)
    xml = adb("shell", "cat", "/sdcard/home.xml")
    if "开始游戏" in xml and f"{version} ·" in xml:
        nodes = list(ET.fromstring(xml).iter("node"))
        if not any("刷新版本" in node.get("content-desc", "") and node.get("enabled") == "true" for node in nodes):
            time.sleep(1)
            continue
        for node in nodes:
            if "开始游戏" in node.get("content-desc", ""):
                x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get("bounds")))
                adb("shell", "input", "tap", str((x1+x2)//2), str((y1+y2)//2))
                break
        break
    time.sleep(1)
else:
    fail("The Cheems home and refreshed catalog were not available")

# Verifying the crash report does not depend on navigating Minecraft's first-run menus.
log = f"/data/user/0/win.cheems.standalone.nativetrace/files/instances/{version}/logs/latest.log"
for _ in range(60):
    latest = adb("shell", "tail", "-120", log, check=False)
    if "Reloading ResourceManager" in latest:
        screenshot("game-test.png")
        break
    time.sleep(2)
else:
    fail("Minecraft did not reach resource loading before the termination test")

pid = adb("shell", "pidof", "win.cheems.standalone.nativetrace:game").strip()
# Simulate the game process being terminated while the launcher stays alive.
adb("shell", "kill", "-6", pid)
for _ in range(12):
    adb("shell", "uiautomator", "dump", "/sdcard/report.xml", check=False)
    report = adb("shell", "cat", "/sdcard/report.xml", check=False)
    if "Minecraft 启动中断" in report and "复制诊断" in report:
        screenshot("crash-report.png")
        if "运行 Minecraft 客户端（低分辨率）" not in report or "Java 堆上限" not in report:
            fail("The game crash dialog did not contain the low-resolution stage and Java heap limit")
        if not all(value in report for value in ("原生组件崩溃", "SIGABRT", "崩溃线程调用栈", ".so+0x")):
            fail("The native exit did not show a SIGABRT stack from Android")
        break
    time.sleep(2)
else:
    fail("The game menu rendered, but the launcher did not report the terminated game process")
