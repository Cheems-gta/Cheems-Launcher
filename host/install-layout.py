"""Reproduce the reported short landscape viewport and verify the category layout."""
import runpy
import time
from pathlib import Path

ui = runpy.run_path(str(Path(__file__).with_name('independent-test.py')))
adb, capture, click, wait_ui = [ui[key] for key in ('adb','capture','click','wait_ui')]

def press(label, expected):
    assert click(label), label
    return wait_ui(expected)

def snapshot(name):
    time.sleep(.6)
    capture(name)

try:
    wait_ui('同意并继续')
    xml=press('同意并继续','选择版本')
    assert '开启你的世界' not in xml and '本地 Mod' not in xml and '1.21.1' not in xml
    snapshot('empty-home')
    press('选择版本','游戏下载 (933)')
    press('1.21.1','模组加载器')
    snapshot('loaders')
    press('Forge','Forge 加载器版本')
    snapshot('versions')
    press('52.1.20 · 默认','Forge 52.1.20')
    snapshot('selected')
    xml=press('Mod','Cloth Config')
    assert 'BSL' not in xml
    snapshot('forge-mods')
    press('Cloth Config','15.0.166+forge')
    press('15.0.166+forge','安装清单 (')
    xml=press('光影','选择 Fabric')
    assert 'Cloth Config' not in xml and 'Forge 1.21.1 暂无' in xml
    snapshot('forge-shaders')
    press('选择 Fabric','Fabric 加载器版本')
    press('0.16.14 · 默认','BSL')
    snapshot('shaders')
    if not click('BSL'):
        adb('input','swipe','885','419','885','186','380')
        time.sleep(.8)
        assert click('BSL')
    wait_ui('安装清单 (')
    snapshot('bsl')
    xml=press('Mod','前置 Mod')
    assert 'BSL' not in xml
    snapshot('mods')
    press('Fabric API','0.116.5+1.21.1')
    press('0.116.5+1.21.1','前置 Mod')
    snapshot('api-selected')
    xml=press('安装清单','Minecraft 1.21.1')
    snapshot('summary')
    for i in range(4):
        if 'BSL_v' in xml and 'fabric-api-0.116.5' in xml: break
        adb('input','swipe','624','350','624','214','480')
        time.sleep(.6)
        adb('uiautomator','dump','/sdcard/summary.xml')
        xml += adb('cat','/sdcard/summary.xml')
    assert 'fabric-api-0.116.5' in xml and 'BSL_v' in xml and 'cloth-config' not in xml
    snapshot('summary-bottom')
    adb('input','keyevent','BACK')
    # Back first dismisses the install summary, then leaves details.
    wait_ui('安装组件')
    time.sleep(.7)
    adb('input','keyevent','BACK')
    wait_ui('游戏下载 (')
    assert click('主页')
    xml=wait_ui('选择版本')
    assert not any(s in xml for s in ('开启你的世界','本地 Mod','开始游戏','1.21.1'))
    snapshot('after-browse')
    print('Verified separated categories on 1280x582', flush=True)
finally:
    capture('last')
