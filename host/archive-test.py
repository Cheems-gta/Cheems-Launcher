"""Verify the real file-only flow at each end of the Java release list."""
from pathlib import Path
import runpy,time
ui=runpy.run_path(str(Path(__file__).with_name('independent-test.py')))
adb,capture,click,wait_ui,enter_text=[ui[k] for k in ('adb','capture','click','wait_ui','enter_text')]
pkg=ui['pkg']
try:
    wait_ui("同意并继续")
    assert click("同意并继续")
    wait_ui("选择版本")
    for game in ["1.0","26.4"]:
        ui["tap"](44,169)
        wait_ui("游戏下载 (104)")
        assert click("游戏下载 (104)")
        enter_text(game)
        assert click(game)
        xml=wait_ui("仅下载游戏文件")
        assert "安装组件 · "+game in xml and "开始游戏" not in xml
        capture("before-"+game)
        assert click("下载游戏")
        for i in range(144):
            time.sleep(3)
            adb('rm','-f','/sdcard/game.xml')
            adb('uiautomator','dump','/sdcard/game.xml')
            xml=adb('cat','/sdcard/game.xml')
            if "文件已校验，仅下载" in xml and "安装组件 · "+game in xml: break
            if "失败" in xml: raise RuntimeError("download failed "+game)
        else: raise RuntimeError("timeout "+game)
        assert "重新校验" in xml and "开始游戏" not in xml
        assert not adb("pidof",pkg+":game")
        capture("verified-"+game)
        adb('input','keyevent','BACK')
        wait_ui("游戏下载 (104)")
        ui["tap"](44,108)
        xml=wait_ui(game+" · 已安装")
        assert "管理文件" in xml and "开始游戏" not in xml
        assert not adb("pidof",pkg+":game")
        capture("files-"+game)
        print("Verified file-only download",game,flush=True)
finally:
    capture("last")
