"""Use the published Android UI and check which instance actually received the ZIP."""
import json,os,runpy,time,hashlib,subprocess
from pathlib import Path
ui=runpy.run_path("host/independent-test.py")
click,wait,adb,capture,pkg=[ui[k] for k in ('click','wait_ui','adb','capture','pkg')]
game,loader=os.environ["MODE"].split('-')
label,rev={'ornithe':('Ornithe','0.16.14'),'forge':('Forge','14.23.5.2860')}[loader]
assert adb('getprop','ro.kernel.qemu')=='1'
try:
    ui['local_login']()
    assert click('选择版本')
    wait('已安装 (')
    assert click('管理版本')
    wait('Mod 加载器')
    capture('loaders')
    assert click(label)
    wait(label+' 加载器版本')
    assert click(rev+' · 默认')
    wait(label+' '+rev)
    if loader=='forge':
        assert click('光影加载器')
        wait('OptiFine')
        assert click('OptiFine')
        wait('OptiFine_1.12.2_HD_U_G5.jar')
        capture('publisher')
        assert click('取消')
        wait('光影加载器')
    assert click('光影')
    wait('BSL')
    capture('shader-list')
    assert click('BSL')
    wait('安装所选组件')
    assert click('安装所选组件')
    wait('重新校验',180)
    folder='/data/user/0/'+pkg+'/files/instances/'+game+'-'+loader
    pack=json.loads(Path('app/cheems_ui/assets/forge/components.json').read_text())['1.21.1-fabric']['BSL'][0]['file']
    target=folder+'/shaderpacks/'+pack['filename']
    assert hashlib.sha512(subprocess.check_output(['adb','exec-out','cat',target])).hexdigest()==pack['hashes']['sha512']
    assert not adb('ls',folder+'/optionsshaders.txt') and not adb('ls',folder+'/config/iris.properties')
    print('Verified shader ZIP through component picker for',game,loader,pack['filename'],flush=True)
    capture('saved')
finally:
    capture('last')
