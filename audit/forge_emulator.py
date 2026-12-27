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

# The pinned Forge fixture exercises the same UI flow for the 1.8.9 FML branch.
patch('independent-test.py','"pickforge12":"Forge 14.23.5.2860"', '"pickforge12":"Forge 11.15.1.2318-1.8.9"')
patch('independent-test.py','if mode in ("pickforge12","picklite12"): version="1.12.2"',
      'if mode == "pickforge12": version="1.8.9"')
patch('independent-test.sh','if [[ "$MODE" == pickforge12 || "$MODE" == picklite12 ]]; then version=1.12.2; fi',
      'if [[ "$MODE" == pickforge12 ]]; then version=1.8.9; fi')
patch('local-singleplayer.py','        print("Runtime loader log verified",ui["selection"],flush=True)',
      '''        assert "forge mod loader version 11.15.1.2318 for minecraft 1.8.9 loading" in proof
        print("Runtime loader log verified",ui["selection"],flush=True)''')

# Re-use the fixture against a second fresh emulator with its own base game.
import shutil
second=Path("device170")
shutil.copytree("device/host",second/"host")
for filename in ("local-singleplayer.py","independent-test.py","independent-test.sh"):
    target=second/"host"/filename
    body=target.read_text().replace("11.15.1.2318-1.8.9","10.13.4.1614-1.7.10")
    body=body.replace("11.15.1.2318 for minecraft 1.8.9","7.99.40.1614 for minecraft 1.7.10")
    body=body.replace('if mode == "pickforge12": version="1.8.9"',
                      'if mode == "pickforge12": version="1.7.10"')
    body=body.replace('if [[ "$MODE" == pickforge12 ]]; then version=1.8.9;',
                      'if [[ "$MODE" == pickforge12 ]]; then version=1.7.10;')
    target.write_text(body)
