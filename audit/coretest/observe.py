"""Drive only the isolated app's public UI and retain redacted diagnostics."""
import os, re, subprocess, time
from pathlib import Path
from demo_screen import welcome_visible
from markers import argument_counts
from xml.etree import ElementTree

evidence = Path("evidence")
root = "/data/user/0/win.cheems.launcher.coretest/files"
iris = os.environ["MODE"].startswith("iris")
pack = "miniature-shader-2.19-cheems.zip" if "-compat" in os.environ["MODE"] else "miniature-shader-2.19.zip"
def adb(*cmd):
    return subprocess.run(["adb",*cmd], timeout=30, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL).stdout.decode(errors="replace")

def screenshot(name):
    with (evidence/(name+".png")).open("wb") as image:
        subprocess.run(["adb","exec-out","screencap","-p"], check=True, stdout=image,timeout=20)

def acknowledge_page_warning(tree, name='page-compatibility-warning'):
    # Acknowledge once for this disposable emulator only. Keep the warning
    # as a failed native compatibility check even if Android can emulate 4K.
    labels = {n.get("text","") for n in tree.iter("node")}
    if "Android App Compatibility" not in labels:
        return False
    if (adb("shell","getprop","ro.kernel.qemu").strip()!="1" or
            adb("shell","getconf","PAGE_SIZE").strip()!="16384" or
            not any("win.cheems.launcher.coretest/" in line and "ResumedActivity" in line
                    for line in adb("shell","dumpsys","activity","activities").splitlines())):
        raise RuntimeError("Not the expected 16 KiB fixture")
    screenshot(name)
    print("16 KiB compatibility warning present. Not a native 16 KiB pass.",flush=True)
    for node in tree.iter("node"):
        if (node.get("text")=="OK" and node.get("enabled")=="true" and
                node.get("package") in ("android","com.android.systemui","win.cheems.launcher.coretest")):
            x,y,r,b=map(int,re.findall(r'\d+',node.get('bounds')))
            adb("shell","input","tap",str((x+r)//2),str((y+b)//2))
            time.sleep(2)
            return True
    raise RuntimeError("Unexpected 16 KiB compatibility dialog")

def tap(label):
    for i in range(22):
        adb("shell","uiautomator","dump","/sdcard/cheems.xml")
        try:
            tree=ElementTree.fromstring(adb("shell","cat","/sdcard/cheems.xml"))
        except ElementTree.ParseError:
            continue
        if (os.environ["MODE"]=="vanilla-16k" and label=="玩家账号"
                and not (evidence/"page-compatibility-warning.png").exists()
                and acknowledge_page_warning(tree)):
            continue
        for n in tree.iter("node"):
            if label not in (n.get("content-desc","")+n.get("text","")) or n.get("enabled")!="true":
                continue
            x,y,r,b=map(int,re.findall(r'\d+',n.get('bounds')))
            print("Tapping",label,flush=True)
            adb('shell','input','tap',str((x+r)//2),str((y+b)//2))
            if label=="启动游戏":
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
        if "adbd service requested" in line: continue
        if re.search(r"Cheems|com.tungsten|org.jackhuang|libpojav|JNI DETECTED|dlopen failed|System.err.*(Exception|Caused by|ERROR|Fatal|WARN|libjvm|JRE|renderer)",line,re.I):
            output.append(line)

    for file in adb("shell","find",root,"-name","latest.log","-o","-name","latest_game.log","-o","-name","fcl.log","-o","-name","launcher.log").splitlines():
        if not re.fullmatch(root+r"/[a-zA-Z0-9./_+-]+",file): continue
        output.append(file)
        output += adb("shell","tail","-n","650",file).splitlines()
    output += adb("logcat","-d","-s","AndroidRuntime:E","flutter:E","libc:F","FCL:E","PojavLauncher:E").splitlines()
    # Google Play Services can crash separately on the API 35 16K image.
    # Keep those diagnostics but exclude its own libc fatal line from the app result.
    lines=[line[:420] for line in output if not re.search(r"token|bearer|oauth|profileid|password|session|arguments|authorization|https?://|cookie",line,re.I)]
    # Keep only the numeric count. The general filter must discard complete
    # command lines and all other argument-related diagnostics.
    lines.extend(argument_counts(output))
    report='\n'.join(lines)
    (evidence/'diagnostics.txt').write_text(report)
    return "\n".join(line for line in lines if not ("Fatal signal" in line and ".gms.persistent)" in line))

def check_surface():
    # Coordinates measured in the 1920 x 1080 capture of the isolated lab.
    # Never tap an unrecognised surface or an arbitrary connected device.
    if adb("shell","getprop","ro.kernel.qemu").strip()!="1":
        raise RuntimeError("Emulator expected")
    focus=adb("shell","dumpsys","window","windows")
    if not any("mCurrentFocus" in l and "win.cheems.launcher.coretest/" in l for l in focus.splitlines()):
        focus=adb("shell","dumpsys","activity","activities")
        if not any("ResumedActivity" in l and "win.cheems.launcher.coretest/" in l for l in focus.splitlines()):
            raise RuntimeError("Test app no longer in foreground")
    import struct
    with (evidence/"menu.png").open("rb") as image:
        image.seek(16)
        w,h=struct.unpack(">II",image.read(8))
    if (w,h)!=(1920,1080):
        raise RuntimeError("Unexpected display size")
def game_tap(x, y):
    check_surface()
    adb("shell","input","tap",str(x),str(y))

def repeat_world(soft):
    # This is a second visit within the same demo process. Require new log
    # markers after the previous save, not duplicate copies from logcat.
    marker = re.compile(r"^\[\d\d:\d\d:\d\d\] \[Server thread/INFO\]: CoreLab joined the game$", re.M)
    before = set(marker.findall(traces()))
    if not before:
        raise RuntimeError("First world join timestamp absent")
    time.sleep(20 if soft else 8)
    screenshot("return-menu")
    game_tap(915,500)
    for i in range(40):
        time.sleep(6)
        report = traces()
        if re.search("shader program linking failed|failed to compile|failed to load shaderpack|FATAL EXCEPTION|Fatal signal|Crash report saved",report,re.I):
            raise RuntimeError("Second world visit failed")
        if set(marker.findall(report)) - before:
            break
    else:
        raise RuntimeError("No distinct second join timestamp")
    time.sleep(35 if soft else 18)
    screenshot("return-arrival")
    if welcome_visible(evidence/"return-arrival.png"):
        game_tap(1190,760)
    time.sleep(35 if soft else 18)
    screenshot("return-world")
    if welcome_visible(evidence/"return-world.png"):
        raise RuntimeError("Second world visit still at welcome screen")
    print("Distinct world re-entry observed. Inspect return-world.png.",flush=True)

def check_world():
    screenshot("menu")
    game_tap(915,500)
    for i in range(50):
        time.sleep(6)
        report=traces()
        if i in (1,5,11,20,35): screenshot(f"enter-{i:02d}")
        if re.search("shader program linking failed|failed to compile|failed to load shaderpack|FATAL EXCEPTION|Fatal signal|Crash report saved",report,re.I):
            raise RuntimeError("Shader or runtime error in world")
        if "CoreLab joined the game" in report: break
        if i==3 and not re.search("Starting integrated minecraft server|Preparing spawn area|Loaded [0-9]+ recipes",report):
            # Retry with a physical mouse event in case the touch mode is relative.
            game_tap(915,500)
            adb("shell","input","mouse","tap","915","500")
    else: raise RuntimeError("No world join evidence")
    # A server join can precede the first interactive frame by over a minute.
    # Only tap Continue on the recognized welcome modal of the demo fixture.
    for _ in range(36):
        time.sleep(4)
        screenshot("welcome")
        if welcome_visible(evidence/"welcome.png"):
            game_tap(1190,760)
            break
    else:
        raise RuntimeError("No confirmed demo welcome dialog")
    for _ in range(24):
        time.sleep(4)
        screenshot("after-welcome")
        if not welcome_visible(evidence/"after-welcome.png"):
            break
    else:
        raise RuntimeError("Welcome dialog did not close")
    for i in range(3):
        time.sleep(32 if os.environ["MODE"].endswith(("-softpipe","-zink","-16k")) else 19)
        screenshot(f"world-{i}")
        if welcome_visible(evidence/f"world-{i}.png"):
            raise RuntimeError("Expected a world frame, got the welcome dialog")
        if i==0 and os.environ["MODE"].endswith(("-softpipe","-zink","-16k")):
            check_surface()
            adb("shell","input","swipe","1050","585","705","720","720")
        report=traces()
        if re.search("shader program linking failed|failed to compile|failed to load shaderpack|FATAL EXCEPTION|Fatal signal|Crash report saved",report,re.I):
            raise RuntimeError("World rendering error")
    game_tap(100,90)
    # The compatibility scale changes the Minecraft GUI scale, not the
    # physical screenshot dimensions. Wait for the pause UI on CPU Mesa.
    soft = os.environ["MODE"].endswith(("-softpipe","-zink","-16k"))
    time.sleep(16 if soft else 4)
    screenshot("pause")
    game_tap(935,782 if soft else 736)
    for i in range(15):
        time.sleep(5)
        if "All dimensions are saved" in traces():
            print("World join and save markers observed. Manual screenshot review required.")
            if os.environ["MODE"] in ("vanilla","iris-compat-softpipe"):
                repeat_world(soft)
            return
    raise RuntimeError("World join observed but no complete save evidence")

try:
    # Only use Android UI actions. This fixture has one verified game, no real account.
    tap("切换版本")
    screenshot("console-games")
    tap("1.21.1")
    screenshot("console-home")
    tap("资源中心")
    screenshot("console-resources")
    tap("主页")
    tap("实例设置")
    screenshot("console-instance")
    tap("主页")
    tap("玩家账号")
    tap("官方试玩")
    tap("CoreLab")
    screenshot("selection")
    tap("启动游戏")
    for step in range(55):
        time.sleep(10)
        report=traces()
        if os.environ["MODE"].endswith("-zink") and "Cheems Zink preflight:" in report:
            screenshot("zink-incompatible")
            raise RuntimeError("Zink rejected by device probe. No GPU pass.")
        if "Invalid instance path" in report or "Cheems game install failed" in report:
            raise RuntimeError("Instance preparation failed. See diagnostics.")
        if re.search("Caused by: .*(NoClassDefFoundError|ClassNotFoundException|UnsupportedClassVersionError)|Exception in thread .main.",report) and 'Sound engine started' not in report:
            raise RuntimeError("JVM error during game bootstrap")
        if step in (1,5,12):
            # Only capture the UI state of the isolated test app.
            if "coretest/" in report:
                adb("shell","uiautomator","dump","/sdcard/state.xml")
                state=adb("shell","cat","/sdcard/state.xml")
                if (os.environ["MODE"] == "vanilla-16k" and "Android App Compatibility" in state
                        and not (evidence/"page-compatibility-warning-game.png").exists()
                        and acknowledge_page_warning(ElementTree.fromstring(state), "page-compatibility-warning-game")):
                    continue
                if "Cheems" in state:
                    safe=re.findall(r'(?:text|content-desc)="([^"]{2,100})"',state)
                    (evidence/f'ui-{step}.txt').write_text('\n'.join([x for x in safe if not re.search(r"token|bearer|https?|cookie|password",x,re.I)]))
        if step in (0,2,6,12,21,31): screenshot(f"launch-{step:02d}")
        if re.search("FATAL EXCEPTION|Fatal signal [0-9]+|Crash report saved",report):
            raise RuntimeError("Game or host crash. See diagnostics")
        if "Sound engine started" in report and "Created:" in report and (not iris or pack in report):
            time.sleep(15)
            report=traces()
            if iris and not ("Using shaderpack: "+pack in report and "Sodium" in report and "iris 1.8.8" in report.lower()):
                raise RuntimeError("Unconfirmed shader selection or mod loading")
            if re.search("shader program linking failed|failed to compile|failed to load shaderpack|FATAL EXCEPTION|Fatal signal",report,re.I):
                raise RuntimeError("Shader or runtime error")
            if os.environ["MODE"].endswith("-zink") and not re.search("OpenGL Renderer: .*zink",report,re.I):
                raise RuntimeError("Zink not active")
            if os.environ["MODE"].endswith(("-softpipe","-16k")) and not re.search("OpenGL Renderer: .*softpipe",report,re.I):
                raise RuntimeError("Softpipe not active")
            if "CheemsHMCL resolved upstream=62858009" not in report or "CheemsHMCL upstream game arguments=" not in report:
                raise RuntimeError("No upstream HMCLCore resolution marker")
            if os.environ["MODE"].startswith("sodium") and (
                "sodium 0.6.13" not in report.lower() or "iris 1.8.8" in report.lower() or "Using shaderpack:" in report):
                raise RuntimeError("Sodium control not isolated")
            if os.environ["MODE"]=="fabric" and ("with Fabric Loader 0.16.14" not in report or "iris 1.8.8" in report.lower()):
                raise RuntimeError("Missing or incorrect unloaded Fabric control")
            print("Game engine markers observed. Testing world.",flush=True)
            check_world()
            break
    else:
        raise RuntimeError("No confirmed engine startup within timeout")
finally:
    screenshot("last")
    traces()
