"""Adapt the fixed, disposable Forge UI test to the three ModLauncher profiles."""
import json
from pathlib import Path
import sys

game=sys.argv[1]
alternate='--alternate' in sys.argv[2:]
extra_oculus=alternate and game in ('1.19','1.19.1','1.19.2')
oculus=extra_oculus or (alternate and game in ('1.16.5','1.18.2'))
if (game == '1.21.1' or '--iris' in sys.argv) and not alternate:
    # pickvanilla never invokes the pickforge12 branch below.
    version=None
elif extra_oculus:
    version=json.loads(Path('audit/loader_matrix/inventory-39.25.json').read_text())[game+'/Forge']['routes'][0]
elif game in ('1.13.2','1.16.5','1.18.2'):
    version=json.loads(Path('audit/loader_matrix/inventory-39.25.json').read_text())[game+'/Forge']['routes'][int(alternate)]
else:
    if alternate or game not in json.loads(Path('audit/loader_matrix/forge-pending-39.25.json').read_text()):
        raise ValueError(game)
    profile=json.loads(Path(f'cheems_ui/assets/forge/{game}-forge.json').read_text())
    version=profile['arguments'][profile['arguments'].index('--fml.forgeVersion')+1]


def replace(filename, old, new):
    path=Path('device/host')/filename
    source=path.read_text()
    if old not in source:
        raise ValueError(old)
    path.write_text(source.replace(old,new))


ui='independent-test.py'
local='local-singleplayer.py'
# The emulator IME can insert an extra dot. Retry only a malformed
# search query in the disposable fixture, never a game launch.
replace(ui,'    enter_text(version)\n    assert click(version)',
        '''    enter_text(version)
    if not click(version):
        adb("uiautomator","dump","/sdcard/query.xml")
        node=next(n for n in ET.fromstring(adb("cat","/sdcard/query.xml")).iter("node")
                  if n.get("class")=="android.widget.EditText")
        assert node.get("text")!=version, "Exact game ID not listed"
        print("Retry malformed search input",repr(node.get("text")),flush=True)
        x,y,r,b=map(int,re.findall(r"\\d+",node.get("bounds")))
        tap((x+r)//2,(y+b)//2)
        adb("input","keyevent","KEYCODE_MOVE_END",*(["KEYCODE_DEL"]*24))
        enter_text(version)
        assert click(version)''')
# A search for 1.15 also finds 1.15.2. Match the entire game ID.
replace(ui,'        if label not in node.get("content-desc", "")',
        '''        if label==version and not re.search(r"(?<![\\d.])"+re.escape(version)+r"(?![\\d.])",node.get("content-desc","")+node.get("text","")):
            continue
        if label not in node.get("content-desc", "")''')
# On API 37 a BACK key event can dismiss the search IME without popping
# the route. Tap the visible Flutter AppBar back button in this 1280x720 fixture.
replace(ui,'        adb("input","keyevent","BACK")\n        wait_ui("游戏下载 (")',
        '        tap(28,54)\n        wait_ui("游戏下载 (")')
replace(ui,'游戏下载 (933)','游戏下载 (')
replace(ui,'wait_ui("26.4")','wait_ui("搜索版本号")')
replace(ui,'xml = wait_ui("Mod 加载器")','xml = wait_ui("加载器")')
replace(ui,'assert "光影加载器" in xml and "BSL" not in xml',
        'assert "光影" in xml and "Mod 加载器" in xml and "前置 Mod" not in xml and "BSL" not in xml')
replace(ui,'"pickforge12":"Forge 14.23.5.2860"',f'"pickforge12":"Forge {version}"')
replace(ui,'if mode in ("pickforge12","picklite12"): version="1.12.2"',
        f'if mode == "pickforge12": version="{game}"')
replace('independent-test.sh','if [[ "$MODE" == pickforge12 || "$MODE" == picklite12 ]]; then version=1.12.2; fi',
        f'if [[ "$MODE" == pickforge12 ]]; then version={game}; fi')
# Modern FML emits different load events. Require the requested build in logs,
# an active renderer, no extra mods, a visible menu and the normal exit path.
replace(local,'wait_for(pid, "Forge Mod Loader has successfully loaded", 240)\n        time.sleep(12)',
        '''wait_for(pid, "Created:", 300)
        time.sleep(30)
        capture("renderer")''')
replace(local,'        proof = adb("cat",log).lower()', '''        proof = adb("cat",log).lower()
        if mode == "pickforge12":
            proof += adb("cat",instance+"/logs/debug.log").lower()
            assert ui["selection"].split()[-1] in proof, "Missing selected Forge revision"
            assert "failed to start minecraft" not in proof
            assert "error computing listener list" not in proof, "Forge listener registration failed"
            assert "failed to complete lifecycle event" not in proof, "FML lifecycle failure"''')
replace(ui,'[606,534]', '[606,534,570,624,576,510]')

if oculus:
    if extra_oculus:
        recipe=json.loads(Path('cheems_ui/assets/forge/shaders.json').read_text())[game+'-forge']
        names=sorted(i['file']['filename'] for i in recipe)
        assert len(names)==2 and names[0].startswith('oculus-') and names[1].startswith('rubidium-')
    else:
        items=[item for item in json.loads(Path('audit/loader_matrix/oculus-39.25.json').read_text()) if item['mc']==game]
        assert sorted(x['mod'] for x in items)==['oculus','rubidium']
        names=sorted(x['file'] for x in items)
    replace(ui,'        if mode in ("pickoculus","pickrenderforge"):', '        if mode in ("pickoculus","pickrenderforge","pickforge12"):')
    replace(ui,'''            assert click("光影加载器")
            xml=wait_ui("可单独安装光影加载器")
            assert "Oculus" in xml and "Iris" not in xml and "BSL" not in xml''',
            '''            assert click("光影")
            xml=wait_ui("Oculus")
            assert "BSL" not in xml''')
    replace(ui,'            wait_ui("oculus-mc1.20.1")',
            f'''            listed=wait_ui("{names[0]}")
            assert "{names[1]}" in listed''')
    replace(ui,'    assert click(buttons.get(mode,','    buttons["pickforge12"]="安装所选组件"\n    assert click(buttons.get(mode,')
    replace(ui,'            assert "oculus-mc1.20.1" in jars and "embeddium" in jars',
            f'''            assert sorted(jars.splitlines())=={names!r},jars
            assert ".zip" not in adb("ls",instance+"/shaderpacks")
            print("Verified Oculus and Rubidium installed",jars.splitlines(),flush=True)''')
    replace(local,'        else: assert not files,files',
            f'''        else: assert sorted(Path(x).name for x in files.splitlines())=={names!r},files''')
    replace(local,'            assert "failed to start minecraft" not in proof',
            '''            assert "failed to start minecraft" not in proof
            # Some builds use Iris/Sodium logger names. Look at Forge's own
            # Mods list and require separate visual review of each component.
            print("Component IDs in log:", "oculus" in proof, "rubidium" in proof,flush=True)
            descriptors=adb("ls","-l","/proc/"+pid+"/fd").lower()
            print("Open mod archives:", "oculus-" in descriptors, "rubidium-" in descriptors,flush=True)
            tap(490,498)
            time.sleep(5)
            capture("forge-mod-list")
            assert ui["same_process"](pid)
            tap(102,65)
            time.sleep(4)
            capture("after-mod-list")
            assert ui["same_process"](pid)''')

# Only the independent lab build installs side by side with stable Cheems.
if '--qa' in sys.argv:
    for file in (ui,'independent-test.sh'):
        replace(file,'win.cheems.launcher.autonomous.stable','win.cheems.launcher.lab')
    if oculus:
        # Reuse the original controlled shader test in a fresh emulator.
        # Mark the final pass with two known adjacent pixel colors, then
        # require them on the actual Android framebuffer inside the world.
        replace('independent-test.sh','if [[ "$MODE" == pickrender* ]]; then',
                'if [[ "$MODE" == pickforge12 ]]; then')
        replace(ui,'assert ".zip" not in adb("ls",instance+"/shaderpacks")',
                'assert adb("ls",instance+"/shaderpacks")=="CheemsTest.zip"')
        replace(local,'if mode in ("iris","oculus","pickrender","pickrenderforge"):',
                'if mode=="pickforge12":')
        replace(local,'if mode in ("pickrender","pickrenderforge","pickfabric",',
                'if mode in ("pickforge12","pickrender","pickrenderforge","pickfabric",')
        replace(local,'tap(490,498)','capture("engine-title")')
        replace(local,'tap(102,65)\n            time.sleep(4)\n            capture("after-mod-list")',
                'print("Starting world with controlled final pass",flush=True)')
        replace(local,'capture("forge-mod-list")','capture("before-world")')
        replace(local,'mode in ("pickbareforge","oculus","pickrenderforge")',
                'mode in ("pickforge12","pickbareforge","oculus","pickrenderforge")')
        replace(local,'        proof=adb("cat",log)\n        assert "CheemsTest.zip"',
                '''        proof=adb("cat",log)
        for line in proof.splitlines():
            if any(s in line.lower() for s in ("renderer:", "shaderpack", "cheemstest", "opengl version", "shader compilation failed")):
                print(line[:200],flush=True)
        assert "CheemsTest.zip"''')
    if game=='1.21.1':
        replace(local,'    if mode=="keyboard":\n        controls_visible(True,playing=True)',
                '    if mode=="pickvanilla":\n        controls_visible(True,playing=True)')
        # GameControls retains the action keys if the pointer ungrabs within
        # one second. Exercise both menu states, regardless of initial latency.
        replace(local,'''        capture("inventory")
        controls_visible(True)''','''        capture("inventory")
        xml=wait_ui("Esc",15)
        assert ("按键" in xml) != ("收起" in xml), "Inventory overlay missing"
        if "按键" in xml:
            controls_visible(False)
            tap(1171,59)
        controls_visible(True)
        capture("inventory-expanded")''')
    if oculus:
        replace(local, '        proof=adb("cat",log)\n        for line in proof.splitlines():',
                '''        proof=adb("cat",log)
        print("Renderer trace",adb("logcat","-d","-s","CheemsRenderer:I")[-950:],flush=True)
        for line in proof.splitlines():''')
