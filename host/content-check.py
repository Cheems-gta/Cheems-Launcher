"""Exercise DocumentsUI with real SAF grants, Modrinth files and world data."""
import json, runpy, subprocess, time, zipfile
from pathlib import Path
ui=runpy.run_path('host/independent-test.py')
adb,capture,click,wait,tap=[ui[k] for k in ('adb','capture','click','wait_ui','tap')]
def press(label):
    assert click(label),label
def roots():
    if not click('Show roots'): tap(36,49)
    time.sleep(2)
    capture('roots')
def tree():
    subprocess.run(['bash','host/prepare-tree-probe.sh'],check=True)
    adb('am','start','-W','-n','win.cheems.probe/.TreeProbe')
    time.sleep(4)
    roots()
    press('Cheems Launcher')
    wait('1.21.1-fabric')
    capture('instances')
    press('1.21.1-fabric')
    time.sleep(3)
    capture('folder')
    if not click('Use this folder'): press('USE THIS FOLDER')
    time.sleep(2)
    if not click('Allow'): press('ALLOW')
    wait('SAF passed',25)
    capture('external-write')
    print('Other Android app wrote, renamed, read and deleted a jar via the user-selected tree',flush=True)
def content():
    f=json.load(open('app/cheems_ui/assets/forge/components.json'))['1.21.1-fabric']['Fabric API'][0]['file']
    pack={'name':'Check','game':'minecraft','versionId':'1','formatVersion':1,
        'dependencies':{'minecraft':'1.21.1','fabric-loader':'0.16.14'},
        'files':[dict(path='mods/'+f['filename'],hashes=f['hashes'],downloads=[f['url']],fileSize=f['size'])]}
    with zipfile.ZipFile('Check.mrpack','w') as z:
        z.writestr('modrinth.index.json',json.dumps(pack))
        z.writestr('overrides/config/cheems-check.txt','confirmed')
    subprocess.run(['adb','push','Check.mrpack','/sdcard/Download/Check.mrpack'],check=True)
    adb('am','broadcast','-a','android.intent.action.MEDIA_SCANNER_SCAN_FILE','-d','file:///sdcard/Download/Check.mrpack')
    wait('同意并继续')
    press('同意并继续')
    wait('选择版本')
    press('选择版本')
    wait('已安装 (')
    press('1.21.1')
    wait('本地 Mod')
    press('下载中心')
    wait('钠',65)
    press('世界')
    wait('Voidblock')
    capture('maps')
    for copy in (1,2):
        press('Voidblock')
        wait('下载并安装')
        press('下载并安装')
        wait('已导入',100)
        capture('world-'+str(copy))
        assert adb('find',ui['instance']+'/saves','-name','level.dat').count('/level.dat')==copy
    press('整合包')
    wait('导入 MRPACK')
    for i in range(25):
        if click('导入 MRPACK'): break
        time.sleep(1)
    wait('选择文件')
    press('选择文件')
    time.sleep(4)
    if not click('Check.mrpack'):
        roots()
        press('Downloads')
        wait('Check.mrpack')
        press('Check.mrpack')
    wait('已安装整合包至',150)
    capture('pack-installed')
    instance=ui['instance']+'-fabric'
    assert adb('cat',instance+'/config/cheems-check.txt')=='confirmed'
    assert adb('sha256sum',instance+'/mods/'+f['filename']).startswith('0e66918a77abbfac7b564e7002e608fe7d3213c773f05844166032e7eae9569c')
    print('Two world saves, client pack dependency and override verified',flush=True)
try:
    if ui['mode']=='tree': tree()
    else: content()
finally:
    capture('last')
