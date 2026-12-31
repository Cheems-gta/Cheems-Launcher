"""Build Lab 129–132 comparisons. Usage: lab132_report.py RAW PROOF or --verify PROOF.
No compatibility grades are assigned. The mechanical gate does not judge visual quality.
"""
from collections import Counter
from pathlib import Path
import json
import re
import sys

from openpyxl import load_workbook
from lab128_report import read, collect, gallery
from render_evidence import verify, world_pair
from report_render import make_table, ROOT
from third_party import FAILURE_WORDS

PINS = read(ROOT/'third-party-pins.json')


def check(case, root, *, rechecking_raw=False):
    log = (root/case['log']).read_text()
    assert log.startswith(case['url']) and case['url'].endswith('/job/'+str(case['job']))
    assert not case['loaderGrade'] and not case['shaderGrade']
    assert case['group'].startswith(case['build'])
    if case['build'] == '129':
        assert case['apk'] == 'ed777cb3a1fcbf70c2698dc6049daed34cc4948698edcfa33461e545cbf35105'
    else:
        assert case['apk'] == (root/f"logs/build-{case['build']}/sha256.txt").read_text().split()[0]
    if not case.get('artifact'):
        assert case['ci'] != 'success' and not case['frames']
        return False
    if not rechecking_raw:  # collect() already calls verify() on every extracted frame.
        verify(root, case)
    mode = case['group'][3:]
    assert mode in ('geometry', 'final', 'mini2', 'makeup')
    pin = PINS.get(mode)
    hashes = re.findall(r'Persisted world NBT ([a-f0-9]{64})', log)
    pids = re.findall(r'^Original game PID (\d+)', log, re.M)
    if (case['ci'] != 'success' or len(hashes) < 3 or hashes[0] != hashes[1]
            or len(set(pids)) != 2 or not case['reopen'] or not case['saved']):
        return False
    if not all(s in log for s in ('Passed Android check', 'Runtime loader log verified',
                                  'Reopened and resaved shader world after restart',
                                  'Author pack capture complete' if pin else 'Frame checks passed')):
        return False
    normalized = log.lower()
    if any(s in normalized for s in FAILURE_WORDS):
        return False
    if any(s in log for s in ('Fatal signal','Shader compilation failed','Shader program linking failed',
                              'Failed to create shader rendering pipeline','Program link log for sodium:',
                              'GL_OUT_OF_MEMORY','GL_INVALID_OPERATION','disabling shaders')):
        return False
    for s in ('Observed Builder joined the game','Saved ordinary world'):
        if log.count(s) < 2:
            return False
    if pin:
        if f"Verified author pack {case['game']} {pin['id']} " not in log:
            return False
    elif ('Using shaderpack: CheemsTest.zip' not in log
          or log.count('Shader check world entered, shader final pass confirmed') < 2
          or (mode == 'geometry') != ('Verified geometry shader fixture' in log)):
        return False
    for n in (1, 2):
        if f'Clean return to Cheems {n}' not in log:
            return False
        if pin and f"Verified active archive {n} {pin['filename']} {pin['sha512']}" not in log:
            return False
        views = {Path(k).name:v for k,v in case['frames'].items() if k.endswith(f'-{n}.png')}
        if not world_pair(views, require_marker=not pin):
            return False
        if any(f'{s}-{n}.png' not in views for s in ('initial','behind','front','inventory','restored','pause','saved','quit')):
            return False
    return True


def report(raw, root):
    notes = read(root/'review.json')
    cases = []
    for job in read(root/'index.json'):
        if 'game' not in job:
            continue
        key = str(job['job'])
        build, mode = job['group'][:3], job['group'][3:]
        entry = dict(job,build=build,stage='reopen')
        if job['artifact']:
            r = collect(entry,raw,root,notes)
        else:
            forge = job['mode']=='pickforge12'
            log = 'logs/'+key+'.txt'
            digest = re.search(r'([a-f0-9]{64})  output/',(root/log).read_text())
            r = dict(entry,frames={},log=log,loader='Forge' if forge else 'Fabric',
                     shader='Oculus' if forge else 'Iris',driver='未确认',loaderGrade='',shaderGrade='',
                     apk=digest[1] if digest else '',saved=False,reopen=False,
                     review=notes[key][0],result=notes[key][1],entity='未确认')
        r['condition'] = PINS[mode]['filename'] if mode in PINS else {'geometry':'地形实体测试','final':'最终通道测试'}[mode]
        r['pair'] = [world_pair({k:v for k,v in r['frames'].items() if k.endswith(f'-{n}.png')},
                                require_marker=mode not in PINS) for n in (1,2)]
        r['gate'] = check(r,root,rechecking_raw=True)
        cases.append(r)
    cases.sort(key=lambda r:(-int(r['build']),r['group'],r['game']))
    (root/'render-results.json').write_text(json.dumps(cases,indent=2,ensure_ascii=False)+'\n')
    gallery(cases,root)
    html = root.parent/'Cheems-Worlds.html'
    html.write_text(html.read_text().replace('绿色滤色与双色标记来自测试光影。通过仅指两次世界画面和保存复查，实体证据单列。所有兼容等级冻结。',
        '双色标记只用于专用测试光影。MakeUp 和 Miniature 使用原版压缩包。两次进世界不代表效果完整。全部兼容等级冻结。'))
    book = load_workbook(ROOT/'compatibility-lab129.xlsx')
    prior = {s.title:list(s.values) for s in book}
    keys = {r[:2] for r in prior['560 条差异'][1:]}
    assert len(keys)==560 and len({a for a,b in keys})==105 and len({b for a,b in keys})==17
    assert len(prior['178 条光影']) == 179
    rows = []
    for r in cases:
        assert all((r['game'],k) in keys for k in (r['loader'],r['shader']))
        rows.append([r['game'],r['build'],r['loader'],r['shader'],r['condition'],r['driver'],
                     r['review'],r['result'],r['entity'],'满足' if r['gate'] else '未满足',
                     r['ci'],str(r['job']),r['url']])
    make_table(book,'Lab 129–132 模拟器',
               ['游戏','Lab','Mod 加载器','引擎','光影包或对照','后端','画面复核','现象及阻塞点','人物证据',
                '两轮证据门槛','CI','日志编号','GitHub'],
               [11,8,13,11,25,18,16,55,23,14,11,19,13],rows,0)
    make_table(book,'本轮说明',
               ['项目','复核标准'],[22,94],[
               ['隔离范围','Android API 37 · x86_64 模拟器 · 1280 × 720 · 外层 SwiftShader。ARM64 手机未实测。保留原表与所有历史等级。'],
               ['两轮证据门槛','两个游戏进程进入同一存档，初次退出与重进前的 NBT 摘要一致，二次存档并退出。两轮地形采样、视角差异和日志均需符合要求。不能据此判定画面正确。'],
               ['画面复核','文件名代表自动采集时刻，可能滞后。人物、地形、天空、水面、明暗和阴影须看原图，未覆盖的项目均待验证。'],
               ['第三方光影','MakeUp 9.0a 与 Miniature 2.19 逐个核对上游发行信息和安装包摘要。回退原版、编译失败或静默停用均不能算作光影生效。'],
               ['专用测试','双色标记和绿色滤色只用于测试包。对照通过不能外推到第三方包，同版本不同测试可生成不同世界。'],
               ['CI 与验收','旧 CI 有漏报。由新增脚本复查历史日志，保留原任务结论和原图。光影与 Mod 加载器分别追踪，本轮未做独立 Mod 验收。'],
               ['历史页','后续工作表沿用此前记录。当前结果以 Lab 129–132 模拟器页为准。请按日志编号在附件中查找对应截图和日志。']
               ],1)
    book.active=0
    out=root.parent/'Cheems-Compatibility.xlsx'
    book.save(out)
    copy=load_workbook(out)
    for name,values in prior.items():
        assert list(copy[name].values)==values,name
    return cases


if __name__ == '__main__':
    raw,root=map(Path,sys.argv[1:])
    cases=read(root/'render-results.json') if str(raw)=='--verify' else report(raw,root)
    submitted={r['job'] for r in read(root/'index.json') if 'game' in r}
    assert Counter(r['group'] for r in cases) == {
        '129makeup':7, '130final':5, '130geometry':6, '130mini2':3, '130makeup':3,
        '131final':7, '131geometry':3, '131mini2':7, '131makeup':3,
        '132final':1, '132geometry':1, '132makeup':1,
    }
    assert len({(c['group'],c['game']) for c in cases}) == len(cases)
    assert submitted=={r['job'] for r in cases} and len(submitted)==len(cases)
    for case in cases:
        assert check(case,root)==case['gate']
        assert case['review']!='通过' or case['gate']
    print(Counter((c['group'],c['gate']) for c in cases),sum(len(r['frames']) for r in cases))
