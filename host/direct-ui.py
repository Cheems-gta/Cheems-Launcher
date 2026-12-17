"""Check the direct service after Android upgrades 1407 to 1410 on a clean emulator only."""
from pathlib import Path
import os,re,runpy,time,xml.etree.ElementTree as ET
ui = runpy.run_path(str(Path(__file__).with_name('independent-test.py')))
adb, tap, click, capture, wait_ui = [ui[k] for k in ('adb','tap','click','capture','wait_ui')]
pkg=ui['pkg']
try:
    wait_ui('同意并继续')
    assert click('同意并继续')
    wait_ui('选择版本')
    wait_ui('检查更新')
    capture('home')
    assert click('检查更新')
    wait_ui('当前已是最新版本',80)
    capture('current')
    print('39.6 Android app acknowledged the direct manifest')
finally:
    capture('last')
