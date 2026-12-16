"""Regression against actual Flutter screens on an isolated API 37 emulator."""
import runpy,time
from pathlib import Path
ui=runpy.run_path(str(Path(__file__).with_name('independent-test.py')))
adb,capture,click,wait_ui,enter_text=[ui[k] for k in ('adb','capture','click','wait_ui','enter_text')]
root='/data/user/0/'+ui['pkg']+'/files/'
def press(label):
    assert click(label),label
def exists(path):
    return adb('test','-e',root+path,'&&','echo','yes')=='yes'
def management():
    press('设置')
    wait_ui('管理与卸载 Mod')
    capture('settings')
    press('管理与卸载 Mod')
    wait_ui('选择要管理 Mod 的版本')
    capture('versions')
    press('1.21.1')
    wait_ui('fabric/test.jar')
    capture('manager')
    press('停用')
    wait_ui('已停用')
    jar='instances/1.21.1-fabric/mods/test.jar'
    assert exists(jar+'.disabled')
    press('启用')
    wait_ui('随此加载器启动')
    assert exists(jar)
    press('卸载')
    wait_ui('仅删除这个 Mod')
    capture('confirm')
    press('取消')
    wait_ui('fabric/test.jar')
    assert exists(jar)
    press('卸载')
    wait_ui('仅删除这个 Mod')
    press('卸载')
    wait_ui('这个实例还没有安装 Mod')
    assert not exists(jar) and not exists(jar+'.disabled')
    capture('removed')
    assert exists('versions/1.21.1/1.21.1.jar')
    assert exists('instances/1.21.1-fabric/saves/TestWorld/level.dat')
    assert exists('instances/1.21.1/shaderpacks/other.zip')
    assert exists('instances/1.21-fabric/mods/test.jar')
    print('Settings toggled, cancelled and removed only the selected Mod. Other version, world and shader survived.',flush=True)
def versions():
    press('选择版本')
    wait_ui('26.4')
    capture('newest')
    if ui['mode'].startswith("row"):
        game = "1.21." + ui['mode'][3:]
        enter_text(game)
        xml = wait_ui(game)
        assert '图形兼容测试' not in xml and '部分设备主菜单异常' not in xml
        assert '正式版 · 原版 / Fabric / Quilt / Forge / NeoForge' in xml
        capture("release-row")
        press(game)
        xml = wait_ui('主菜单可能出现黑块', 60)
        assert '图形兼容测试' not in xml and '下载游戏' in xml
        capture("install-details")
        print("Verified release label and separate display note", game, flush=True)
        return
    enter_text('1.21.')
    xml=wait_ui('1.21.11')
    assert '1.21.10' in xml and xml.index('1.21.11') < xml.index('1.21.10')
    assert '部分设备主菜单异常' not in xml and '图形兼容测试' not in xml
    capture('later-releases')
    press('1.21.11')
    wait_ui('客户端',90)
    xml=wait_ui('Mod 加载器')
    assert all(s in xml for s in ('加载器','Mod','光影'))
    capture('details')
    press('下载游戏')
    for i in range(160):
        time.sleep(3)
        adb('uiautomator','dump','/sdcard/install.xml')
        page=adb('cat','/sdcard/install.xml')
        if '游戏文件已就绪' in page:break
        assert '失败' not in page
    else: raise AssertionError('Download timed out')
    assert exists('versions/1.21.11/1.21.11.jar')
    capture('verified')
    print('Verified ordering and completed a clean 1.21.11 download',flush=True)
try:
    wait_ui('同意并继续')
    press('同意并继续')
    wait_ui('选择版本')
    if ui['mode']=='modsettings': management()
    else: versions()
finally:
    capture('last')
