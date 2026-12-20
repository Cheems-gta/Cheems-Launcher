"""Smoke test on an empty emulator with the official trial profile."""
from pathlib import Path
import os
import re
import subprocess
import struct
import time
import xml.etree.ElementTree as ET

def adb(*args):
    return subprocess.run(["adb", "shell", *args], capture_output=True, timeout=90 if os.environ.get("MODE")=="arm" else 30, text=True).stdout.strip()

def capture(name):
    output = Path("evidence") / mode
    output.mkdir(exist_ok=True)
    with (output / (name+".png")).open("wb") as file:
        subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=file, check=True,timeout=20)

def click(label):
    adb("uiautomator", "dump", "/sdcard/screen.xml")
    xml = adb("cat", "/sdcard/screen.xml")
    if not xml.startswith("<?xml"):
        return False
    if label=="加载本地 Mod":
        switches=[n for n in ET.fromstring(xml).iter("node") if n.get("class")=="android.widget.Switch" or n.get("checkable")=="true" and n.get("clickable")=="true"]
        if len(switches)==1:
            x,y,r,b=map(int,re.findall(r"\d+",switches[0].get("bounds")))
            print("Switch",x,y,r,b,flush=True)
            if r-x<200:
                tap((x+r)//2,(y+b)//2)
                return True
        assert "开启你的世界" in xml
        if '1280x582' in adb("wm","size"): tap(392,380)
        else: tap(267,263)
        return True
    for node in sorted(ET.fromstring(xml).iter("node"),key=lambda n:n.get("clickable")!="true"):
        if node.get("class") == "android.widget.EditText": continue
        if label not in node.get("content-desc", "") + node.get("text", "") or node.get("enabled") != "true":
            continue
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds")))
        capture({"开始游戏":"home", "同意并继续":"setup", "官方试玩":"account", "创建并选择试玩档案":"picker"}.get(label, "screen"))
        print("Tap", label, node.get("bounds"), flush=True)
        tap((x1+x2)//2, (y1+y2)//2)
        return True
    return False

pkg = "win.cheems.launcher.autonomous.stable"
mode = os.environ["MODE"]
version = mode if (mode[0].isdigit() or mode.startswith(("b1.","a1."))) else "1.21.1"
if mode in ("forge","oculus","pickoculus"): version="1.20.1"
if mode in ("forge19","pickold"): version="1.19.2"
if mode in ("pickforge12","picklite12"): version="1.12.2"
if mode.startswith("picklite."): version=mode.removeprefix("picklite.")
if mode=="picklite8": version="1.8.9"
if mode=="picklite10": version="1.10.2"
if mode=="picklite11": version="1.11.2"
if mode=="picklegacy7": version="1.7.10"
if mode=="picklegacy8": version="1.8.9"
if mode=="picklegacy12": version="1.12.2"
if mode=="picklegacy13": version="1.13.2"
if mode=="pickoldiris": version="1.16.5"
if mode=="pickiris18": version="1.18.2"
if mode=="picknew": version="26.1.2"
if mode=="picknewiris": version="26.1.2"
if mode=="pickopti": version="1.21.1"
if mode=="pickiris170": version="1.17"
if mode=="pickiris171": version="1.17.1"
if mode=="pickiris180": version="1.18"
if mode=="pickiris181": version="1.18.1"
if mode=="pickiris260": version="26.1"
if mode=="pickiris261": version="26.1.1"
if mode=="pickrender": version="1.21.1"
if mode=="pickrenderforge": version="1.20.1"
instance = "/data/user/0/" + pkg + "/files/instances/" + version + ("-"+mode if mode in ("quilt","fabric") else "")
if mode in ("iris","clean"): instance+="-fabric"
if mode in ("neo","forge","forge19","forge21","oculus"): instance += "-neoforge" if mode=="neo" else "-forge"
selection = {
    "pickiris170":"Fabric 0.16.14",
    "pickiris171":"Fabric 0.16.14",
    "pickiris180":"Fabric 0.16.14",
    "pickiris181":"Fabric 0.16.14",
    "pickiris260":"Fabric 0.20.1",
    "pickiris261":"Fabric 0.20.1",
    "pickrender":"Fabric 0.16.14",
    "pickrenderforge":"Forge 47.4.0",

    "pickforge12":"Forge 14.23.5.2860",
    "picklite12":"LiteLoader 1.12.2-SNAPSHOT",
    "picklite8":"LiteLoader 1.8.9-SNAPSHOT",
    "picklite10":"LiteLoader 1.10.2",
    "picklite11":"LiteLoader 1.11.2-SNAPSHOT",
    "picklegacy7":"Legacy Fabric 0.16.14",
    "picklegacy8":"Legacy Fabric 0.16.14",
    "picklegacy12":"Legacy Fabric 0.16.14",
    "picklegacy13":"Legacy Fabric 0.16.14",
    "pickoldiris":"Fabric 0.16.14",
    "pickiris18":"Fabric 0.16.14",
    "picknew":"Fabric 0.20.1",
    "picknewiris":"Fabric 0.20.1",
    "pickopti":"Forge 52.1.20",

    "pickdefaultforge":"Forge 52.1.20",
    "pickdefaultneo":"NeoForge 21.1.172",
    "pickbarefabric":"Fabric 0.19.5", "pickbareforge":"Forge 52.1.19",
    "pickmodneo":"NeoForge 21.1.268", "pickremove":"NeoForge 21.1.268",
    "pickpause": "Fabric 0.19.5", "pickfabric": "Fabric 0.19.5", "pickquilt": "Quilt 0.29.2",
    "pickoculus": "Forge 47.4.0",
    "pickneoforge": "NeoForge 21.1.268", "pickforge": "Forge 52.1.19",
    "pickvanilla": "原版", "pickold": "Forge 43.5.2", "pickshader": "Fabric 0.18.6",
}.get(mode)
if mode.startswith("picklite."):
    import json
    with open("app/cheems_ui/assets/forge/legacy-launch.json") as profiles:
        selection="LiteLoader "+json.load(profiles)["lite"][version][0]
if selection and mode not in ("pickpause","pickvanilla"):
    instance += "-" + selection.rsplit(" ",1)[0].replace(" ", "").lower()
log = instance + "/logs/latest.log"

def tap(x, y):
    adb("input", "swipe", str(x), str(y), str(x), str(y), "125")

def game_pid():
    # pidof can return transient output while a process is starting. Never
    # accept an error string, a process list, or a second package as the ID.
    found = adb("pidof",pkg+":game")
    return found if re.fullmatch(r"[1-9][0-9]*",found) else ""

def same_process(pid):
    if not pid or not pid.isdecimal(): return False
    for i in range(5):
        current=game_pid()
        if current==pid: return True
        if not current and adb("cat","/proc/"+pid+"/stat").startswith(pid+" "):
            # A live original PID is sufficient during a temporary name change.
            return True
        time.sleep(1)
    print("Expected game PID",pid,"observed",current or "missing",flush=True)
    return False

def wait_for(pid, text, seconds=180):
    for _ in range(seconds // 3):
        assert same_process(pid), "Original game PID no longer active"
        if mode.startswith(("picklite","pickforge12")) and _ in (3,9,16,30,50):
            capture("legacy-"+str(_))
            adb("uiautomator","dump","/sdcard/legacy.xml")
            if "启动中断" in adb("cat","/sdcard/legacy.xml"):
                raise RuntimeError("Legacy game startup failed")
        if text in adb("tail", "-1500", log):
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
        if "Stopping server" in adb("tail", "-1500", log) or not paused():
            break
        print("Save button still visible after tap", attempt + 1, flush=True)
        capture(f"retry-{number}-{attempt}")
    wait_for(pid, "All dimensions are saved", 90)
    time.sleep(16)
    capture(f"saved-{number}")
    assert adb("ls", instance + "/saves/Demo_World/level.dat") == instance + "/saves/Demo_World/level.dat"

def menu_button_score(raw, y):
    # 1280x720 emulator, RGBA. The panorama can remain interactive even
    # when a solid black rectangle completely covers the menu buttons.
    offset = len(raw) - 1280*720*4
    assert 0 <= offset <= 64, "Unexpected screenshot format"
    total = 0
    for x in (358,377,395,411,555,600,665,682,698,876,905,920):
        for row in range(y-16, y+17, 4):
            i = offset + (row*1280+x)*4
            rgb = raw[i:i+3]
            if 70 < min(rgb) < 160 and max(rgb) - min(rgb) < 10:
                total += 1
    return total

def quit_game(parent, number):
    # Quit sits on different rows depending on the release. Sample the
    # grey button faces on both sides, away from text and controls.
    raw = subprocess.check_output(["adb","exec-out","screencap"],timeout=20)
    score = lambda y: menu_button_score(raw, y)
    quit_y = max([624] if mode in ("neo","pickdefaultneo","pickneoforge","pickmodneo","pickremove") else [606,534], key=score)
    print("Quit row", quit_y, score(quit_y), flush=True)
    if score(quit_y) < 15 and mode.startswith(('1.', '26.', 'pick')):
        time.sleep(12)
        capture("delayed-menu")
        raw = subprocess.check_output(["adb", "exec-out", "screencap"],timeout=20)
        quit_y = max([624] if mode in ("neo","pickdefaultneo","pickneoforge","pickmodneo","pickremove") else [606,534],key=score)
    if mode.startswith(('1.', '26.', 'pick')):
        assert score(quit_y) >= 15, "Menu buttons missing after waiting for rendering"
    tap(814, quit_y)  # 1.21.4 uses a higher Quit Game row.
    for _ in range(30):
        time.sleep(2)
        if _ == 6 and "Stopping!" not in adb("tail", "-80", log):
            capture("quit-retry")
            tap(859, quit_y)
        if _ == 10 and "Stopping!" not in adb("tail", "-80", log):
            adb("input", "swipe", "819", str(quit_y), "840", str(quit_y), "500")
            capture("hover")
        if not adb("pidof", pkg + ":game"):
            time.sleep(7)
            assert adb("pidof", pkg) == parent
            adb("uiautomator", "dump", "/sdcard/after.xml")
            xml = adb("cat", "/sdcard/after.xml")
            assert "开始游戏" in xml and "复制诊断" not in xml
            if not mode.startswith("26."):
                assert "Stopping!" in adb("tail", "-80", log)
            capture(f"quit-{number}")
            print(f"Clean return to Cheems {number}", flush=True)
            return
    raise RuntimeError("Did not return to Cheems after clicking Quit")

def wait_ui(label, seconds=45):
    if mode == "arm": seconds *= 4
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        adb("rm","-f","/sdcard/wait.xml")
        adb("uiautomator", "dump", "/sdcard/wait.xml")
        xml = adb("cat", "/sdcard/wait.xml")
        if label in xml: return xml
        time.sleep(1)
    raise RuntimeError("Missing UI: " + label)

def prepare_mod_loader(player="CheemsDemo"):
    wait_ui(player)
    assert click("本地 Mod")
    wait_ui("导入 JAR")
    if mode in ("neo","forge","forge19","forge21","oculus"):
        name={"forge21":"Forge 52","oculus":"Forge 47","neo":"NeoForge 21","forge":"Forge 47","forge19":"Forge 43"}[mode]
        assert click(name)
        label=name.split()[0]
        wait_ui("准备并启用 "+label)
        assert click("准备并启用 "+label)
        wait_ui("已启用 "+label,240)
    elif mode == "quilt":
        assert click("Quilt 0.28.1")
        wait_ui("准备并启用 Quilt")
        assert click("准备并启用 Quilt")
        wait_ui("已启用 Quilt",150)
    else:
        assert click("准备并启用 Fabric")
        wait_ui("已启用 Fabric",120)
    capture(mode+"-ready")
    if mode in ("iris","oculus","clean"):
        engine="Iris" if mode=="clean" else mode.title()
        assert click("管理光影")
        wait_ui(f"安装 {engine} 和依赖")
        assert click(f"安装 {engine} 和依赖")
        wait_ui("确认安装")
        assert click("确认安装")
        wait_ui(f"已检测到 {engine}",150)
        capture("shader-ready")
        assert click("启用")
        wait_ui("已选择 CheemsTest.zip")
        capture("shader-selected")
        assert "enableShaders=true" in adb("cat",instance+f"/config/{engine.lower()}.properties")
        assert click("关闭光影")
        wait_ui("光影已关闭")
        assert "enableShaders=false" in adb("cat",instance+f"/config/{engine.lower()}.properties")
        assert click("启用")
        wait_ui("已选择 CheemsTest.zip")
        print(f"Shader check {engine} installed, pack enabled, disabled and reselected",flush=True)
        adb("input","keyevent","BACK")
        wait_ui("导入 JAR")
    adb("cmd", "connectivity", "airplane-mode", "enable")
    adb("svc","wifi","disable")
    adb("svc","data","disable")
    assert adb("settings","get","global","airplane_mode_on") == "1"
    print(mode, "prepared, radios disabled",flush=True)
    if mode == "fabric":
        import_from_downloads(instance)
        assert click("关闭")
    time.sleep(1)
    if mode=="clean":
        assert click("原版 · 不加载 Mod 和光影")
        wait_ui("原版 · 切换加载器")
        capture("vanilla-selected")
    else:
        adb("input","keyevent","BACK")
    wait_ui("开始游戏")

def enter_text(value):
    adb("uiautomator","dump","/sdcard/entry.xml")
    xml = adb("cat","/sdcard/entry.xml")
    edit = next(n for n in ET.fromstring(xml).iter("node") if n.get("class") == "android.widget.EditText")
    left,top,right,bottom=map(int,re.findall(r"\d+",edit.get("bounds")))
    tap((left+right)//2,(top+bottom)//2)
    time.sleep(1)
    adb("input","text",value)
    time.sleep(1)
    if "mInputShown=true" in adb("dumpsys","input_method"):
        adb("input","keyevent","BACK")
    time.sleep(1)

def local_login():
    wait_ui("同意并继续")
    assert click("同意并继续")
    wait_ui("离线登录")
    assert click("离线登录")
    wait_ui("创建并离线登录")
    capture("local-entry")
    enter_text("Builder")
    assert click("创建并离线登录")
    wait_ui("Builder")
    capture("local-home")
    adb("am","force-stop",pkg)
    adb("am","start","-W","-n",pkg+"/win.cheems.independent.CheemsActivity")
    wait_ui("Builder")
    capture("restored")
    print("Local player restored without Microsoft", flush=True)

def shader_download():
    local_login()
    assert click("选择版本")
    wait_ui("已安装 (")
    assert click("1.21.1")
    wait_ui("本地 Mod")
    assert click("下载中心")
    xml = wait_ui("管理 Mod")
    assert "整合包" in xml and "世界" in xml and "游戏下载" not in xml
    wait_ui("钠",60)
    capture("catalog")
    assert click("光影")
    wait_ui("搜索光影")
    time.sleep(4)
    capture("shaders")
    tap(243,333)
    wait_ui("下载光影",60)
    capture("shader-detail")
    assert click("下载光影")
    wait_ui("选择 1.21.1 光影包目录")
    capture("shader-loader")
    assert click("Fabric 0.16.14")
    wait_ui("已保存到 1.21.1 / Fabric / shaderpacks",120)
    capture("shader-installed")
    packages = adb("ls", instance + "-fabric/shaderpacks")
    assert packages.lower().endswith(".zip") and not adb("ls", instance+"-quilt/shaderpacks")
    print("Verified shader ZIP in Fabric only",packages,flush=True)

def download_game(before_login=False):
    if before_login:
        wait_ui("同意并继续")
        assert click("同意并继续")
        xml=wait_ui("离线登录")
        assert "欢迎回来" in xml and "Builder" not in xml
        assert "选择版本" in xml and "本地 Mod" not in xml and "开启你的世界" not in xml
        assert "1.21.1" not in xml and "开始游戏" not in xml
        capture("before-login")
    else:
        local_login()
    tap(44,169)
    wait_ui("游戏下载 (933)")
    if selection:
        assert click("游戏下载 (933)")
    wait_ui("26.4")
    capture("downloads")
    enter_text(version)
    assert click(version)
    wait_ui("客户端",60)
    if selection:
        xml = wait_ui("Mod 加载器")
        assert "光影加载器" in xml and "BSL" not in xml
        capture("loaders")
        if mode=="pickopti":
            assert click("光影加载器")
            xml=wait_ui("OptiFine")
            capture("grouped")
            assert xml.count("Iris")==1
            assert click("Mod 加载器")
            wait_ui("NeoForge")
        if mode == "pickold": assert "NeoForge" not in xml
        assert click(selection.rsplit(" ",1)[0])
        if mode != "pickvanilla":
            wait_ui(selection.rsplit(" ",1)[0]+" 加载器版本")
            capture("revisions")
            if not click(selection.rsplit(" ",1)[1]):
                adb("input","swipe","615","538","615","228","380")
                time.sleep(1)
                assert click(selection.rsplit(" ",1)[1])
            wait_ui(selection)
        if mode in ("pickmodneo","pickremove"):
            assert click("Mod")
            wait_ui("前置 Mod")
            assert click("Cloth Config")
            wait_ui("15.0.166+neoforge")
            assert click("15.0.166+neoforge")
            wait_ui("安装清单 (")
        if mode in ("pickfabric","pickpause"):
            assert click("Mod")
            xml = wait_ui("前置 Mod")
            assert "BSL" not in xml
            capture("mods")
            assert click("Fabric API")
            wait_ui("0.116.5+1.21.1")
            capture("api-versions")
            assert click("0.116.5+1.21.1")
            wait_ui("安装清单 (")
        if mode.startswith("pickiris") or mode in ("pickoldiris","pickrender","picknewiris"):
            assert click("光影加载器")
            wait_ui("可单独安装光影加载器")
            assert click("Iris")
            wait_ui("安装清单 (")
            capture("iris-only")
            assert click("安装清单")
            wait_ui("iris-mc1.17-1.1.1.jar" if version == "1.17" else "sodium-")
            capture("files")
            adb("input","keyevent","BACK")
            wait_ui("安装所选组件")
        if mode=="pickopti":
            assert click("光影加载器")
            wait_ui("导入本地 JAR")
            assert click("OptiFine")
            wait_ui("Forge 52.0.16")
            capture("publisher")
            assert click("取消")
            wait_ui("导入本地 JAR")
        if mode in ("pickoculus","pickrenderforge"):
            assert click("光影加载器")
            xml=wait_ui("可单独安装光影加载器")
            assert "Oculus" in xml and "Iris" not in xml and "BSL" not in xml
            assert click("Oculus")
            wait_ui("安装清单 (")
            capture("oculus-only")
            assert click("安装清单")
            wait_ui("oculus-mc1.20.1")
            capture("oculus-summary")
            adb("input","keyevent","BACK")
            wait_ui("安装所选组件")
        if mode == "pickshader":
            assert click("光影加载器")
            xml=wait_ui("可单独安装光影加载器")
            assert "BSL" not in xml and "Cloth Config" not in xml
            capture("engines")
            assert click("Iris")
            wait_ui("安装清单 (")
            capture("engine-only")
            assert click("选择光影包")
            xml = wait_ui("BSL")
            assert "Fabric API" not in xml and "Cloth Config" not in xml
            assert click("BSL")
            wait_ui("安装清单 (")
            capture("shaders")
            assert click("安装清单")
            wait_ui("BSL_v")
            capture("file-summary")
            adb("input","keyevent","BACK")
            wait_ui("安装所选组件")
        if mode == "pickforge":
            assert click("Mod")
            wait_ui("前置 Mod")
            assert click("Cloth Config")
            wait_ui("15.0.166+forge")
            assert click("15.0.166+forge")
            wait_ui("安装清单 (")
    capture("before-download")
    buttons={"pickoldiris":"安装所选组件","pickiris18":"安装所选组件","picknewiris":"安装所选组件","pickoculus":"安装所选组件","pickdefaultneo":"下载游戏","pickdefaultforge":"下载游戏","pickmodneo":"安装所选组件","pickremove":"安装所选组件","pickpause":"安装所选组件","pickfabric":"下载游戏","pickvanilla":"重新校验","pickshader":"安装所选组件","pickforge":"安装所选组件"}
    if mode.startswith(("pickiris","pickrender")): buttons[mode]="安装所选组件"
    assert click(buttons.get(mode,"安装加载器" if selection else "下载游戏"))
    for i in range(240):
        time.sleep(3)
        adb("uiautomator","dump","/sdcard/check.xml")
        xml = adb("cat","/sdcard/check.xml")
        if i in (1,8,22,45,90): capture("progress-"+str(i))
        if "游戏文件已就绪" in xml:
            capture("downloaded")
            print("Verified in-app download without Microsoft", version, flush=True)
            break
        if "失败" in xml:
            raise RuntimeError("Download failed")
    else:
        raise RuntimeError("Download timeout")
    if selection:
        if mode.startswith("pickiris") or mode in ("pickoldiris","pickrender","picknewiris"):
            jars=adb("ls",instance+"/mods")
            assert "iris-" in jars
            if version == "1.17":
                assert "iris-mc1.17-1.1.1.jar" in jars and "sodium-" not in jars
            else:
                assert "sodium-" in jars
            print("Verified installed Iris files",jars,flush=True)
        if mode == "pickshader":
            assert "BSL_v" in adb("ls",instance+"/shaderpacks")
            assert "enableShaders=true" in adb("cat",instance+"/config/iris.properties")
            assert "iris-fabric" in adb("ls",instance+"/mods")
        if mode in ("pickoculus","pickrenderforge"):
            jars=adb("ls",instance+"/mods")
            assert "oculus-mc1.20.1" in jars and "embeddium" in jars
            if mode=="pickoculus":
                assert ".zip" not in adb("ls",instance+"/shaderpacks")
                print("Verified standalone Oculus and Embeddium without a shader pack",flush=True)
        if mode == "pickforge":
            assert "cloth-config-15.0.166-forge.jar" in adb("ls",instance+"/mods")
        adb("input","keyevent","BACK")
        wait_ui("游戏下载 (")
        if mode=="pickremove":
            assert click("设置")
            wait_ui("管理与卸载 Mod")
            assert click("管理与卸载 Mod")
            wait_ui("cloth-config")
            capture("last-mod")
            assert click("卸载")
            wait_ui("仅删除这个 Mod")
            assert click("卸载")
            wait_ui("这个实例还没有安装 Mod")
            capture("empty-list")
            assert click("关闭")
            wait_ui("管理与卸载 Mod")
            assert click("主页")
        else:
            tap(44,108)
        xml=wait_ui("选择版本")
        assert not any(s in xml for s in ("开启你的世界","本地 Mod","开始游戏",version))
        capture("downloaded-unselected")
        assert click("选择版本")
        wait_ui("已安装 (")
        time.sleep(1)
        assert click(version)
        wait_ui(selection if mode!="pickvanilla" else "切换加载器")
        capture("active-home")
        adb("am","force-stop",pkg)
        adb("am","start","-W","-n",pkg+"/win.cheems.independent.CheemsActivity")
        wait_ui(selection if mode!="pickvanilla" else "切换加载器")
        xml=wait_ui(version+" · 已安装")
        assert "开启你的世界" in xml and "本地 Mod" in xml
        capture("restored-home")
        if mode=="pickpause":
            adb("wm","size","1280x582")
            adb("wm","density","250")
            time.sleep(4)
            wait_ui(selection)
            capture("short-enabled")
            assert click("加载本地 Mod")
            wait_ui("原版 · 切换加载器")
            capture("short-disabled")
            adb("am","force-stop",pkg)
            adb("wm","size","1280x720")
            adb("wm","density","160")
            time.sleep(2)
            adb("am","start","-W","-n",pkg+"/win.cheems.independent.CheemsActivity")
            wait_ui("原版 · 切换加载器")
            assert "fabric-api-0.116.5" in adb("ls",instance+"-fabric/mods")
        if mode in ("pickforge","pickold"):
            assert click("加载本地 Mod")
            wait_ui("原版 · 切换加载器")
            capture("mods-off")
            adb("am","force-stop",pkg)
            adb("am","start","-W","-n",pkg+"/win.cheems.independent.CheemsActivity")
            wait_ui("原版 · 切换加载器")
            assert click("加载本地 Mod")
            wait_ui(selection)
            capture("mods-on")
            print("Restored exact revision after pause and restart",selection,flush=True)
        if mode=="pickold":
            for game,expected in [("1.21.1","原版 · 切换加载器"),("1.19.2",selection)]:
                tap(44,169)
                wait_ui("已安装 (2)")
                assert click(game)
                xml=wait_ui(game+" · 已安装")
                assert expected in xml
                capture("switch-"+game)
                print("Home switched",game,expected,flush=True)
        if mode in ("pickdefaultforge","pickdefaultneo","pickneoforge","pickquilt","pickbareforge","pickbarefabric","pickmodneo","pickremove"):
            files=adb("find",instance+"/mods","-name","*.jar")
            if mode=="pickmodneo":assert "cloth-config" in files
            else:assert not files
            print("Before launch", selection, "jars",len(files.splitlines()),flush=True)
        print("Restored loader",version,selection,flush=True)
    if before_login:
        return
    adb("input","keyevent","BACK")
    time.sleep(3)
    tap(44,108)
    wait_ui("Builder")
    adb("cmd","connectivity","airplane-mode","enable")
    adb("svc","wifi","disable")
    adb("svc","data","disable")

def offline_import():
    local_login()
    assert click("选择版本")
    wait_ui("已安装 (")
    assert click("1.21.1")
    wait_ui("本地 Mod")
    assert click("本地 Mod")
    wait_ui("导入 JAR")
    import_from_downloads(instance + "-fabric")

def import_from_downloads(directory):
    path = directory + "/mods/fabric-api.jar"
    assert not adb("ls",path)
    assert click("导入 JAR")
    time.sleep(4)
    adb("input","keyevent","BACK")
    wait_ui("导入 JAR")
    assert click("导入 JAR")
    time.sleep(4)
    capture("document-picker")
    if not click("fabric-api.jar"):
        if not click("Show roots"):
            tap(36,49)
        time.sleep(2)
        capture("picker-storage")
        assert click("Downloads")
        time.sleep(2)
        capture("downloads")
        assert click("fabric-api.jar")
    wait_ui("已安装到 1.21.1 Fabric")
    capture("import-success")
    if mode == "import":
        assert click("导入 JAR")
        time.sleep(4)
        if not click("copy.jar"):
            if not click("Show roots"):
                tap(36,49)
            time.sleep(2)
            assert click("Downloads")
            time.sleep(2)
            assert click("copy.jar")
        wait_ui("已跳过重复文件")
        assert adb("find",directory+"/mods","-name","*.jar").splitlines()==[path]
        print("Duplicate with a different name skipped, only the original remains",flush=True)
        capture("duplicate-skipped")
        if os.environ.get("COLLISION_TEST")=="true":
            assert click("导入 JAR")
            time.sleep(4)
            if not click("new.jar"):
                if not click("Show roots"):
                    tap(36,49)
                time.sleep(2)
                assert click("Downloads")
                time.sleep(2)
                assert click("new.jar")
            message=wait_ui("重复的 Mod ID")
            assert "fabric-api.jar" in message and "new.jar" in message
            assert adb("find",directory+"/mods","-name","*.jar").splitlines()==[path]
            print("Blocked conflicting versions through the Android picker, original unchanged",flush=True)
            capture("collision-blocked")
    assert click("管理 Mod")
    wait_ui("fabric-api.jar")
    capture("import-list")
    assert adb("sha256sum",path).startswith("0e66918a77abbfac7b564e7002e608fe7d3213c773f05844166032e7eae9569c")
    print("Offline Android picker imported the Fabric mod",flush=True)
    assert click("停用")
    wait_ui("已停用")
    assert adb("ls",path+".disabled") and not adb("ls",path)
    capture("disabled")
    assert click("启用")
    time.sleep(2)
    assert adb("ls",path) and not adb("ls",path+".disabled")
    print("Mod toggle restored original JAR",flush=True)

def run(number):
    if number > 1:
        # Archive fixture logs so a previous session cannot satisfy the texture check.
        adb("mv", log, log + f".{number-1}")
    if number == 1 and mode != "download":
        for _ in range(16):
            if click("同意并继续"):
                break
            if "官方试玩" in adb("cat","/sdcard/screen.xml"):
                break
            time.sleep(1)
    for label in (["官方试玩", "创建并选择试玩档案"] if number == 1 else []) + ["开始游戏"]:
        if label == "官方试玩" and mode == "world":
            wait_ui("离线登录")
            assert click("离线登录")
            xml = wait_ui("创建并离线登录")
            assert "创建并选择试玩档案" not in xml
            capture("owned-entry")
            assert click("取消")
            time.sleep(1)
        if label == "开始游戏" and mode in ("fabric","quilt"):
            prepare_mod_loader()
        if (mode[0].isdigit() or mode.startswith(("b1.","a1."))) and label == "开始游戏":
            time.sleep(2)
            tap(44,169)  # Versions tab
            wait_ui("已安装 (")
            capture("installed")
            time.sleep(1)
            assert click(version)
            wait_ui("开始游戏")
            capture("selected")
        if label == "创建并选择试玩档案":
            time.sleep(2)
            adb("uiautomator", "dump", "/sdcard/picker.xml")
            xml = adb("cat", "/sdcard/picker.xml")
            for attempt in range(4):
                node = next((n for n in ET.fromstring(xml).iter("node") if n.get("class") == "android.widget.EditText"),None)
                if node is not None:
                    break
                if "创建并选择试玩档案" not in xml:
                    click("官方试玩")
                time.sleep(2)
                adb("uiautomator", "dump", "/sdcard/picker.xml")
                xml = adb("cat", "/sdcard/picker.xml")
            if "CheemsDemo" in xml and click("CheemsDemo"):
                wait_ui("开始游戏")
                continue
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
            actual = adb("pidof",pkg+":game")
            if not actual:
                time.sleep(3)
                actual = adb("pidof",pkg+":game")
            assert actual == pid and pid, (pid,actual)
            capture(f"rendered-{number}")
            print("Client created textures and survived initial resource loading", flush=True)
            if mode == "fabric":
                current_log = adb("cat", log)
                assert "Fabric Loader 0.16.14" in current_log and "fabric-api 0.116.5+1.21.1" in current_log
                assert "[Indigo] Registering Indigo renderer!" in current_log
                print("1.21.1 Fabric 0.16.14 loaded Fabric API 0.116.5+1.21.1 and registered Indigo offline", flush=True)
            if mode == "quilt":
                head = adb("head","-100", log)
                assert "0.28.1" in head and "quilt" in head.lower(), head[:240]
                print("Quilt 0.28.1 confirmed in game log",flush=True)
            if mode != "crash":
                if mode in ("world","fabric","quilt"):
                    play(pid, number)
                quit_game(parent, number)
                if mode == "fabric":
                    assert click("本地 Mod")
                    wait_ui("管理 Mod")
                    assert click("管理 Mod")
                    wait_ui("fabric-api.jar")
                    assert click("卸载")
                    wait_ui("卸载 Mod")
                    time.sleep(1)
                    assert click("卸载")
                    wait_ui("没有安装 Mod")
                    assert not adb("ls",instance+"/mods/fabric-api.jar")
                    capture("offline-removed")
                    print("Removed disposable test mod offline", flush=True)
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

if __name__ == "__main__":
    try:
        if mode == "shader":
            shader_download()
        elif mode == "import":
            offline_import()
        else:
            if mode == "download": download_game()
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
            if re.search("ERROR|Exception|Quilt Loader|Failed to load required|OpenGL|Renderer|LWJGL|OutOfMemoryError|Stopping!|UnsatisfiedLinkError",line):
                print(line[:160])
