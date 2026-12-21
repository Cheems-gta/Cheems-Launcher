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
