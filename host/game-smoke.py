"""Start from the ordinary home screen and verify a rendered demo menu."""
import csv
import io
import os
import struct
import re
import sys
import subprocess
import time
import xml.etree.ElementTree as ET

def adb(*args, check=True):
    return subprocess.run(["adb", *args], capture_output=True, text=True, check=check).stdout

def fail(message):
    print(f"::error title=Cheems game smoke::{message}", flush=True)
    sys.exit(1)

def screenshot(name):
    with open(name, "wb") as target:
        subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=target, check=True)

def image_size():
    with open("game-test.png", "rb") as image:
        return struct.unpack(">II", image.read(24)[16:24])

def find_label(label):
    tsv = subprocess.run(
        ["tesseract", "game-test.png", "stdout", "--psm", "11", "tsv"],
        capture_output=True, text=True, check=True).stdout
    for word in csv.DictReader(io.StringIO(tsv), delimiter="\t"):
        if word["text"].strip(".:").casefold() == label:
            return int(word["top"]) + int(word["height"]) // 2
    return None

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

for _ in range(70):
    screenshot("game-test.png")
    words = subprocess.run(["tesseract","game-test.png","stdout","--psm","11"],capture_output=True,text=True).stdout
    if re.search(r'play\s+demo|reset\s+demo', words, re.I):
        print(f"Official Minecraft {version} demo menu rendered from Cheems home")
        break
    # Advance Minecraft's first-run screen without issuing Android Back.
    if "accessibility" in words.lower() or "narrator" in words.lower():
        width, height = image_size()
        position = find_label("continue")
        if position is None and (width, height) == (640, 320):
            # The Continue button is centered at y=296 in the fixed emulator
            # viewport. The pixelated label frequently disappears from OCR.
            position = 296
        if position is not None:
            adb("shell", "input", "tap", str(width // 2), str(position))
    time.sleep(3)
else:
    print(words[-800:])
    log = f"/data/user/0/win.cheems.standalone.diagnostics/files/instances/{version}/logs/latest.log"
    print(adb("shell", "tail", "-80", log, check=False)[-4000:])
    print(adb("shell","dumpsys","activity","activities",check=False).split("mResumedActivity")[-1][:220])
    adb("shell", "uiautomator", "dump", "/sdcard/launch-result.xml", check=False)
    outcome = adb("shell", "cat", "/sdcard/launch-result.xml", check=False)
    labels = []
    if outcome.startswith("<?xml"):
        labels = [node.get("text", "") for node in ET.fromstring(outcome).iter("node")
                  if node.get("text", "").strip()]
    anr = adb("shell", "dumpsys", "activity", "lastanr", check=False)
    print(anr[:4500])
    dump = adb("shell", "logcat", "-d", "-b", "events", "-t", "1500", check=False)
    for row in dump.splitlines():
        if "win.cheems.standalone.diagnostics" in row and re.search(r'am_(?:anr|crash|kill|proc_died|low_memory)', row):
            print(row)
    fail(f"{version} demo menu unavailable. Screen text: {' | '.join(labels)[:400]}")

if version == "1.21.1":
    if os.environ["CHEEMS_TEST_PAGES"] == "4096":
        width, height = image_size()
        position = find_label("play")
        if position is None and (width, height) == (640, 320):
            # In this fixed emulator viewport the disabled Reset Demo World
            # label is one button below Play Demo World.
            reset = find_label("reset")
            if reset is not None:
                position = reset - 36
        if position is None:
            fail("Unable to locate the Play Demo World button")
        adb("shell", "input", "tap", str(width // 2), str(position))
        log = f"/data/user/0/win.cheems.standalone.diagnostics/files/instances/{version}/logs/latest.log"
        for _ in range(45):
            latest = adb("shell", "tail", "-100", log, check=False)
            if "joined the game" in latest:
                screenshot("demo-world.png")
                print("Low-resolution touch input opened the official demo world", flush=True)
                break
            time.sleep(2)
        else:
            fail("The low-resolution touch test did not enter the official demo world")
    pid = adb("shell", "pidof", "win.cheems.standalone.diagnostics:game").strip()
    # Simulate the game process being terminated while the launcher stays alive.
    adb("shell", "kill", "-KILL", pid)
    for _ in range(12):
        adb("shell", "uiautomator", "dump", "/sdcard/report.xml", check=False)
        report = adb("shell", "cat", "/sdcard/report.xml", check=False)
        if "Minecraft 启动中断" in report and "复制诊断" in report:
            screenshot("crash-report.png")
            if "运行 Minecraft 客户端（低分辨率）" not in report or "Java 堆上限" not in report:
                fail("The game crash dialog did not contain the low-resolution stage and Java heap limit")
            break
        time.sleep(2)
    else:
        fail("The game menu rendered, but the launcher did not report the terminated game process")
