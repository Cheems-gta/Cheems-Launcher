"""Use the classic three-tab component picker in our pinned emulator harness."""
from pathlib import Path

def patch(file, before, after):
    path = Path('device/host') / file
    source = path.read_text()
    assert before in source, before
    path.write_text(source.replace(before, after))

patch('independent-test.py','游戏下载 (933)','游戏下载 (')
patch('independent-test.py','wait_ui("26.4")','wait_ui("搜索版本号")')
patch('independent-test.py','xml = wait_ui("Mod 加载器")','xml = wait_ui("加载器")')
patch('independent-test.py','assert "光影加载器" in xml and "BSL" not in xml',
      'assert "光影" in xml and "Mod" in xml and "BSL" not in xml')
patch('local-singleplayer.py','    assert parent and click("开始游戏")','''    adb("wm","size","1280x582")
    time.sleep(2)
    assert parent and click("开始游戏")''')
patch('local-singleplayer.py','    assert pid and pid != parent','''    assert pid and pid != parent
    for i in range(5):
        time.sleep(1)
        capture("launch-"+str(i))''')
patch('local-singleplayer.py','        capture("title")\n        proof =','''        capture("title")
        adb("uiautomator","dump","/sdcard/ready.xml")
        xml=adb("cat","/sdcard/ready.xml")
        assert "查看游戏" not in xml and "启动中断" not in xml
        assert "Forge view=" in adb("logcat","-d","-s","CheemsRenderer:I")
        proof =''')

# The original harness checks a 720px-tall framebuffer at GUI scale 3.
# Our 582px fixture uses GUI scale 2. Sample both sides and tap Quit, not the background.
patch('independent-test.py','offset = len(raw) - 1280*720*4',
      'assert struct.unpack_from("<II", raw) == (1280,582)\n    offset = len(raw) - 1280*582*4')
patch('independent-test.py','358,377,395,411,555,600,665,682,698,876,905,920',
      '452,464,482,590,606,620,655,668,682,789,803,820')
patch('independent-test.py','[606,534]', '[428]')
patch('independent-test.py','tap(859, quit_y)','tap(746, quit_y)')

# Select through Flutter, kill and reopen the app before adding an instance.
patch('independent-test.py','        capture("before-login")','''        capture("before-login")
        selected = os.environ["SCENERY"]
        label = {"meadow":"开阔草原","coast":"蔚蓝海岸","sunrise":"暖阳山谷"}[selected]
        assert click("设置")
        wait_ui(label)
        if selected=="meadow":
            assert click("蔚蓝海岸")
            time.sleep(1)
        assert click(label)
        time.sleep(1)
        capture("theme-selected")
        assert click("主页")
        wait_ui("选择版本")
        time.sleep(1)
        capture("theme-home")
        adb("am","force-stop",pkg)
        adb("am","start","-W","-n",pkg+"/win.cheems.independent.CheemsActivity")
        wait_ui("选择版本")
        time.sleep(1)
        capture("theme-restart")''')
