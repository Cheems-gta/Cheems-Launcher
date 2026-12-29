"""Rebuild the L1–L4 workbook from checked-in evidence. Does not install anything."""
from collections import Counter, defaultdict
from pathlib import Path
import json
from openpyxl import Workbook, load_workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / 'audit/loader_matrix'
BASE = 'https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/'


def read(stem):
    return json.loads((D/(stem+'.json')).read_text())


def job(record):
    return BASE + str(record['run']) + '/job/' + str(record['job'])


def table(name, header, widths, records):
    page = book.create_sheet(name)
    page.sheet_view.showGridLines = False
    page.freeze_panes = 'C2'
    page.sheet_properties.pageSetUpPr.fitToPage = True
    page.sheet_properties.tabColor = '18715A'
    for col, width in enumerate(widths, 1):
        page.column_dimensions[get_column_letter(col)].width = width
    for i, row in enumerate([header, *records], 1):
        assert len(row) == len(header) == len(widths), name
        page.append(row)
        lines = 1
        for col, cell in enumerate(page[i]):
            value = str(cell.value or '')
            header_cell = i == 1
            if value.startswith('https://'):
                cell.hyperlink = value
                cell.value = '查看证据'
                value = cell.value
            lines = max(lines, 1 + sum(2 if ord(x)>127 else 1 for x in value)//(widths[col]-3))
            color = '14483D' if header_cell else ('F0F6F4' if i%2 == 0 else 'FFFFFF')
            if value in ('L4','L3','通过'):
                color = 'BEEBD6'
            elif value.startswith(('失败','未开放','异常','未通过')):
                color = 'FFE4D3'
            cell.fill = PatternFill('solid', fgColor=color)
            cell.font = Font(name='Microsoft YaHei', size=10, bold=header_cell,
                             color='FFFFFF' if header_cell else ('126DAD' if cell.hyperlink else '183D34'))
            cell.alignment = Alignment(wrap_text=True, vertical='center')
        page.row_dimensions[i].height = min(260, max(32, 17*lines+5))
    page.auto_filter.ref = page.dimensions


def route(src, key):
    return ' / '.join(src[key]['routes']) or '—'


def grade(key):
    return max(levels[key], default='未分级')


def record(key, level, scope, result, link=''):
    assert inventory[key]['routes'] and level in ('L1','L2','L3','L4')
    levels[key].append(level)
    evidence[key].append((level, scope, result, link))


book = Workbook()
book.remove(book.active)
inventory = read('inventory-lab')
prior = read('inventory-picker')
stable = read('inventory-39.25-stable')
candidates = read('evidence')
assert set(inventory) == set(stable) == set(prior) == {x['mc']+'/'+x['loader'] for x in candidates}
assert len(inventory)==560 and len({x['mc'] for x in candidates})==105
levels = defaultdict(list)
evidence = defaultdict(list)
for key, rec in inventory.items():
    if rec['routes']:
        record(key, 'L1', 'Flutter 目录', '识别到安装入口')
legacy = read('emulator-39.25')
for group in ['results','alternate','shaders']:
    for key, rec in legacy[group].items():
        assert rec['install']=='模拟器安装通过' and rec['launch']=='断网进主菜单'
        run = legacy['alternate'][key.split('/')[0]+'/Forge'] if group=='shaders' else rec
        record(key,'L3','历史模拟器 '+run['commit'][:7],run['revision']+' · '+rec['mods'],job(run))
for rec in read('picker-checks'):
    assert rec['installed'] and rec['exit']=='通过' and 'title.png' in rec['screenshots']
    for key in rec['keys']:
        record(key,'L3','历史模拟器 '+rec['commit'],rec['recipe']+' · '+rec['launch'],job(rec))

client_tests = read('processor-lab')
pins = read('forge-117-comparison')
for key, item in pins.items():
    assert 'cache reuse '+key+'\n' in (D/'forge-117-clean.txt').read_text()
    for file in ('forge-117-repair.txt','forge-117-reference.txt'):
        assert any(r.startswith(key+' ') for r in (D/file).read_text().splitlines())
    client_tests[key] = dict(cache=True,actual=[item['stableSha256']],expected=[item['stableSha256']])
processed = []
for profile, rec in client_tests.items():
    plan = json.loads((ROOT/'cheems_ui/assets/forge'/f'{profile}.json').read_text())
    game = plan['game']
    rev = plan['installer'].split('/')[-2].removeprefix(game+'-')
    assert rev in inventory[game+'/Forge']['routes']
    passed = rec['cache'] and rec['actual']==rec['expected'] and not rec.get('missing')
    if passed:
        record(game+'/Forge','L2','Java 21 安装处理器',rev+' · 下载校验、安装和缓存通过')
    processed.append([game,rev,len(plan['files']), '通过' if passed else '未通过',
                      ' / '.join(rec.get('actual') or []), ' / '.join(rec.get('expected') or []),
                      '稳定排序和损坏缓存复测通过' if profile in pins else rec.get('error','')])

lab = read('android-lab')
# The mutable CI input may already target a later build.
target_apk = next(r['apkSha256'] for r in lab if r['commit']=='7f62b2b')
assert target_apk in (D/'apk-lab.txt').read_text()
assert all(r['apkSha256']==target_apk for r in lab if r['commit']!='33eb254')
tested = defaultdict(list)
for rec in lab:
    level = 'L1'
    if rec['installed']:
        level = 'L2'
    if rec['started']:
        assert rec['installed'] and 'title.png' in rec['screenshots']
        level = 'L3'
    if rec['effect']:
        assert rec['world'] and rec['started'] and 'joined-1.png' in rec['screenshots']
        left,right = rec['pixels']
        assert min(left[0],left[2],right[1],right[2])>220 and max(left[1],right[0])<40
        assert rec['pixelsFromPng'] and rec['markerConfirmed']
        # A successful synthetic marker alone does not rule out missing terrain.
        if rec['visualReview']=='通过':
            level = 'L4'
    for loader in rec['loaders']:
        key = rec['game']+'/'+loader
        record(key,level,'本批模拟器 '+rec['commit'],rec['recipe']+' · '+rec['result'],job(rec))
        if rec['apkSha256']==target_apk:
            tested[key].append(level+' '+rec['result'])

detail, gaps, shaders, by_loader = [], [], [], defaultdict(list)
for row in candidates:
    game,label = row['mc'],row['loader']
    key = game+'/'+label
    by_loader[label].append(key)
    exists = bool(row['evidence'])
    before, after = route(prior,key),route(inventory,key)
    change = '保留' if before==after else '新增入口' if before=='—' else '入口调整'
    if after=='—':
        change = '未开放，缺安装流程' if exists else '未确认精确发行'
    reason = ' / '.join(tested[key]) or ('本批未在 Android 复测' if after!='—' else change)
    if key=='1.19.1/Oculus':
        reason='所需依赖的发行版本不匹配'
    if key=='1.12.2/OptiFine':
        reason='仅独立导入。已接入 Forge 2860 与官方要求的 2847 不同'
    best = max(reversed(evidence[key]),key=lambda x:x[0],default=('', '', '', ''))
    item=[game,label,row['category'],grade(key),best[1],route(stable,key),before,after,change,reason,
          '未实测', row['evidence'][0]['source'] if exists else '',best[3]]
    detail.append(item)
    if exists and not stable[key]['routes']:
        gaps.append(item)
    if row['kind']=='光影':
        shaders.append(item)
assert len(gaps)==102 and len(shaders)==178 and len(by_loader)==17
counts=Counter(map(grade,inventory))
print(counts, len(processed),'processor checks')
table('验收说明',['项目','统计','口径'],[24,18,90],[
    ['识别入口',sum(bool(v['routes']) for v in inventory.values()),'按游戏版本和加载器去重，只统计目录中真实可选的入口。'],
    ['L1',counts['L1'],'已识别。仅有上游发行证据、没有安装入口的组合不分级。'],
    ['L2',counts['L2'],'完成下载与安装。单独校验资源文件不升级，Java 处理器和 Android 结果分别列出。'],
    ['L3',counts['L3'],'Android 模拟器实际进入游戏主菜单。历史与本批的测试提交分开记录。'],
    ['L4',counts['L4'],'进入世界并验证效果。出现地形异常时单列光影标记结果，暂不升级。'],
    ['未分级',counts['未分级'],'未接入或发行待核实。'],
    ['统计范围','105 版本','每条候选取已验证的最高等级，不推及同一加载器的其他构建。原版不计入 560 条。'],
    ['分级说明','保守计数','加入世界日志只表示游戏已接收玩家。最终 APK 1.21.1 Iris 两色标记通过，地形显示异常，保留 L3。'],
    ['实体手机','待验收','本批模拟器均为 API 37 x86_64。未验证 ARM64 实体设备、全部第三方光影包或长时间稳定性。']])
table('17 种加载器',['加载器','候选','未分级','L1','L2','L3','L4','本批模拟器测试组合'],[24,12,14,12,12,12,12,25],
      [[label,len(keys),*[sum(grade(k)==g for k in keys) for g in ('未分级','L1','L2','L3','L4')],sum(bool(tested[k]) for k in keys)] for label,keys in by_loader.items()])
for name, rows in [('560 条差异',detail),('原缺口 102 条',gaps),('178 条光影',shaders)]:
    table(name,['游戏','项目','范围','最高等级','证据环境','39.25 基线','上次交付','本次入口','变化','本批 Android 结果或限制','实体手机','上游','运行记录'],
          [14,22,15,14,25,30,30,32,24,54,14,16,16],rows)
table('模拟器逐项',['游戏','选择','测试脚本','APK 摘要前缀','安装','主菜单','加入世界日志','世界画面','光影标记','画面复核','左右像素','保存','退出','结果或原因','任务'],
      [14,44,14,19,12,12,16,14,14,19,36,12,12,55,16],
      [[r['game'],r['recipe'],r['commit'],r['apkSha256'][:12],*[('通过' if r[k] else '不适用' if k=='effect' and len(r['loaders'])<2 else '未确认') for k in ['installed','started','joinLogged','world','effect']],r['visualReview'],str(r.get('pixels') or '—'),
        *[('通过' if r[k] else '未确认') for k in ['saved','exit']],r['result'],job(r)] for r in lab])
table('分级证据',['游戏','项目','等级','环境','验证内容','链接'],[14,21,10,30,58,18],
      [[*k.split('/'),*r] for k,events in evidence.items() for r in events if r[0]!='L1'])
table('安装处理器',['游戏','Forge','文件数','安装与缓存','实际摘要','固定摘要','说明'],[15,18,12,15,50,50,48],processed)
table('光影及依赖校验',['版本 ID','文件','字节','已校验 SHA512'],[18,57,18,74],[[x['version'],x['file'],x['bytes'],x['sha512']] for x in read('engine-archives-lab')])
previous=load_workbook(D/'picker-matrix.xlsx',read_only=True)
recipes=list(previous['光影配方对照'].values)
assert {tuple(x[:2]) for x in list(previous['附件 178 条光影'].values)[1:]} == {tuple(x[:2]) for x in shaders}
assert len(recipes)==136 and all(k.endswith('/Forge') for k in inventory if inventory[k]!=prior[k])
table('光影配方对照',recipes[0],[13,20,16,46,46,46,18,16],recipes[1:])
book.save(D/'compatibility-lab.xlsx')
