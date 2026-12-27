from pathlib import Path
import time,os,re,subprocess,xml.etree.ElementTree as ET
def adb(*args):
    return subprocess.check_output(['adb','shell',*args],timeout=50,text=True).strip()
def screen():
    adb('rm','-f','/sdcard/cheems.xml')
    adb('uiautomator','dump','/sdcard/cheems.xml')
    xml=adb('cat','/sdcard/cheems.xml')
    return list(ET.fromstring(xml).iter('node')) if xml.startswith('<?xml') else []
def capture(name):
    Path('proof',name+'.png').write_bytes(subprocess.check_output(['adb','exec-out','screencap','-p']))
def tap(node):
    a,b,x,y=map(int,re.findall(r'\d+',node.attrib['bounds']))
    adb('input','tap',str((a+x)//2),str((b+y)//2))
def installed():
    return 'versionCode=1428 ' in adb('dumpsys','package','win.cheems.launcher.autonomous.stable')
def launch():
    adb('am','start','-W','-n','win.cheems.updater/.UpdateActivity')
Path('proof').mkdir(exist_ok=True)
interrupt=os.getenv('DROP')=='1'
dropped=False
allowed=False
last=''
try:
    launch()
    for step in range(210):
        time.sleep(2)
        nodes=screen()
        if not nodes:continue
        text=' '.join(n.get('text','') for n in nodes)
        if text!=last:
            print(text[:170],flush=True)
            last=text
        if '已安装 39.24' in text and installed():
            capture('complete')
            assert not interrupt or dropped
            print('PASS Android package manager confirms 1428 and helper completion',flush=True)
            break
        if '签名不匹配' in text or '校验未通过' in text or '跳转验证失败' in text:raise AssertionError(text)
        if '暂停下载' in text:
            amount=re.search(r'([0-9.]+) / 334.12 MiB',text)
            if amount and 1<float(amount[1])<310:
                if not dropped:capture('download')
                if interrupt and not dropped:
                    adb('cmd','connectivity','airplane-mode','enable')
                    time.sleep(8)
                    assert adb('cmd','connectivity','airplane-mode')=='enabled'
                    capture('network-loss')
                    adb('cmd','connectivity','airplane-mode','disable')
                    dropped=True
                    time.sleep(5)
                elif dropped:capture('resume')
            continue
        if 'Allow from this source' in text:
            capture('permission')
            switch=next((n for n in nodes if n.get('checkable')=='true'),None)
            if switch is not None and switch.get('checked')=='false':tap(switch);time.sleep(2)
            adb('input','keyevent','BACK')
            allowed=True
            time.sleep(2)
            continue
        if installed():
            launch()
            continue
        for n in nodes:
            label=n.get('text','').lower()
            if label in ('继续安装','继续下载','update','install','更新','安装') and n.get('enabled')=='true':
                capture('installer-'+str(step))
                tap(n)
                time.sleep(3)
                break
    else:raise AssertionError('not updated')
finally:
    capture('last')
    print(adb('logcat','-b','crash','-d')[-1600:])
