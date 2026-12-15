"""Synthetic files only. Verify launcher's exact-version cleanup in a disposable Android installation."""
import runpy,time
from pathlib import Path
ui=runpy.run_path(str(Path(__file__).with_name('independent-test.py')))
adb,capture,click,wait_ui,tap=[ui[k] for k in ('adb','capture','click','wait_ui','tap')]
pkg=ui['pkg']
root='/data/user/0/'+pkg+'/files/'
def exists(path):
    return adb('test','-e',root+path,'&&','echo','yes')=='yes'
try:
    wait_ui("同意并继续")
    assert click("同意并继续")
    wait_ui("选择版本")
    assert click("选择版本")
    wait_ui("已安装 (2)")
    time.sleep(1)
    capture("installed")
    tap(252,211)
    wait_ui("1.21.1 · 已安装")
    capture("selected-home")
    tap(44,169)
    wait_ui("已安装 (2)")
    time.sleep(1)
    # First row is always the preferred 1.21.1 in this fixture.
    tap(1180,211)
    wait_ui("卸载 1.21.1？")
    capture("confirmation")
    assert click("取消")
    wait_ui("已安装 (2)")
    assert exists("instances/1.21.1-fabric/mods/test.jar")
    tap(1180,211)
    wait_ui("确认卸载")
    assert click("确认卸载")
    wait_ui("已安装 (1)")
    capture("removed")
    assert not exists("versions/1.21.1")
    assert not exists("instances/1.21.1-fabric")
    assert not exists("instances/1.21.1")
    assert exists("versions/1.21/1.21.jar")
    assert exists("instances/1.21/shaderpacks/other.zip")
    assert "level.dat" in adb("find",root+"world-archive","-name","level.dat")
    tap(1129,211)
    wait_ui("跨版本存档")
    capture("library")
    assert click("复制")
    wait_ui("确认复制")
    capture("confirm-world")
    assert click("确认复制")
    wait_ui("已复制")
    capture("copied")
    assert adb("cat",root+"instances/1.21/saves/TestWorld/level.dat")=="fixture"
    assert not exists("instances/1.21/saves/TestWorld/session.lock")
    tap(44,108)
    xml=wait_ui("选择版本")
    assert not any(s in xml for s in ("开启你的世界","本地 Mod","开始游戏","1.21.1"))
    capture("after-removal")
    print("Verified cancel, scoped uninstall, archive and copy using synthetic files",flush=True)
finally:
    capture("last")
