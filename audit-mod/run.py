"""Exercise one game/loader pair on the disposable Actions emulator only."""
import json, os, re, runpy, subprocess, time, traceback
import xml.etree.ElementTree as ET
from pathlib import Path
ui=runpy.run_path('host/independent-test.py')
adb,tap,click,wait,capture,pkg=[ui[k] for k in ('adb','tap','click','wait_ui','capture','pkg')]
case=os.environ['MODE']
game,loader=case.split('-')
label={'ornithe':'Ornithe','fabric':'Fabric','legacyfabric':'Legacy Fabric','quilt':'Quilt','forge':'Forge','neoforge':'NeoForge','liteloader':'LiteLoader'}[loader]
instance='/data/user/0/'+pkg+'/files/instances/'+case
output=Path("evidence")/case
output.mkdir(parents=True,exist_ok=True)
report={'case':case,'state':'launcher','init':False,'menu':False}
if (output/'component.json').is_file():
    report['component']=json.loads((output/'component.json').read_text())
def component_log():
    if os.environ.get("SHADER_TEST"):
        raw=adb('cat',instance+'/logs/latest.log')
        report['optifine']=bool(re.search(r'\[OptiFine\]|OptiFine_1.12.2_HD_U_G5',raw))
        report['shader_log']=[line.split(']: ')[-1][:165] for line in raw.splitlines()
            if re.search(r'\[Shaders\]|OptiFine version|OptiFine ClassTransformer|Loaded shaderpack|BSL_v10',line,re.I)][:15]
        report['bsl']=bool(re.search(r'Loaded shaderpack:.*BSL_v10',raw,re.I))
        report['shader_errors']=len(re.findall(r'Shader error|Invalid program|Error compiling',raw,re.I))


    if not report.get('component'): return
    # Only report a loader log mention. Do not equate a JAR being discovered with initialization.
    raw=adb('cat',instance+'/logs/latest.log',instance+'/logs/debug.log').lower()
    named=report['component']['id'].replace('_','[-_]')
    report['mention']=bool(re.search(r'(?m)(?:^|[\s(])'+named+r'(?:[\s)@]|$)',raw))
def save():
    (output/'result.json').write_text(json.dumps(report,ensure_ascii=False))
    print('AUDIT',json.dumps(report,ensure_ascii=False),flush=True)
def phase(state):
    report['state']=state
    save()
def ready():
    raw=subprocess.check_output(['adb','exec-out','screencap'],timeout=20)
    offset=len(raw)-1280*720*4
    if offset not in (12,16):return False
    rows=[]
    for y in range(230,670,4):
        matches=0
        for x in (359,388,428,474,526,701,768,835,874,916):
            i=offset+4*(y*1280+x)
            pixels=raw[i:i+3]
            if max(pixels)-min(pixels)<16 and 58<min(pixels)<167:matches+=1
        if matches>=6: rows.append(y)
    return len(rows)>19 and rows[-1]-rows[0]>105
def check_world(pid):
    # Coordinates only for the 1280x720 disposable fixture at default 3x GUI scale.
    assert case=='1.12.2-forge' and adb('getprop','ro.kernel.qemu')=='1'
    assert not adb('ls','-A',instance+'/saves')
    tap(640,355)
    time.sleep(4)
    capture('world-list')
    tap(865,595)
    time.sleep(3)
    capture('new-world')
    tap(398,666)
    report['joined']=False
    for i in range(32):
        time.sleep(3)
        if not ui['same_process'](pid):
            report['world_exit']=True
            break
        if 'joined the game' in adb('tail','-200',instance+'/logs/latest.log'):
            time.sleep(10)
            report['joined']=True
            break
    capture('world-result')
    component_log()
    report['variant']=os.environ['SHADER_TEST']
    runs=adb('ls','-1',instance+'/crash-reports').splitlines()
    crash=[x for x in runs if re.fullmatch(r'crash-[a-zA-Z0-9._-]+\.txt',x)]
    raw=''
    for name in crash[:2]:
        raw+=adb('head','-90',instance+'/crash-reports/'+name)+'\n'
    raw+=adb('tail','-180',instance+'/logs/latest.log')+'\n'+adb('tail','-200',instance+'/logs/debug.log')
    relevant=re.compile(r'Caused by:|Exception|Error:|Description:|\bat [\w.$]+\(|[Ww]rong|OptiFine|Shader|[Ff]atal|\bFATAL\b|[Cc]rash')
    sensitive=re.compile('token|session|clientId|http|authorization|username|password|access.key',re.I)
    lines=[line[:225] for line in raw.splitlines() if relevant.search(line) and not sensitive.search(line)]
    report['details']=list(dict.fromkeys(lines))[:48]
    report['reports']=crash[:2]
    save()
    if not report['joined']:raise RuntimeError('Did not join the test world')

def run():
    assert adb('getprop','ro.kernel.qemu')=='1'
    ui['local_login']()
    assert click('选择版本')
    wait('已安装 (')
    time.sleep(1)
    assert click(game)
    wait('本地 Mod')
    assert click('本地 Mod')
    page=wait('准备并启用')
    phase('loader-choice')
    for n in ET.fromstring(page).iter('node'):
        text=(n.get('content-desc','') or n.get('text','')).strip()
        if text.startswith(label+' ') and re.match(r'[0-9]',text[len(label)+1:]):
            report['revision']=text.splitlines()[0]
            x,y,r,b=map(int,re.findall(r'\d+',n.get('bounds')))
            tap((x+r)//2,(y+b)//2)
            break
    else: raise RuntimeError('Missing '+label)
    wait('准备并启用 '+label)
    if os.getenv('SAF_TEST')=='true':
        from saftest import exercise
        phase('system-picker')
        exercise(ui,instance,output,case,report)
        save()
    assert click('准备并启用 '+label)
    phase('loader-files')
    for attempt in range(72):
        page=wait('本地 Mod',15)
        if '已启用 '+label in page:break
        if any(t in page for t in ('无法准备','失败','不支持','无效','错误')):
            raise RuntimeError('Loader preparation rejected')
        time.sleep(2)
    else: raise RuntimeError('Loader preparation timed out')
    phase('launch')
    adb('input','keyevent','BACK')
    wait('开始游戏')
    assert click('开始游戏')
    pid=''
    for i in range(70):
        pid=ui['game_pid']()
        if pid:break
        time.sleep(2)
    assert pid,'No game process'
    phase('process')
    start=time.monotonic()
    last=False
    while time.monotonic()-start<220:
        if not ui['same_process'](pid):raise RuntimeError('Game exited')
        if not report['init'] and adb('cat',instance+'/cheems-audit-init.txt')==case:
            report['init']=True
            phase('initialized')
        menu=report['init'] and ready()
        if menu and last:
            time.sleep(4)
            if ready() and ui['same_process'](pid):
                capture('title')
                report['menu']=True
                component_log()
                phase('menu-candidate')
                if os.environ.get('SHADER_TEST'):check_world(pid)
                if report['init']:return
                raise RuntimeError('Menu without marker')
        last=menu
        time.sleep(4)
    raise RuntimeError('No visible menu')
try:
    run()
except Exception as err:
    report['error']=str(err)[:120]
    traceback.print_exc()
    capture('failed')
    component_log()
    lines=adb('tail','-250',instance+'/logs/latest.log').splitlines()
    report['diagnosis']=[line[:195] for line in lines if re.search(r'Caused by:|Exception in thread|Mod resolution failed|Missing mandatory|Unable to launch|Incompatible mod|Could not execute entrypoint',line)][:6]
    save()
    raise
finally:
    save()
