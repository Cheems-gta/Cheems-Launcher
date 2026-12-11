"""Start from the ordinary home screen and verify a rendered demo menu."""
import os
import re
import subprocess
import time
import xml.etree.ElementTree as ET

def adb(*args, check=True):
    return subprocess.run(["adb", *args], capture_output=True, text=True, check=check).stdout

def screenshot(name):
    with open(name, "wb") as target:
        subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=target, check=True)

version = os.environ["CHEEMS_TEST_VERSION"]

for _ in range(40):
    adb("shell", "uiautomator", "dump", "/sdcard/home.xml", check=False)
    xml = adb("shell", "cat", "/sdcard/home.xml")
    if "开始游戏" in xml and f"{version} ·" in xml:
        for node in ET.fromstring(xml).iter("node"):
            if "开始游戏" in node.get("content-desc", ""):
                x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get("bounds")))
                adb("shell", "input", "tap", str((x1+x2)//2), str((y1+y2)//2))
                break
        break
    time.sleep(1)
else:
    raise RuntimeError("Cheems home unavailable")

for _ in range(110):
    screenshot("game-test.png")
    words = subprocess.run(["tesseract","game-test.png","stdout","--psm","11"],capture_output=True,text=True).stdout
    if re.search(r'play\s+demo|reset\s+demo', words, re.I):
        print(f"Official Minecraft {version} demo menu rendered from Cheems home")
        break
    # Accessibility onboarding on first start. Use the native Android back key mapped to Escape.
    if "accessibility" in words.lower() or "narrator" in words.lower():
        adb("shell","input","keyevent","KEYCODE_BACK")
    time.sleep(3)
else:
    print(words[-800:])
    log = f"/data/user/0/win.cheems.standalone.preview/files/instances/{version}/logs/latest.log"
    print(adb("shell", "tail", "-80", log, check=False)[-4000:])
    print(adb("shell","dumpsys","activity","activities",check=False).split("mResumedActivity")[-1][:220])
    raise RuntimeError("Minecraft demo menu not verified")

if version == "1.21.1":
    pid = adb("shell", "pidof", "win.cheems.standalone.preview:game").strip()
    # Simulate a native crash in the dedicated game process on this disposable emulator.
    adb("shell", "kill", "-SEGV", pid)
    for _ in range(12):
        adb("shell", "uiautomator", "dump", "/sdcard/report.xml", check=False)
        report = adb("shell", "cat", "/sdcard/report.xml", check=False)
        if "Minecraft 启动中断" in report and "复制诊断" in report:
            screenshot("crash-report.png")
            break
        time.sleep(2)
    else:
        raise RuntimeError("Cheems did not report the terminated game process")
