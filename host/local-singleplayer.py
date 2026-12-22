"""End-to-end local account tests on disposable emulators. No account fixtures."""
from pathlib import Path
import os
import runpy
import shlex
import subprocess
import time

ui = runpy.run_path(str(Path(__file__).with_name('independent-test.py')))
adb, capture, click, wait_ui, tap, wait_for, enter_text = [
    ui[name] for name in ('adb','capture','click','wait_ui','tap','wait_for','enter_text')]
pkg, instance, mode, log = [ui[name] for name in ('pkg','instance','mode','log')]
parent = None

def offline():
    adb("cmd","connectivity","airplane-mode","enable")
    adb("svc","wifi","disable")
    adb("svc","data","disable")
    assert adb("settings","get","global","airplane_mode_on") == "1"
    print("Airplane mode enabled before launch", flush=True)

def start_local(first):
    global parent
    if not first:
        adb("mv", log, log + ".previous")
        adb("am","force-stop",pkg)
        adb("am","start","-W","-n",pkg+"/win.cheems.independent.CheemsActivity")
        xml=wait_ui("Builder")
        assert "离线单人" in xml
        capture("restored-after-save")
    parent = adb("pidof",pkg)
    assert parent and click("开始游戏")
    if first and (mode in ("fresh","download") or mode.startswith("pick")):
        xml=wait_ui("创建并离线登录")
        assert "验证并继续" not in xml and "创建并选择试玩档案" not in xml
        capture("first-local-picker")
        enter_text("Builder")
        assert click("创建并离线登录")
        print("Selected first local player after download offline",flush=True)
    for step in range(220 if mode=="arm" else 65):
        pid=ui["game_pid"]()
        if pid: break
        if step in (2,6,14): capture("preflight-"+str(step))
        time.sleep(2)
    print("Original game PID",pid,flush=True)
    assert pid and pid != parent
    if mode in ("pickdefaultforge","pickdefaultneo","pickneoforge","pickquilt","pickbareforge","pickbarefabric","pickmodneo","pickremove"):
        for n in range(12):
            time.sleep(5)
            capture("warmup-"+str(n))
            assert ui["same_process"](pid)
            if "Created:" in adb("tail","-120",log):break
    if mode.startswith(("b1.","a1.","1.0","1.8.","1.12.","15w")):
        for i in range(12):
            time.sleep(5)
            assert ui["same_process"](pid), "historical client terminated"
            if i in (3,7,11): capture("display-"+str(i))
        return pid
    if os.environ["PROFILE"] in ("ornithe","legacyfabric","fabric") and not mode.startswith('26.'):
        for i in range(30):
            time.sleep(4)
            assert ui["same_process"](pid)
            if i in (4,10,18): capture("legacy-"+str(i))
            if i>7 and len(buttons([365,380,390,412,470,538,726,820,860,900]))>=3:break
        return pid
    wait_for(pid,"Setting user: Builder",540 if mode.startswith("pick") or mode in ("arm","forge","forge19","neo") else 150)
    if mode.startswith(("picklegacy","picklite","pickforge12")):
        time.sleep(32)
        assert ui["same_process"](pid)
        return pid
    if mode.startswith("26."):
        # New clients can omit the old atlas log marker. Always check actual pixels.
        for n in range(42):
            time.sleep(3)
            assert ui["same_process"](pid), "Lost game process before menu"
            if n in (5, 16, 32): capture("render-"+str(n))
            if n>=5 and len(buttons([374,390,431,480,507,602,678,791,829,876,898]))>=3:
                break
    else:
        wait_for(pid,"Created:",600 if mode=="arm" else 180)
    time.sleep(19)
    assert ui["same_process"](pid)
    if mode=="fabric":
        current_log=adb("cat",log)
        assert "Fabric Loader 0.16.14" in current_log and "fabric-api 0.116.5+1.21.1" in current_log
        assert "[Indigo] Registering Indigo renderer!" in current_log
        print("Loaded Fabric 0.16.14 and Fabric API 0.116.5+1.21.1 on local account",flush=True)
    if mode in ("neo","forge","forge19"):
        proof=adb("cat",log)+"\n"+adb("cat",instance+"/logs/debug.log")
        capture("loader-title")
        print("ProjectE detection", "projecte" in proof.lower(),flush=True)
        assert "projecte" in proof.lower()
        for line in proof.splitlines():
            if "projecte" in line.lower(): print(line[:160],flush=True)
    if mode=="quilt": assert "quilt" in adb("cat",log).lower()
    if mode=="forge21":
        assert "forge" in adb("cat",log).lower()
        capture("loader-title")
    if mode in ("iris","oculus","pickrender","pickrenderforge"):
        for line in adb("cat",log).splitlines():
            if any(t in line.lower() for t in ["iris","shaderpack","cheemstest","sodium"]):print(line[:155],flush=True)
        assert "CheemsTest.zip" in adb("cat",log)
    return pid

def buttons(xs):
    raw=subprocess.check_output(["adb","exec-out","screencap"],timeout=20)
    offset=len(raw)-1280*720*4
    assert offset in (12,16)
    def grey(x,y):
        i=offset+4*(1280*y+x)
        rgb=raw[i:i+3]
        return max(rgb)-min(rgb)<8 and 65<min(rgb)<161
    rows=[]
    for y in range(720):
        if sum(grey(x,y) for x in xs) >= len(xs)*.67:
            if not rows or y>rows[-1][-1]+4: rows.append([])
            rows[-1].append(y)
    return [(row[0]+row[-1])//2 for row in rows if 36<len(row)<66]

def controls_visible(expanded,playing=False):
    xml = wait_ui("疾跑" if expanded else "按键",15)
    assert all(label in xml for label in ("Esc","键盘"))
    for label in ("攻击","交互","疾跑","跳跃","潜行","背包","移动摇杆"):
        assert (label in xml) == expanded, label
    if playing:
        assert "按键" not in xml and "收起" not in xml
    else:
        assert ("收起" if expanded else "按键") in xml
    print("Controls visible",expanded,"in gameplay" if playing else "in menu",flush=True)

def verify_slot(expected):
    raw=subprocess.check_output(["adb","exec-out","screencap"],timeout=20)
    offset=len(raw)-1280*720*4
    assert offset in (12,16)
    def lit(x):
        start=offset+4*(1280*655+x)
        return min(raw[start:start+3])>175
    selected=[index for index in range(1,10)
              if sum(lit(x) for x in range(320+60*index,360+60*index))>28]
    print("Hotbar selection",expected,selected,flush=True)
    assert selected==[expected]

def join(pid,n):
    if mode=="fresh" and n==1:
        capture("initial-game")
        rows=buttons([359,379,410,531,570,710,780,844,905,916])
        print("First-run buttons",rows,flush=True)
        if not any(abs(r-354)<9 for r in rows):
            if rows: tap(812,rows[-1])
            else: tap(102,72)
            time.sleep(8)
    capture(f"menu-{n}")
    if mode=="keyboard":
        controls_visible(False)
        tap(1190,65)
        controls_visible(True)
        capture("menu-expanded")
        tap(1190,65)
        controls_visible(False)
    # NeoForge adds a Mods row, moving Singleplayer up by 45 pixels at scale 3.
    tap(633,309 if mode=="neo" or (ui["selection"] or "").startswith("NeoForge ") else 354)
    time.sleep(8)
    if n==1:
        for i in range(28):
            rows=buttons([258,309,349,464,536,570,692,735,820,906,974,1011])
            if any(y>620 for y in rows): break
            if i in (1,4,12): capture(f"creating-{i}")
            time.sleep(2)
        capture("create-world")
        print("World creation buttons",rows,flush=True)
        if mode=="keyboard":
            tap(384,65)
            wait_ui("键盘输入")
            capture("ime-open")
            enter_text("Cheems")
            assert click("写入")
            time.sleep(3)
            capture("ime-confirmed")
        tap(446,rows[-1] if rows and rows[-1]>620 else 666)
    else:
        capture("world-list")
        tap(532,205)  # Center of the first existing world row below the search bar.
        time.sleep(1)
        capture("selected-world")
        # This part of Play Selected World was previously intercepted by the stick.
        controls_visible(False)
        tap(238,592)
    time.sleep(6)
    capture(f"loading-{n}")
    wait_for(pid,"Builder joined the game",240)
    time.sleep(16)
    capture(f"joined-{n}")
    if mode in ("iris","oculus","pickrender","pickrenderforge"):
        proof=adb("cat",log)
        assert "CheemsTest.zip" in proof and "shader compilation failed" not in proof.lower()
        raw=subprocess.check_output(["adb","exec-out","screencap"],timeout=20)
        offset=len(raw)-1280*720*4
        assert offset in (12,16)
        def rgb(x):
            i=offset+4*(1280*360+x)
            return tuple(raw[i:i+3])
        left,right=rgb(304),rgb(336)
        print("Shader check final pass pixels",left,right,flush=True)
        assert min(left[0],left[2],right[1],right[2])>220 and max(left[1],right[0])<40
        print("Shader check world entered, shader final pass confirmed",flush=True)
    if mode=="keyboard":
        controls_visible(True,playing=True)
        assert "上一格" not in wait_ui("键盘") and "下一格" not in wait_ui("键盘")
        tap(642,687)
        time.sleep(2)
        capture("slot-5")
        verify_slot(5)
        adb("input","swipe","642","687","880","687","750")
        time.sleep(2)
        capture("slot-9")
        verify_slot(9)
        tap(400,687)
        time.sleep(2)
        capture("slot-1")
        verify_slot(1)
        sprint=subprocess.Popen(["adb","shell","input","swipe","998","346","998","346","2200"])
        time.sleep(.6)
        capture("sprint-held")
        assert sprint.wait(timeout=10)==0
        time.sleep(.6)
        capture("sprint-released")
        tap(998,634)
        time.sleep(3)
        capture("inventory")
        controls_visible(True)
        tap(1171,59)
        controls_visible(False)
        tap(102,65)
        time.sleep(2)
        controls_visible(True,playing=True)
        capture("resumed")
    # Random spawn points may be at a cliff. Inspect the camera without walking off.
    if mode=="sprint" and n==2:
        track["exercise"](pid,ui)
    elif mode!="sprint" and not mode.startswith("pick"):
        adb("input","swipe","205","525","205","444","1400")
    time.sleep(2)
    adb("input","swipe","515","370","754","387","550")
    time.sleep(3)
    capture(f"look-{n}")
    tap(102,72)
    time.sleep(4)
    capture(f"pause-{n}")
    assert ui["paused"](), "Missing pause menu"
    # Probe the faces on each side of Save and Quit, avoiding text.
    # Forge inserts an extra Mods row at the old Save location.
    rows=buttons([361,378,396,413,430,850,870,890,903,925])
    print("Pause rows",rows,flush=True)
    save=str(max((row for row in rows if 510<=row<=610), default=595 if mode.startswith("forge") or mode in ("pickbareforge","oculus","pickrenderforge") else 523))
    for attempt in range(3):
        adb("input","swipe","629",save,"629",save,"380")
        time.sleep(4)
        if "Stopping server" in adb("tail","-160",log) or not ui["paused"](): break
    wait_for(pid,"All dimensions are saved",120)
    time.sleep(15)
    levels=adb("find",instance+"/saves","-name","level.dat").splitlines()
    assert len(levels)==1 and levels[0].endswith('/level.dat') and "Demo_World" not in levels[0]
    print("Saved ordinary world",levels[0],flush=True)
    if mode=="keyboard": assert "Cheems" in levels[0], "World name did not receive keyboard input"
    capture(f"saved-{n}")
    ui["quit_game"](parent,n)
    return levels[0]

def menu_check(pid):
    # Both probes are offline. Never join a server, dismiss a warning or supply credentials.
    title_x=[355,385,408,440,516,810,835,896,922]
    def title():
        rows=buttons(title_x)
        return all(any(abs(y-r)<10 for r in rows) for y in (354,426,498))
    capture("title")
    initially_active = title()
    tap(604,426 if mode=="multiplayer" else 498)
    time.sleep(6)
    capture(mode+"-opened")
    assert ui["same_process"](pid)
    assert initially_active, "Missing active menu rows"
    assert not title(), "Still on title screen"
    print("Opened menu",mode,"offline",flush=True)

try:
    if mode in ("download","fresh") or mode.startswith("pick"):
        ui["download_game"](before_login=True)
    else:
        if os.environ.get("RESUME_CHEEMS")=="1":
            wait_ui("Builder")
        else:
            ui["local_login"]()
        if (mode[0].isdigit() or mode.startswith(("b1.","a1."))) or mode.startswith("forge") or mode=="oculus":
            tap(44,169)
            wait_ui("已安装 (")
            capture("versions")
            if " " not in mode: enter_text(ui["version"])
            assert click(ui["version"])
            xml=wait_ui(ui["version"]+" · 已安装")
            assert "开始游戏" in xml
            capture("selected")
            profile=os.environ['PROFILE']
            if profile in ('fabric','ornithe','legacyfabric'):
                choice={"ornithe":"Ornithe 0.","legacyfabric":"Legacy Fabric 0.","fabric":"Fabric 0."}[profile]
                assert click("加载本地 Mod")
                wait_ui(mode+" 启动实例")
                assert click(choice)
                wait_ui(choice)
                capture("selected-fabric")
                instance += "-"+profile
                log=instance+"/logs/latest.log"
                for func in ("wait_for","quit_game"):
                    ui[func].__globals__["log"]=log
            if mode.startswith(tuple("1."+str(i)+"." for i in range(14,22))):
                assert "原版 · 切换加载器" in xml
                capture("home-selected")
                assert click("加载本地 Mod")
                wait_ui(ui["version"]+" 启动实例")
                assert click("Fabric 0.")
                time.sleep(1)
                xml=wait_ui("Fabric 0.")
                assert "启动实例" not in xml and mode+" · 已安装" in xml
                capture("home-fabric")
                assert click("加载本地 Mod")
                wait_ui("原版 · 切换加载器")
                print("Verified clear vanilla and Fabric toggle",mode,flush=True)
            wait_ui("开始游戏")
        if mode in ("clean","iris","fabric","quilt","neo","forge","forge19","forge21","oculus"): ui["prepare_mod_loader"]("Builder")
        if mode=="clean":
            modded=instance
            instance=instance.removesuffix("-fabric")
            log=instance+"/logs/latest.log"
            ui["wait_for"].__globals__["log"]=log
            ui["quit_game"].__globals__["log"]=log
    offline()
    assert not adb("find",instance+"/saves","-name","level.dat")
    if mode in ("cross","repeat","keyboard","sprint"):
        def select_release(release, y):
            global instance, log
            tap(44,169)
            wait_ui("已安装 (")
            time.sleep(1)
            capture("installed-"+release)
            tap(252,y)
            wait_ui(release+" · 已安装")
            instance="/data/user/0/"+pkg+"/files/instances/"+release
            log=instance+"/logs/latest.log"
            ui["wait_for"].__globals__["log"]=log
            ui["quit_game"].__globals__["log"]=log
        select_release("1.21" if mode=="cross" else "1.21.1",281 if mode=="cross" else 211)
    if mode=="cross":
        def checksum(file):
            value=adb("sha256sum",shlex.quote(file)).split()[0]
            assert len(value)==64
            return value
        source=join(start_local(True),1)
        original=checksum(source)
        tap(44,169)
        wait_ui("已安装 (2)")
        time.sleep(1)
        capture("before-copy")
        tap(1129,211)
        wait_ui("跨版本存档")
        capture("library")
        assert click("复制")
        wait_ui("确认复制")
        capture("confirm")
        assert click("确认复制")
        wait_ui("已复制",90)
        capture("copied")
        destination=source.replace("/instances/1.21/","/instances/1.21.1/")
        assert source!=destination and checksum(destination)==original
        assert checksum(source)==original
        adb("am","force-stop",pkg)
        adb("am","start","-W","-n",pkg+"/win.cheems.independent.CheemsActivity")
        wait_ui("Builder")
        select_release("1.21.1",211)
        assert join(start_local(True),2)==destination
        assert checksum(source)==original
        print("Preserved original 1.21 level.dat, reopened and saved the copy on 1.21.1",flush=True)
    elif mode.startswith("pick"):
        pid=start_local(True)
        capture("title")
        proof = adb("cat",log).lower()
        if mode in ("pickvanilla","pickpause"):
            assert not any(item in proof for item in ("fabric loader","quilt loader","neoforge","minecraftforge"))
        else:
            assert ui["selection"].split()[-2].lower() in proof
            if mode.startswith(("pickforge12","picklite")):
                assert 'unable to launch' not in proof
                assert 'created:' in proof or 'sound engine started' in proof
            if mode.startswith("pickiris") or mode in ("pickoldiris","picknewiris"):
                assert "iris" in proof and "sodium" in proof
            if mode.startswith("picklegacy") or mode.startswith("picknew"):
                assert "fabric loader" in proof
        if mode == "pickfabric":
            assert "fabric loader 0.19.5" in proof and "fabric-api 0.116.5+1.21.1" in proof
        if mode == "pickshader":
            assert "bsl_v" in proof
        if mode in ("pickdefaultforge","pickdefaultneo","pickneoforge","pickquilt","pickbareforge","pickbarefabric","pickmodneo","pickremove"):
            assert adb("test","-d",instance+"/mods","&&","echo","ready")=="ready"
            files=adb("find",instance+"/mods","-name","*.jar")
            if mode=="pickmodneo":assert "cloth-config" in files
            else:assert not files
            xml=wait_ui("按键",20)
            assert '等待游戏画面' not in xml
            print("Confirmed directory and controls after startup. JAR count",len(files.splitlines()),flush=True)
        print("Runtime loader log verified",ui["selection"],flush=True)
        if mode in ("pickrender","pickrenderforge","pickfabric","pickvanilla","pickquilt","pickbareforge","pickbarefabric","pickneoforge","pickremove") or os.environ.get("LOADER_WORLDS")=="true":
            join(pid,1)
        else:
            ui["quit_game"](parent,1)
        if mode=="pickpause":
            assert not adb("find",instance+"/mods","-name","*.jar")
            assert "fabric-api-0.116.5" in adb("ls",instance+"-fabric/mods")
            print("Vanilla ran offline with installed Fabric API isolated",flush=True)
            assert click("加载本地 Mod")
            wait_ui(ui["selection"])
            capture("resumed")
            instance += "-fabric"
            log=instance+"/logs/latest.log"
            ui["wait_for"].__globals__["log"]=log
            ui["quit_game"].__globals__["log"]=log
            pid=start_local(False)
            capture("title-resumed")
            proof=adb("cat",log).lower()
            assert "fabric loader 0.19.5" in proof and "fabric-api 0.116.5+1.21.1" in proof
            print("Resumed Fabric with original API on second offline launch",flush=True)
            ui["quit_game"](parent,2)
    elif (mode[0].isdigit() or mode.startswith(("b1.","a1."))):
        pid=start_local(True)
        capture("title")
        proof=adb("cat",log).lower()
        print("Loader lines",[s[:150] for s in proof.splitlines() if "fabric loader" in s][:2],flush=True)
        assert "fabric loader" in proof
        print("Version check",mode,"display captured for visual review",flush=True)
        if mode == "1.12.2":
            # Use the visible options row. One tap only, no blind retries.
            xs=[364,386,422,550,598,691,723,888,910]
            rows=buttons(xs)
            print("Legacy menu rows", rows,flush=True)
            assert any(abs(y-606)<12 for y in rows)
            then=time.monotonic()
            tap(470,606)
            for probe in range(10):
                # Both screens have a button at y=350. Require Done to appear
                # at the bottom and the old options/quit pair to disappear.
                current=buttons(xs)
                if any(abs(y-655)<12 for y in current) and not any(abs(y-606)<12 for y in current):break
                time.sleep(.35)
            else: raise AssertionError("Options did not open with one tap")
            print("Options visual response upper bound including adb capture",time.monotonic()-then,flush=True)
            capture("legacy-options")
            assert ui["same_process"](pid)
        elif mode.startswith(("a1.","b1.","1.0","1.8.","1.12.","15w")):
            assert ui["same_process"](pid)
        else:
            ui["quit_game"](parent,1)
    elif mode in ("multiplayer","realms"):
        menu_check(start_local(True))
    elif mode in ("repeat","arm"):
        for number in range(1, 11 if mode=="repeat" else 2):
            pid=start_local(number==1)
            if mode=="arm": time.sleep(50)
            capture(f"menu-{number}")
            assert ui["same_process"](pid)
            ui["quit_game"](parent,number)
    else:
        path=join(start_local(True),1)
    if mode=="clean":
        recorded=adb("cat",log)
        assert "Builder joined the game" in recorded
        assert not any(s in recorded.lower() for s in ("fabric loader","iris shaders","cheemstest.zip","sodium-fabric"))
        assert "enableShaders=true" in adb("cat",modded+"/config/iris.properties")
        assert "iris-fabric" in adb("ls",modded+"/mods")
        assert not adb("find",instance+"/mods","-name","*.jar")
        print("Shader check vanilla save isolated; enabled shader and mod files retained in Fabric",flush=True)
    if mode=="sprint":
        track=runpy.run_path(str(Path(__file__).with_name('touch-track.py')))
        track["prepare"](path,ui)
        assert path==join(start_local(False),2)
        track["stats"](path,ui)
    if mode=="local":
        assert path==join(start_local(False),2)
        print("Reopened and resaved the same ordinary world after restart",flush=True)
finally:
    capture("last")
    for line in adb("tail","-80",log).splitlines():
        if any(x in line for x in ["ERROR","Stopping!","Preparing level","Starting integrated","Preparing spawn"]):
            print(line[:180],flush=True)
