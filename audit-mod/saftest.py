"""Exercise Android DocumentsUI on clean emulator storage; never seed the app's mods folder."""
import time,subprocess,re,hashlib
import xml.etree.ElementTree as ET
from pathlib import Path

def exercise(ui,instance,output,case,report):
    click,adb,capture,wait,tap=[ui[k] for k in ('click','adb','capture','wait_ui','tap')]
    assert adb('getprop','ro.kernel.qemu')=='1'
    fixture=Path('picker-fixture')
    picks=sorted(fixture.glob('*.jar'))
    assert picks and not adb('ls','-A',instance+'/mods')
    def push(file,name):
        subprocess.run(['adb','push',str(file),'/sdcard/Download/'+name],check=True)
        adb('am','broadcast','-a','android.intent.action.MEDIA_SCANNER_SCAN_FILE','-d','file:///sdcard/Download/'+name)
    def dump():
        adb('uiautomator','dump','/sdcard/doc.xml')
        return adb('cat','/sdcard/doc.xml')
    def select(names):
        assert click('导入 JAR')
        time.sleep(3)
        screen=dump()
        if not all(n in screen for n in names):
            if not click('Show roots'):tap(36,49)
            time.sleep(2)
            assert click('Downloads')
            time.sleep(2)
            screen=dump()
        capture('files')
        for i,name in enumerate(names):
            root=ET.fromstring(screen)
            node=next((n for n in root.iter('node') if name in n.get('text','')+n.get('content-desc','')),None)
            assert node is not None,name
            x,y,r,b=map(int,re.findall(r'\d+',node.get('bounds')))
            px,py=str((x+r)//2),str((y+b)//2)
            adb('input','swipe',px,py,px,py,'800' if i==0 and len(names)>1 else '100')
            time.sleep(1)
            if len(names)>1:screen=dump()
        if len(names)>1:
            capture('multi')
            for button in ET.fromstring(screen).iter('node'):
                label=(button.get('text','') or button.get('content-desc','')).strip().lower()
                if label in ('open','select','done','ok','打开','选择','完成') and button.get('enabled')=='true':
                    x,y,r,b=map(int,re.findall(r'\d+',button.get('bounds')))
                    tap((x+r)//2,(y+b)//2)
                    break
            else:raise AssertionError('No multi-select confirmation button')
    names=['mod'+str(i)+'.jar' for i in range(len(picks))]
    for src,name in zip(picks,names):push(src,name)
    time.sleep(2)
    try:
        select(names)
        wait('已安装到 '+case.split('-')[0],20)
        capture('imported')
        for file,name in zip(picks,names):
            expected=hashlib.sha256(file.read_bytes()).hexdigest()
            assert adb('sha256sum',instance+'/mods/'+name).startswith(expected)
        report['saf_import']=len(picks)
        print('Verified files via SAF',case,len(picks),flush=True)
        if case=='1.21.1-fabric':
            damaged=fixture/'bad.jar'
            damaged.write_bytes(b'incomplete')
            push(damaged,'bad.jar')
            time.sleep(2)
            select(['bad.jar'])
            wait('不是完整的 Mod 文件',20)
            capture('bad-rejected')
            assert sorted(adb('ls','-A',instance+'/mods').splitlines())==names
            report['damaged_rejected']=True
        time.sleep(1)
        assert not adb('find','/data/user/0/'+ui['pkg']+'/files/mod-cache','-name','.document-*')
        report['cleaned']=True
    finally:
        capture('picker-end')
