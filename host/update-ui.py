"""End-to-end update from public build 1427 via the public feed on a clean emulator only."""
from pathlib import Path
import os,re,runpy,time,xml.etree.ElementTree as ET
ui = runpy.run_path(str(Path(__file__).with_name('independent-test.py')))
adb, tap, click, capture, wait_ui = [ui[k] for k in ('adb','tap','click','capture','wait_ui')]
pkg=ui['pkg']
def xml():
    adb('rm','-f','/sdcard/progress.xml')
    adb('uiautomator','dump','/sdcard/progress.xml')
    return adb('cat','/sdcard/progress.xml')
def open_updates():
    wait_ui("选择版本")
    if os.getenv('OFFLINE_START') == '1':
        # Keep the launcher open while reconnecting, so the manual check
        # runs without restarting the app or relying on a second auto check.
        time.sleep(12)
        wait_ui("检查更新")
        capture("home-offline")
        adb("cmd","connectivity","airplane-mode","disable")
        for _ in range(40):
            if 'VALIDATED' in adb("dumpsys","connectivity"):
                break
            time.sleep(1)
        time.sleep(4)
        assert click("检查更新")
    else:
        wait_ui("更新 39.24", 70)
        capture("home-available")
        assert click("更新 39.24")
    wait_ui("启动器更新")
def version():
    return 'versionCode=1428 ' in adb('dumpsys','package',pkg)
try:
    wait_ui("同意并继续")
    if os.getenv('OFFLINE_START') == '1':
        adb("cmd","connectivity","airplane-mode","enable")
        time.sleep(4)
        assert adb("cmd","connectivity","airplane-mode") == "enabled"
    assert click("同意并继续")
    open_updates()
    assert "39.24" in wait_ui("下载并更新",70)
    capture("available")
    assert click("下载并更新")
    dropped=False
    manual=False
    for i in range(155):
        time.sleep(2)
        page=xml()
        if i in (0,1,8,30,74):capture("downloading-"+str(i))
        assert '未经验证的地址' not in page and 'Gitee ·' not in page, 'legacy route rejection'
        amount=re.search(r'([0-9.]+) / 334[.]12 MiB',page)
        if amount and not dropped and 1<float(amount[1])<325 and "Cheems ·" in page:
            print("Interrupting download at",amount[0],flush=True)
            capture('before-offline')
            adb("cmd","connectivity","airplane-mode","enable")
            time.sleep(8)
            assert adb("cmd","connectivity","airplane-mode") == "enabled"
            capture('offline')
            adb("cmd","connectivity","airplane-mode","disable")
            dropped=True
            for _ in range(40):
                if "VALIDATED" in adb("dumpsys","connectivity"):break
                time.sleep(1)
            time.sleep(3)
            continue
        if dropped and '继续下载' in page and not manual:
            assert click('继续下载')
            manual=True
            continue
        if dropped and amount:
            print("After network recovery",amount[0],flush=True)
            capture('recovered')
        if 'com.android.settings' in page or 'packageinstaller' in page or '继续安装' in page:break
        if any(msg in page for msg in ("重试","校验未通过","无法打开")):
            raise AssertionError('Update download or signature verification failed')
    else: raise AssertionError('No installer')
    # Exercise Android's own confirmation screens. No policy or permission is
    # modified via adb, and this runs only in the disposable emulator.
    for i in range(18):
        if version():break
        page=xml()
        if not page.startswith('<?xml'):continue
        capture('system-'+str(i))
        nodes=list(ET.fromstring(page).iter('node'))
        if 'com.android.settings' in page and 'Allow from this source' in page:
            switch=next((n for n in nodes if n.get('checkable')=='true'),None)
            if switch is not None and switch.get('checked')=='false':
                assert click('Allow from this source')
                time.sleep(2)
                continue
            adb('input','keyevent','BACK')
        elif '继续安装' in page:
            assert click('继续安装')
        else:
            for node in nodes:
                if (node.get('text') or '').lower() in ('update','install','更新','安装') and node.get('enabled')=='true':
                    x,y,r,b=map(int,re.findall(r'\d+',node.get('bounds')))
                    tap((x+r)//2,(y+b)//2)
                    break
        time.sleep(3)
    assert dropped, 'network loss not exercised'
    assert version(),'system did not complete update'
    adb("am","force-stop",pkg)
    adb("am","start","-W","-n",pkg+"/win.cheems.independent.CheemsActivity")
    wait_ui("选择版本")
    wait_ui("检查更新",30)
    capture("home-entry")
    assert click("检查更新")
    wait_ui("启动器更新")
    wait_ui('当前已是最新版本',60)
    capture('current')
    assert click("关闭")
    wait_ui("选择版本")
    assert "启动器更新" not in xml()
    print("Verified update dialog opened and closed directly on home",flush=True)
    print('Confirmed installation through the Cheems update page and Android installer',flush=True)
finally:
    capture("last")
