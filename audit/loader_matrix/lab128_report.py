"""Report only the verified CI visits. No changes to historical compatibility grades.

Inputs: directory containing <job>.zip, evidence folder containing index.json,
review.json, archives.json, logs/<job>.txt. Use --verify EVIDENCE to recheck
original frames and claims after unpacking the delivered evidence.
"""
from collections import Counter
from hashlib import sha256
from html import escape
from pathlib import Path
import json
import re
import sys
import zipfile

from openpyxl import load_workbook
from render_gallery import HEADER, frame
from render_evidence import sample, verify, world_pair
from report_render import ROOT, make_table


def read(path):
    return json.loads(path.read_text())


def checks(case, root):
    log=(root/case['log']).read_text()
    assert log.startswith(case['url']) and case['url'].endswith('/job/'+str(case['job']))
    verify(root,case)
    assert not case['loaderGrade'] and not case['shaderGrade']
    if case['review']!='通过':
        return
    assert case['ci']=='success' and case['shader']
    assert case['reopen'] and case['saved']
    assert log.count('Observed Builder joined the game')>=2
    assert log.count('Shader check world entered, shader final pass confirmed')>=2
    assert log.count('Saved ordinary world')>=2
    assert 'Clean return to Cheems 2' in log
    hashes=re.findall(r'Persisted world NBT ([0-9a-f]{64})',log)
    assert len(hashes)>=3 and hashes[0]==hashes[1]
    assert all(k in log for k in ('Using shaderpack: CheemsTest.zip','Reopened and resaved shader world after restart',
        'Frame checks passed','Runtime loader log verified','Passed Android check'))
    assert not any(k in log for k in ('Fatal signal','Shader compilation failed','Shader program linking failed',
        'Failed to create shader rendering pipeline','Program link log for sodium:'))
    for n in ('1','2'):
        frames={k:v for k,v in case['frames'].items() if k.endswith('-'+n+'.png')}
        assert world_pair(frames)
        for kind in ['initial','front','behind','restored','pause','saved','quit']:
            assert any(k.endswith('/'+kind+'-'+n+'.png') for k in frames)
        if '背包' in case['entity']:
            assert any(k.endswith('/inventory-'+n+'.png') for k in frames)
    if case['game'] in ('1.16.5','1.17'):
        assert log.count('Verified persisted NBT')>=2


def collect(r,raw,root,notes):
    job=str(r['job'])
    path='logs/'+job+'.txt'
    log=(root/path).read_text()
    archive=raw/(job+'.zip')
    assert sha256(archive.read_bytes()).hexdigest()==r['zipSha256']
    dest=root/'frames'/job
    dest.mkdir(parents=True,exist_ok=True)
    frames={}
    with zipfile.ZipFile(archive) as z:
        for name in z.namelist():
            label=Path(name).name
            if not re.fullmatch(r'(?:(?:initial|joined|look|behind|front|inventory|resumed|restored|pause-first|pause|saved|quit|loading)-[12]|after-failure|menu-1|after-onboarding-1|last|create-world|world-list|selected-world|title|restored-after-save)\.png',label):
                continue
            target=dest/label
            key=target.relative_to(root).as_posix()
            assert key not in frames
            data=z.read(name)
            if not data:
                continue
            target.write_bytes(data)
            frames[key]=sample(target)
    assert frames,job
    loader={'pickforge12':'Forge','pickrenderforge':'NeoForge','pickrender':'Fabric','pickvanilla':''}[r['mode']]
    shader={'Forge':'Oculus','Fabric':'Iris','NeoForge':'NeOculus','':''}[loader]
    if loader=='Forge' and r['game']=='1.17.1':
        shader=''
    driver=re.search(r'backend=(\w+)',log)
    if 'OSMesa softpipe' in log:
        driver='OSMesa Softpipe'
    elif driver:
        driver=driver[1]
    elif 'OpenGL Renderer: softpipe' in log:
        driver='Softpipe'
    elif 'MobileGlues 2.0.1)' in log:
        driver='MG201'
    else:
        driver='未确认'
    if r['group'].endswith('geometry') and r['mode']=='pickrender':
        assert 'Verified geometry shader fixture' in log,job
    review,detail,*entity=notes[job]
    pair=[world_pair({k:v for k,v in frames.items() if k.endswith(f'-{i}.png')},bool(shader)) for i in (1,2)]
    condition='地形实体程序' if 'Verified geometry shader fixture' in log else '区块参数对照' if 'Verified chunk control' in log else 'Forge 预缓存' if 'Verified Forge render cache' in log else '常规'
    result=dict(r,log=path,frames=frames,apk=re.search(r'([a-f0-9]{64})  output/',log)[1],
                loader=loader,shader=shader,loaderGrade='',shaderGrade='',driver=driver,
                condition=condition,pair=pair,review=review,result=detail,entity=entity[0] if entity else '未独立确认',
                reopen='Reopened and resaved shader world after restart' in log,saved='Saved ordinary world' in log)
    result=json.loads(json.dumps(result))
    checks(result,root)
    return result


def workbook(cases,root):
    w=load_workbook(ROOT/'compatibility-lab123.xlsx')
    prior={s.title:list(s.values) for s in w}
    keys={r[:2] for r in prior['560 条差异'][1:]}
    assert len(keys)==560 and len({a for a,b in keys})==105 and len({b for a,b in keys})==17
    rows=[]
    for r in cases:
        assert all((r['game'],k) in keys for k in (r['loader'],r['shader']) if k)
        rows.append([r['game'],r['build'],r['loader'] or '原版',r['shader'] or '无',r['condition'],r['driver'],
                     r['review'],r['result'],r['entity'],r['ci'],
                     *['满足' if ok else '缺证据' for ok in r['pair']],
                     '有保存日志' if r['saved'] else '未确认',
                     '已重进并再保存' if r['reopen'] else '未确认','未实测','不变','不变',str(r['job']),r['url'],r['log']])
    make_table(w,'安卓模拟器逐次记录',
        ['游戏','Lab','Mod 加载器','光影引擎','条件','渲染路径','画面与存读档','观察与限制','实体检查','CI',
         '首进双视角','重进双视角','保存','重启后复查','ARM64','Mod 等级','光影等级','任务号','GitHub','日志摘录'],
        [12,8,15,14,17,19,16,53,26,11,13,13,16,17,13,12,12,19,14,30],rows,0)
    data=read(root/'archives.json')
    assert len(data['routes'])==87 and len(data['files'])==98
    items=[]
    for row in prior['178 条光影'][1:]:
        game,engine=row[:2]
        routes=[s for s in data['routes'] if (s['game'],s['engine'])==(game,engine)]
        files={key:data['files'][key] for s in routes for key in s['files']}
        tested=[r for r in cases if (r['game'],r['shader'])==(game,engine)]
        state='\n'.join(f"{r['build']} {r['loader']} {r['condition']} · {r['review']}" for r in tested)
        if not state:
            if engine=='OptiFine' and row[7]!='—': state='本地文件入口，未执行游戏验证'
            elif files: state='仅校验文件，未运行'
            else: state='本轮未验证 · '+str(row[9] or '待核查')
        items.append([game,engine,row[2],row[7],state,'\n'.join(r['name'] for r in files.values()),
                      str(sum(f['ok'] for f in files.values()))+'/'+str(len(files)) if files else '—',
                      row[-1],'不变','未实测'])
    assert len(items)==178
    make_table(w,'178 条光影复核',['游戏','引擎','范围','历史入口','本轮覆盖与限制','核验归档','文件通过','历史等级','本轮等级','ARM64'],
               [12,14,13,27,42,63,13,13,13,14],items,1)
    recipes=[]
    for s in data['routes']:
        recipes.append([s['game'],s['loader'],s['engine'],'\n'.join(data['files'][key]['name'] for key in s['files']),
                        '全部核验' if all(data['files'][key]['ok'] for key in s['files']) else '未通过',
                        '、'.join(s['issues']) or '未发现清单冲突'])
    make_table(w,'87 条文件配方',['版本','Mod 加载器','引擎','文件名','文件检查','元数据限制'],
               [12,17,16,64,16,44],recipes,2)
    make_table(w,'Lab 124–129 说明',['项目','范围','结论与限制'],[23,45,84],[
        ['设备','Android API 37 · x86_64 模拟器','ARM64 手机未实测。原表及 560 条兼容记录原值全部保留。'],
        ['通过','两次地形、测试光影、冷启动重进与再次保存','仅指本次模拟器测试。实体单列，Mod 与光影等级不变。'],
        ['光影标记','CheemsTest.zip 的绿色滤色和双色标记','色块不足以证明地形正常。两次均核对不同视角、纹理和存档。'],
        ['实体','世界玩家和背包模型','文件名不保证视角切换成功。没有覆盖所有生物、光影包和 GPU。'],
        ['文件与运行','87 条配方，98 份不同文件','完整性检查不等于安装成功。Forge 预缓存与普通在线安装分别记录。'],
        ['历史页','从 Lab 121–123 模拟器 开始','旧表内的本轮和前次字段以原交付时间为准。'],
        *[[f'Lab {b}',f'{len(rs)} 次记录','，'.join(k+' '+str(n) for k,n in Counter(r['review'] for r in rs).items()) or '无游戏任务，联网回归未过']
          for b in ['124','125','126','127','128','129'] for rs in [[r for r in cases if r['build']==b]]]
    ],0)
    for s in list(w)[:4]:
        for row in list(s.rows)[1:]:
            s.row_dimensions[row[0].row].height=max(68,19*(1+max(str(c.value).count('\n') for c in row)))
    for row in list(w['178 条光影复核'].rows)[1:]:
        w['178 条光影复核'].row_dimensions[row[0].row].height=max(
            86,24*(1+max(str(c.value).count('\n') for c in row)))
    w.active=0
    out=root.parent/'Cheems-Compatibility.xlsx'
    w.save(out)
    copy=load_workbook(out)
    for name,values in prior.items():
        assert list(copy[name].values)==values,name


def gallery(cases,root,*,latest=False):
    if latest:
        cases=[r for r in cases if r['build']=='129']
        assert len(cases)==10
    out=[HEADER.rsplit('<p>',1)[0]+'<p>绿色滤色与双色标记来自测试光影。通过仅指两次世界画面和保存复查，实体证据单列。所有兼容等级冻结。</p><nav>']
    if latest:
        out[0]=out[0].replace('<h1>世界画面复核</h1>','<h1>Lab 129 · 世界画面复核</h1>')
    groups=list(dict.fromkeys(['1.21.1','1.16.5','1.17.1','1.18','1.18.1']+[r['game'] for r in cases]))
    for g in groups:
        out.append(f'<a href="#mc{g}">{g}</a>')
    out.append('</nav></header>')
    for g in groups:
        out.append(f'<h2 id="mc{g}">Minecraft {g}</h2>')
        for r in cases:
            if r['game']!=g: continue
            ok=' ok' if r['review']=='通过' else ''
            label=' · '.join([r['loader'] or '原版',r['shader'] or '无光影',r['driver'],r['condition']])
            out.append(f'<section><h3>Lab {r["build"]} · {escape(label)} <span class="tag{ok}">{escape(r["review"])}</span></h3>')
            out.append(f'<p>{escape(r["result"]+" · "+r["entity"])}</p>')
            for n,title in [('1','首次进入'),('2','重启后再进入')]:
                a=frame(root,r,['joined-'+n,'look-'+n])
                b=frame(root,r,['front-'+n,'look-'+n] if r['stage']=='reopen' else ['look-'+n])
                if a or b:
                    out.append(f'<h4>{title}</h4><div class="pair">{a}{b}</div>')
                    if latest:
                        side=frame(root,r,['behind-'+n])
                        player=frame(root,r,['inventory-'+n])
                        out.append(f'<details><summary>查看背面视角和背包人物</summary><div class="pair">{side}{player}</div></details>')
            if r['ci']=='failure' and not r['saved']:
                out.append(frame(root,r,['after-failure','last']))
            log=escape((root/r['log']).read_text())
            out.append(f'<details><summary>日志摘录 · {r["job"]}</summary><pre>{log}</pre></details></section>')
    target='Cheems-Lab-129-Worlds.html' if latest else 'Cheems-Worlds.html'
    (root.parent/target).write_text('\n'.join(out)+'</main></html>')


if __name__=='__main__':
    raw,root=map(Path,sys.argv[1:])
    if str(raw)=='--verify':
        cases=read(root/'render-results.json')
        for r in cases:
            checks(r,root)
    else:
        notes=read(root/'review.json')
        cases=[collect(r,raw,root,notes) for r in read(root/'index.json') if 'game' in r]
        cases.sort(key=lambda r:(-int(r['build']),r['job']))
        (root/'render-results.json').write_text(json.dumps(cases,ensure_ascii=False,indent=2)+'\n')
        workbook(cases,root)
        gallery(cases,root)
        if any(r['build']=='129' for r in cases):
            gallery(cases,root,latest=True)
    assert cases and len(cases)==len({r['job'] for r in cases})
    assert {r['job'] for r in cases}=={r['job'] for r in read(root/'index.json') if 'game' in r}
    for b in ('128','129'):
        if any(r['build']==b for r in cases):
            digest=(root/f'logs/build-{b}/sha256.txt').read_text().split()[0]
            assert all(r['apk']==digest for r in cases if r['build']==b)
    for build in {r['build'] for r in cases}:
        assert len({r['apk'] for r in cases if r['build']==build})==1
    print(Counter((r['build'],r['review']) for r in cases),sum(len(r['frames']) for r in cases))
