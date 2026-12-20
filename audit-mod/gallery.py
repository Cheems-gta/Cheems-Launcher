"""Use the published Android UI and check which instance actually received the ZIP."""
import json,os,runpy,time,hashlib,subprocess
from pathlib import Path
ui=runpy.run_path("host/independent-test.py")
click,wait,adb,capture,pkg=[ui[k] for k in ('click','wait_ui','adb','capture','pkg')]
game,loader=os.environ["MODE"].split('-')
label,rev={'neoforge':('NeoForge','21.1.268'),'fabric':('Fabric','0.16.14'),'ornithe':('Ornithe','0.16.14'),'forge':('Forge','14.23.5.2860')}[loader]
assert adb('getprop','ro.kernel.qemu')=='1'
try:
    ui['local_login']()
    assert click('选择版本')
    wait('已安装 (')
    assert click('管理版本')
    wait('安装组件')
    wait(label)
    capture('loaders')
    assert click(label)
    wait(label+' 加载器版本')
    assert click(rev)
    wait(label+' '+rev)
    capture('loader-chosen')
    assert click('Mod')
    wait('前置 Mod')
    capture('mods')
    assert click('光影')
    screen=wait('光影与图形组件')
    assert '光影加载器' not in screen and 'Mod 加载器' not in screen
    if loader=='forge':
        wait('OptiFine')
        assert click('OptiFine')
        wait('OptiFine_1.12.2_HD_U_G5.jar')
        capture('publisher')
        assert click('取消')
        wait('光影与图形组件')
    wait('BSL')
    capture('shader-list')
    assert click('Complementary Reimagined' if loader=='neoforge' else 'BSL')
    wait('安装所选组件')
    if loader in ('fabric','neoforge'):
        wait('已选光影包')
        capture('selected')
        assert click('不添加光影')
        wait('安装加载器')
        capture('cleared')
        print('Verified direct Iris and shader pack selection and clearing in one tab',flush=True)
        raise SystemExit(0)
    for attempt in range(3):
        assert click('安装所选组件')
        for i in range(50):
            screen=ui['wait_ui']('安装组件',15)
            if '重新校验' in screen:break
            if '失败' in screen:
                capture('retry'+str(attempt))
                time.sleep(4)
                break
            time.sleep(2)
        if '重新校验' in screen:
            print('Install complete after',attempt+1,'attempts',flush=True)
            break
    assert '重新校验' in screen
    folder='/data/user/0/'+pkg+'/files/instances/'+game+'-'+loader
    pack=json.loads(Path('app/cheems_ui/assets/forge/components.json').read_text())['1.21.1-fabric']['BSL'][0]['file']
    target=folder+'/shaderpacks/'+pack['filename']
    assert hashlib.sha512(subprocess.check_output(['adb','exec-out','cat',target])).hexdigest()==pack['hashes']['sha512']
    assert not adb('ls',folder+'/optionsshaders.txt') and not adb('ls',folder+'/config/iris.properties')
    print('Verified shader ZIP through component picker for',game,loader,pack['filename'],flush=True)
    capture('saved')
finally:
    capture('last')
