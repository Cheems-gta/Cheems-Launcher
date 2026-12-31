"""Drive only the isolated app's public UI and retain redacted diagnostics."""
import os, re, subprocess, time
from pathlib import Path
from xml.etree import ElementTree

evidence = Path("evidence")
root = "/data/user/0/win.cheems.launcher.coretest/files"
iris = os.environ["MODE"] == "iris"
def adb(*cmd):
    return subprocess.run(["adb",*cmd], timeout=30, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL).stdout.decode(errors="replace")

def screenshot(name):
    with (evidence/(name+".png")).open("wb") as image:
        subprocess.run(["adb","exec-out","screencap","-p"], check=True, stdout=image,timeout=20)

def tap(label):
    for i in range(22):
        adb("shell","uiautomator","dump","/sdcard/cheems.xml")
        try:
            tree=ElementTree.fromstring(adb("shell","cat","/sdcard/cheems.xml"))
        except ElementTree.ParseError:
            continue
        for n in tree.iter("node"):
            if label not in (n.get("content-desc","")+n.get("text","")) or n.get("enabled")!="true":
                continue
            x,y,r,b=map(int,re.findall(r'\d+',n.get('bounds')))
            print("Tapping",label,flush=True)
            adb('shell','input','tap',str((x+r)//2),str((y+b)//2))
            if label=="开始游戏":
                time.sleep(0.55)
                screenshot("start")
                time.sleep(1.4)
                screenshot("feedback")
            else:
                time.sleep(1)
            return
        if i in (4,10,16):
            adb("shell","input","swipe","1080","739","1080","407","400")
        time.sleep(1)
    raise RuntimeError("Cannot find "+label)

def traces():
    output=adb("shell","dumpsys","activity","activities").splitlines()
    output=[line for line in output if "mResumedActivity" in line or "topResumedActivity" in line]
    output+=adb("shell","find",root+"/core-runtime/log","-type","f").splitlines()
    for line in adb("logcat","-d","-v","brief").splitlines():
        if re.search(r"Cheems|com.tungsten|org.jackhuang|Caused by|Exception|libpojav|JNI DETECTED|failed to|Unable to|dlopen",line,re.I):
            output.append(line)

    for file in adb("shell","find",root,"-name","latest.log","-o","-name","latest_game.log","-o","-name","launcher.log").splitlines():
        if not re.fullmatch(root+r"/[a-zA-Z0-9./_+-]+",file): continue
        output.append(file)
        output += adb("shell","tail","-n","650",file).splitlines()
    output += adb("logcat","-d","-s","AndroidRuntime:E","flutter:E","libc:F","FCL:E","PojavLauncher:E").splitlines()
    lines=[line[:420] for line in output if not re.search(r"token|bearer|oauth|profileid|password|session|arguments|authorization|https?://|cookie",line,re.I)]
    report='\n'.join(lines)
    (evidence/'diagnostics.txt').write_text(report)
    return report

try:
    tap("官方试玩")
    tap("CoreLab")
    screenshot("selection")
    tap("开始游戏")
    for step in range(32):
        time.sleep(10)
        report=traces()
        if step==2 and "CheemsActivity" in report and not ("GameBootstrap" in report or "latest.log" in report):
            raise RuntimeError("Launcher remained in foreground, check feedback.png and diagnostics")
        if step in (0,2,6,12,21,31): screenshot(f"launch-{step:02d}")
        if re.search("FATAL EXCEPTION|Fatal signal [0-9]+|Crash report saved",report):
            raise RuntimeError("Game or host crash. See diagnostics")
        if "Sound engine started" in report and "Created:" in report:
            time.sleep(15)
            report=traces()
            if iris and not ("miniature-shader-2.19.zip" in report and "Sodium" in report and "Iris" in report):
                continue
            if re.search("shader program linking failed|failed to compile|failed to load shaderpack|FATAL EXCEPTION|Fatal signal",report,re.I):
                raise RuntimeError("Shader or runtime error")
            print("Game engine markers observed. Screenshot review required. No world acceptance.")
            break
    else:
        raise RuntimeError("No confirmed engine startup within timeout")
finally:
    screenshot("last")
    traces()
