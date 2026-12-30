"""Rebuild the Lab 121–123 evidence from CI artifacts and job log extracts.

Usage: python lab123_report.py jobs.json raw/ proof/
raw/JOB.zip must be the original artifact. proof/logs/JOB.txt must contain
the corresponding GitHub job URL and relevant unmodified log lines.
For offline verification run render_evidence.py on the resulting proof/.
"""
from pathlib import Path
from hashlib import sha256
from zipfile import ZipFile
from collections import Counter
import json
import re
import sys
from openpyxl import load_workbook
from report_render import make_table, ROOT
from render_evidence import sample, verify, world_pair
from render_gallery import render

GROUPS=['1.21.1','1.16.5','1.18.2','1.19.2','1.19.4','1.17.1','1.18','1.18.1']
REASONS=[
    ('BadGzipFile','存档读取脚本报错。ADB 对带空格的路径处理有误，另用文件拉取复查。'),
    ('Missing pause menu','进入世界，Esc 后未检出暂停菜单，未完成保存退出。'),
    ('strtoul_l','Zink 初始化时缺少 Vulkan 句柄，原生崩溃。'),
    ('000000000023065b','传入句柄后 Zink 仍在初始化阶段崩溃，OSMesa 偏移 0x23065b。'),
    ('Fatal signal','回退 GL4ES 后发生原生崩溃。'),
    ('colorSpaceCompute.csh','Oculus 计算着色器要求 GLSL 4.30，Softpipe 仅提供 3.30。'),
    ('final.fsh','最终片元着色器重定义内置函数 texture2D，光影管线创建失败。'),
    ('Missing UI: 疾跑','等待世界内控件超时，未完成画面验证。'),
    ('Missing distinct','同档 Sodium 单独运行时缺少地形纹理，画面检测未通过。'),
    ('All dimensions are saved','出现维度保存日志，但未通过退出检查。'),
    ('assert click(version)','未选中版本，未进入渲染测试。'),
]


def summarize(row, log, frames):
    if row['job'] in (163127433057,163127433070):
        assert all(k in log for k in ('Observed All dimensions are saved','Saved ordinary world',
                                      'Clean return to Cheems','Pause rows','Esc probe'))
        assert all('frames/'+str(row['job'])+'/'+name+'.png' in frames
                   for name in ('pause-first','pause-1','saved-1','quit-1'))
        # Manual review of saved-1.png caught a prompt not detected by CI.
        if row['stage']=='hold':
            assert row['ci']=='failure' and not world_pair(frames)
            return '未通过','已暂停并返回。首帧未见地形，转向后才出现。保存后画面提示 Invalid Session。'
        assert row['ci']=='success' and world_pair(frames)
        return '待复核','两视角和暂停通过，日志确认保存并返回。退出中出现 Invalid Session，需核查。'
    if row['ci']=='failure':
        for key,reason in REASONS:
            if key in log:
                return '未通过',reason
        raise ValueError(row['job'])
    assert row['ci']=='success'
    assert all(k in log for k in ['Passed Android check','Clean return to Cheems','Runtime loader log verified'])
    if row['shader']:
        assert row['pack'] and world_pair(frames)
        assert all(k in log for k in [
            'Builder joined the game','Using shaderpack: CheemsTest.zip',
            'Shader check world entered, shader final pass confirmed',
            'Frame checks passed','Saved ordinary world'])
        assert not any(k in log for k in [
            'Failed to create shader rendering pipeline','Shader compilation failed',
            'Fatal signal','Program link log for sodium:'])
        note='两视角纹理、双色标记、保存及返回检查通过。'
        if row['game']=='1.16.5':
            assert 'Verified persisted NBT' in log
            note+='另验 NBT、区块和玩家文件。'
        return '通过',note
    if row['loader']:
        return '菜单通过','仅检验 Forge 进入主菜单及返回，不含光影。'
    assert 'Saved ordinary world' in log
    return '原版通过','原版进世界并保存退出，不含 Mod 和光影。'


def collect(row, raw, proof):
    job=str(row['job'])
    logpath='logs/'+job+'.txt'
    log=(proof/logpath).read_text()
    assert log.startswith(row['url']+'\n')
    artifact=raw/(job+'.zip')
    assert sha256(artifact.read_bytes()).hexdigest()==row['zipSha256']
    folder=proof/'frames'/job
    folder.mkdir(parents=True,exist_ok=True)
    frames={}
    with ZipFile(artifact) as z:
        for f in sorted(z.namelist()):
            name=Path(f).name
            if not re.fullmatch(r'(?:joined-[12]|look-[12]|pause-(?:[12]|first)|ground|settled|title|last|after-failure|saved-[12]|quit-[12])\.png',name):
                continue
            p=folder/name
            rel=p.relative_to(proof).as_posix()
            assert rel not in frames
            p.write_bytes(z.read(f))
            frames[rel]=sample(p)
    assert frames
    game,mode,stage=(row[k] for k in ('game','mode','stage'))
    loader={'pickforge12':'Forge','pickrender':'Fabric','pickvanilla':''}[mode]
    shader=''
    if loader=='Fabric' and stage!='sodium':
        shader='Iris'
    if loader=='Forge' and game!='1.17.1':
        shader='Oculus'
    pack=bool(shader and stage!='disabled')
    device=re.search(r'Device level.dat SHA256 ([a-f0-9]{64})',log)
    driver=re.search(r'backend=(\w+)',log)
    backend=driver[1] if driver else '未就绪'
    if backend=='OSMesa' and 'OSMesa softpipe' in log:
        backend+=' Softpipe'
    label=shader or loader or '原版'
    if stage=='sodium':
        label='仅 Sodium'
    elif stage=='disabled':
        label+=' · 关闭光影包'
    elif pack:
        label+=' · CheemsTest'
    if stage and stage not in ('sodium','disabled'):
        label+=' · '+{'tap':'短按 Esc 125 ms','hold':'长按 Esc 750 ms',
                       'savedata':'复核存档','after':'启用光影包',
                       'softpipe':'软件渲染对照','softwait':'软件渲染延长等待',
                       'wait':'延长等待','save':'保存复查'}.get(stage,stage)
    row.update(log=logpath,frames=frames,apk=re.search(r'([a-f0-9]{64})  output/',log)[1],
               loader=loader,shader=shader,loaderGrade='',shaderGrade='',pack=pack,
               label=label,driver=backend,seed=device[1] if device else None,
               configured='low-uniform fresh instance mixin config=1' in log)
    row['review'],row['result']=summarize(row,log,frames)
    if row['seed'] and row['build']=='123' and stage in ('sodium','disabled','after'):
        assert world_pair(frames,pack)
        assert all(v['marker']==pack for k,v in frames.items()
                   if Path(k).stem in ('settled','ground'))
        row['result']='同档树冠可见，'+('有双色标记。' if pack else '无双色标记。')+row['result']
    if row['job']==162461023587:
        row['result']+='初帧未见地形，转向后才可见山坡。'
    probe=re.search(r'Esc probe .+',log)
    if probe:
        row['result']+=' '+probe[0]
    verify(proof,json.loads(json.dumps(row)))
    return row


def workbook(runs):
    w=load_workbook(ROOT/'compatibility-render.xlsx')
    old={s.title:list(s.values) for s in w}
    keys={(r[0],r[1]) for r in old['560 条差异'][1:]}
    assert len(keys)==560 and len({a for a,b in keys})==105 and len({b for a,b in keys})==17
    rows=[]
    for r in runs:
        assert all((r['game'],k) in keys for k in [r['loader'],r['shader']] if k)
        rows.append([r['game'],r['build'],r['loader'] or '原版',r['shader'] or '无',
                     r['label'],r['driver'],'已记录' if r['configured'] else '—',
                     '已核验' if r['seed'] else '—',r['review'],r['result'],'未实测',
                     '不变','不变',r['job'],r['url'],r['log']])
    make_table(w,'Lab 121–123 模拟器',
               ['游戏','Lab','Mod 加载器','光影引擎','测试组合','后端','低 uniform 配置','同档',
                '模拟器结果','观察与限制','ARM64 手机','Mod 等级','光影等级','任务号','GitHub','日志摘录'],
               [12,8,14,13,28,18,16,10,14,47,14,12,12,19,14,31],rows,0)
    w.active=0
    dest=ROOT/'compatibility-lab123.xlsx'
    w.save(dest)
    copy=load_workbook(dest)
    for name,values in old.items():
        assert list(copy[name].values)==values,name


def main(index,raw,proof):
    jobs=json.loads(index.read_text())
    assert len(jobs)==len({r['job'] for r in jobs})
    assert Counter(r['build'] for r in jobs)=={'121':18,'122':24,'123':18}
    runs=[collect(r,raw,proof) for r in jobs]
    expected={
        '121':'bee0e429da6af5c4a2a0318dffdeb8ba0b8a9658dd74716514b432ef3848c149',
        '122':'217a86c567ccdabac5d99c1ce338ece5d9005f6cf1390a480c8a24ec21869955',
        '123':'f76417dcd3d310a6aca998bba09d5326dde161453d58ecc198e22cc45993415c',
    }
    assert all(r['apk']==expected[r['build']] for r in runs)
    assert {r['seed'] for r in runs if r['seed']}=={
        'f892f0d7ae02ca1a4bc313b412452f26392e2b20bfd7ef2f24f575326883efe2'}
    content=json.dumps(runs,ensure_ascii=False,indent=2)+'\n'
    (proof/'render-results.json').write_text(content)
    (ROOT/'lab123-results.json').write_text(content)
    workbook(runs)
    render(proof,groups=GROUPS,intro='Lab 121–123 仅记录模拟器观察。ARM64 手机未实测，Mod 加载器和光影引擎均不升档。')
    print(Counter((r['build'],r['review']) for r in runs),sum(len(r['frames']) for r in runs))


if __name__=='__main__':
    main(*map(Path,sys.argv[1:]))
