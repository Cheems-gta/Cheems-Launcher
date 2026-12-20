"""Combine signed-APK Android evidence with the two host check outputs after screenshot review."""
from pathlib import Path
import csv, sys, json, re, collections
base=Path(sys.argv[1])
out=Path(sys.argv[2])
out.mkdir(exist_ok=True)
repo='https://github.com/Cheems-gta/Cheems-Launcher/'
runs=[50438167775,50603237143]
def url(run,job): return repo+f'actions/runs/{run}/job/{job}'
def write(name, header, data):
    with (out/('Cheems-'+name+'.csv')).open('w',encoding='utf-8-sig',newline='') as f:
        writer=csv.writer(f)
        writer.writerow(header)
        writer.writerows(data)
def items(file):
    with file.open() as f: return list(csv.DictReader(f,delimiter='\t'))
def key(v): return v['game'],v['loader'],v['sha512']
def checks(which):
    p=base/which
    imports=items(p/'imports.tsv')
    paired=items(p/'pairs.tsv')
    assert len(imports)==618 and len(set(i['sha512'] for i in imports))==302
    assert all(i['download']=='verified' for i in imports)
    assert all(i['result']=='PASS' for i in paired)
    done={key(i) for i in paired}
    assert all(i['result']=='PASS' or key(i) in done for i in imports)
    return [[i['game'],i['loader'],i['title'],i['file'],'通过' if i['result']=='PASS' else i['result'],'通过' if key(i) in done else '未测',i['sha512']] for i in imports]
files=checks('ordinary')
assert files==checks('updated')
write('39.11-Mod-files',['游戏','加载器','Mod','文件','单文件导入和开关','搭配 Fabric API 导入','SHA-512'],files)
def mixed(which):
    return {tuple(r[:5]):r[5] for r in csv.reader((base/which/'collisions.tsv').open(),delimiter='\t')}
a,b=mixed('ordinary'),mixed('updated')
assert len(a)==320 and a.keys()==b.keys() and set(b.values())=={'blocked'}
pairs=[[*k,'拦截' if a[k]=='blocked' else '允许混装','拦截','不变'] for k in a]
write('39.11-Mod-pairs',['游戏','加载器','Mod','原文件','再导入','39.10','39.11','原文件内容'],pairs)
lib=base/'src/cheems_ui/lib'
games=dict(re.findall(r"GameVersion\('([^']+)',\s*'([^']+)'",(lib/'catalog.dart').read_text()+(lib/'snapshot_pins.dart').read_text()))
keys=Path('audit-mod/profiles.txt').read_text().split()
assert len(games)==933 and len(keys)==160
no_loader=[[k,{'release':'正式版','old_alpha':'Alpha','old_beta':'Beta','snapshot':'快照及特殊版'}[t],'此构建无加载器入口'] for k,t in games.items() if k not in {i.split('-')[0] for i in keys}]
write('39.10-no-loader',['版本','类型','范围'],no_loader)
world=[
 ['1.19.2','Forge 43.4.0','等价交换 1.1.0','进世界并保存',url(50437387159,155625196489)],
 ['1.20.1','Forge 47.4.0','等价交换 1.0.1','进世界并保存',url(50437387159,155625196461)],
 ['1.21.1','NeoForge 21.1.172','等价交换 1.1.0','进世界并保存',url(50437834200,155626677816)],
 ['1.21.1','Fabric 0.16.14','Fabric API 0.116.5','进世界并保存',url(50437834200,155626678103)],
 ['1.21.1','Forge 52.1.19','Cloth Config 15.0.166','进世界并保存',url(50437387159,155625196405)],
 ['1.21.1','NeoForge 21.1.268','Cloth Config 15.0.166','进世界并保存',url(50437387159,155625196447)],
 ['1.12.2','Forge 14.23.5.2860','工业时代 2 实验版 2.8.222','初始化异常 · EnumHelper',url(50438233654,155627953200)],
 ['1.12.2','Forge 14.23.5.2860','对照组，无 Mod','加载器完成加载',url(50438233654,155627952878)]]
write('39.10-Mod-worlds',['游戏','加载器','模组','实测','证据'],world)
world=[[ "39.10",*row ] for row in world]
if (base/'world11.json').exists():
    results=json.loads((base/'world11.json').read_text())
    update=[]
    for i,mode in enumerate(['forge19','forge','neo','fabric','pickforge','pickmodneo']):
        ident,verdict=results[mode]
        update.append(["39.11",*world[i][1:4],verdict,url(50604502149,ident)])
    write('39.11-Mod-worlds',['构建','游戏','加载器','模组','实测','证据'],update)
    world=update+world
matrix=[]
seen={}
for run,name in zip(runs,['matrix','retest']):
    path=base/(name+'.json')
    if not path.exists(): continue
    for k,v in json.loads(path.read_text()).items():
        result=next((base/name).glob('*/'+k+'/result.json'),None)
        if not result: continue
        proof=json.loads(result.read_text())
        assert proof['case']==k and v['state']==proof['state'] and v.get('init')==proof.get('init')
        seen[k]=(v,url(run,v['id']))
for k in keys:
    version,loader=k.split('-')
    v,link=seen.get(k,({},''))
    comp=v.get('component',{}).get('filename','仅测试 Mod')
    init=v.get('init',False)
    if init and v.get('menu'): status='已到主菜单'
    elif not v: status='待验证'
    elif v.get('state')=='launcher':status='自动化未能选择加载器'
    elif 'timed out' in v.get('error','') and version=='1.21.11':status='模拟器超时，待复测'
    elif init and loader in ('forge','neoforge','fabric') and (version.startswith('26.') or version in ['1.21.'+str(i) for i in range(6,12)]): status='画面异常'
    elif init:status='初始化后未确认主菜单'
    elif v.get('menu'):status='启动中断弹窗'
    elif v.get('error')=='Game exited': status='游戏进程退出'
    else:status='待复测'
    matrix.append([version,v.get('revision',loader),comp,'已执行' if init else '未确认',status,link])
assert len(seen)==len(keys) and set(seen)==set(keys)
write('39.10-Mod-runtime',['游戏','加载器','同装文件','测试 Mod 初始化','画面或中断点','证据'],matrix)
print(len(seen),len(no_loader),collections.Counter(r[-2] for r in matrix),collections.Counter(r[-3] for r in matrix))
tabs=[['加载测试',['版本','加载器','同装文件','测试 Mod','结果','证据'],matrix],['进世界',['构建','版本','加载器','模组','结果','证据'],world],['版本冲突',['版本','加载器','模组','原文件','再导入','39.10','39.11','原文件'],pairs],['导入检查',['版本','加载器','模组','文件','单文件','加前置'],[r[:-1] for r in files]],['无加载器',['版本','类型','原因'],no_loader]]
html=Path('reports/view.html').read_text().replace('DATA_HERE',json.dumps(tabs,ensure_ascii=False).replace('<','\\u003c'))
(out/'Cheems-Mod.html').write_text(html)
