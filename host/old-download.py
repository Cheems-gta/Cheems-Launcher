"""Run a clean Beta install on an emulator through the category dropdown."""
import runpy,time
from pathlib import Path
ui=runpy.run_path(str(Path(__file__).with_name('independent-test.py')))
adb,capture,click,wait_ui,enter_text=[ui[k] for k in ('adb','capture','click','wait_ui','enter_text')]
pkg=ui['pkg']
try:
    wait_ui("同意并继续")
    assert click("同意并继续")
    wait_ui("选择版本")
    assert click("选择版本")
    wait_ui("游戏下载 (933)")
    capture('catalog')
    for category, previous, expected in [('远古 Alpha','正式版','a1.2.6'),('远古 Beta','远古 Alpha','b1.7.3')]:
        if not click(previous): ui['tap'](153,154)
        wait_ui("远古 Alpha (35)")
        capture('categories')
        assert click(category+' (')
        wait_ui(expected)
        time.sleep(1)
        capture('alpha' if expected.startswith('a') else 'beta')
    assert click("b1.7.3")
    wait_ui("原版 · 兼容测试")
    capture('details')
    assert click("下载游戏")
    for i in range(160):
        time.sleep(3)
        adb("uiautomator","dump","/sdcard/check.xml")
        xml=adb("cat","/sdcard/check.xml")
        if i==1: capture("progress")
        if "游戏文件已就绪" in xml:break
        assert "失败" not in xml
    else:raise AssertionError('download timeout')
    capture("verified")
    print('Verified a clean in-app b1.7.3 download',flush=True)
    adb("cmd","connectivity","airplane-mode","enable")
    assert click("开始游戏")
    wait_ui("创建并离线登录")
    enter_text("Builder")
    assert click("创建并离线登录")
    for step in range(60):
        pid=ui["game_pid"]()
        if pid:break
        time.sleep(2)
    assert pid
    for step in range(6):
        time.sleep(10)
        capture("frame-"+str(step))
        assert ui["same_process"](pid)
    print("Beta process stayed alive for 60 seconds. Inspect the display separately.",flush=True)
finally:
    capture("last")
