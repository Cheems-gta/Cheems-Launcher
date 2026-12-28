"""Rebuild the comparison workbook with the supplied shader requirements workbook."""
import collections
import hashlib
import json
import re
import sys
from pathlib import Path
import openpyxl as xl
from openpyxl.styles import Font, PatternFill, Alignment
from openpyxl.utils import get_column_letter

D=Path('audit/loader_matrix')
LIB=Path('cheems_ui/lib')
ASSETS=Path('cheems_ui/assets/forge')
def read(f):
    return json.loads(f.read_text())

old=read(D/'inventory-39.25-stable.json')
prev=read(D/'inventory-39.25.json')
current=read(D/'inventory-picker.json')
upstream=read(D/'evidence.json')
series=read(D/'series-processors.json')
checks=read(D/'picker-checks.json')
source=Path(sys.argv[1])
assert hashlib.sha256(source.read_bytes()).hexdigest()=='c51fdaa93dcc38d8911e346a3926fb75457b96e5f192792009e654a27670637b'
book=xl.load_workbook(source,read_only=True,data_only=True)
req=list(book['候选明细'].values)[7:]
pins=list(book['安装配方'].values)[7:]
evidence=list(book['发行证据'].values)[7:]
assert (len(req),len(pins),len(evidence))==(178,128,142)
def key(row):
    return row['mc']+'/'+row['loader']

assert {r[1]+'/'+r[2] for r in req}=={key(r) for r in upstream if r['kind']=='光影'}
assert set(old)==set(prev)==set(current)==set(map(key,upstream))
assert len(current)==560 and len(set(r['mc'] for r in upstream))==105
assert {x[1] for x in list(book['版本总表'].values)[10:]}==set(r['mc'] for r in upstream)
out=xl.Workbook()
out.remove(out.active)

def table(name,heads,widths,records,freeze='C2'):
    s=out.create_sheet(name)
    s.freeze_panes=freeze
    s.sheet_view.showGridLines=False
    for i,w in enumerate(widths,1):
        s.column_dimensions[get_column_letter(i)].width=w
    for i,line in enumerate([heads,*records],1):
        assert len(line)==len(heads)
        s.append(line)
        for c in s[i]:
            v=str(c.value)
            bg='164E48' if i==1 else ('E6F5EC' if v.startswith(('新增','通过','已验证','L2')) else 'FFF2D9' if v.startswith(('待查','未通过','缺少','已过滤')) else ('F0F6F7' if i%2==0 else 'FFFFFF'))
            c.font=Font(name='Microsoft YaHei',size=10,bold=i==1,color='FFFFFF' if i==1 else '173C39')
            c.fill=PatternFill('solid',fgColor=bg)
            c.alignment=Alignment(vertical='center',wrap_text=True)
            if v.startswith('https://'):
                c.hyperlink=v
        s.row_dimensions[i].height=30 if i==1 else min(240,max(34,17*max((len(str(c))*1.65//w)+1 for c,w in zip(line,widths))))
    s.auto_filter.ref=s.dimensions

def route(d,k):
    return ' / '.join(d[k]['routes']) or '—'

def delta(k):
    if not current[k]['routes']:
        return '缺少入口' if any(key(r)==k and r['evidence'] for r in upstream) else '待查发行'
    if not prev[k]['routes']:
        return '新增入口'
    return '入口调整' if prev[k]!=current[k] else '保留'

def note(k):
    if k=='1.17.1/Forge':
        return '4 个构建的产物摘要不符，未开放'
    if k=='1.12.2/OptiFine':
        return '独立 G5 补丁已核对。2860 与官网 2847 不同'
    if k.endswith('/OptiFine'):
        return '仅支持精确文件和列出的平台，需用户提供 JAR' if current[k]['routes'] else '缺少已核实安装配方'
    if k.endswith('/ShadersMod'):
        return '历史来源和依赖需复核'
    if k.endswith('/Angelica'):
        return '依赖和安卓运行待核实'
    if k=='1.19.1/Oculus':
        return '所选依赖发行不匹配'
    return '详见测试记录' if current[k]['routes'] else '未接入或缺少可靠证据'

def checked(k):
    return [i for i in checks if k in i['keys']]

def level(k):
    if any(i['installed'] for i in checked(k)):
        return 'L2'
    return 'L1' if next(r for r in upstream if key(r)==k)['evidence'] else 'L0'

def launch(k):
    return ' / '.join(dict.fromkeys(i['launch'] for i in checked(k))) or '未复测'

def count(d):
    return sum(bool(r['routes']) for r in d.values())

print('routes',count(old),count(prev),count(current),'diff',collections.Counter(delta(k) for k in current))
base=[r for r in upstream if r['evidence'] and not old[key(r)]['routes']]
assert len(base)==102
summary=[]
for label in dict.fromkeys(r['loader'] for r in upstream):
    a=[r for r in upstream if r['loader']==label]
    summary.append([label,a[0]['kind'],len(a),sum(bool(r['evidence']) for r in a),*[sum(bool(d[key(r)]['routes']) for r in a) for d in [old,prev,current]],sum(level(key(r))=='L2' for r in a),'未实测'])
table('17 种加载器',['项目','类别','候选','有发行证据','39.25 入口','上次入口','本次入口','本批模拟器安装','安卓真机'],[25,13,12,16,14,14,14,20,18],summary)
for title,rows in [('560 条差异',upstream),('原缺口 102 条',base)]:
    data=[]
    for r in rows:
        k=key(r)
        e=next(iter(r['evidence']),{})
        data.append([r['mc'],r['loader'],r['category'],level(k),e.get('release','—'),route(old,k),route(prev,k),route(current,k),delta(k),launch(k),'未实测',note(k),e.get('source','')])
    table(title,['游戏','加载器','类型','本批等级','上游示例','39.25 稳定','上次开发版','本次入口与构建','变化','模拟器启动','安卓真机','备注','来源'],[13,22,14,11,26,24,24,29,15,20,13,32,46],data)
table('附件 178 条光影',['游戏','引擎','原表等级','原表状态','本次入口','变化','说明','安卓真机'],[13,18,14,23,28,14,44,13],[[r[1],r[2],r[5],r[6],route(current,k),delta(k),note(k),'未实测'] for r in req for k in [r[1]+'/'+r[2]]])
recipes=read(ASSETS/'shaders.json')
neo=read(ASSETS/'neoculus.json')
of=re.findall(r"'(OptiFine_([0-9.]+)_[^']+.jar)': 'Forge ([^']+)'",(LIB/'optifine.dart').read_text())
standalone=dict(re.findall(r"'([0-9.]+)': \('([^']+)'",(LIB/'shader_pins.dart').read_text()))
assert len(standalone)==25
actual={}
for g,name in standalone.items():
    actual[g,'OptiFine','独立实例',name]='独立实例'
for name,g,build in of:
    if build in current[g+'/Forge']['routes']:
        actual[g,'OptiFine','forge',name]='Forge '+build
for catalog in (recipes,neo):
    for group,v in catalog.items():
        g,platform=group.split('-')
        name='NeOculus' if catalog is neo else 'Iris' if any(f['project_id']=='YL57xq9U' for f in v) else 'Oculus'
        if platform not in current[g+'/'+name]['routes']:
            continue
        f=next(i for i in v if i['project_id'] in ('YL57xq9U','GchcoXML','ndV543Q3'))
        actual[g,name,platform,f['file']['filename']]=' / '.join(x['file']['filename'] for x in v if x!=f) or '已内嵌'
data=[]
orig=set()
for r in pins:
    t=(r[1],r[2],r[3],r[6])
    orig.add(t)
    data.append([*t,r[7],actual.get(t,'—'),'通过筛选' if t in actual else '已过滤','未实测'])
for t in actual.keys()-orig:
    data.append([*t,'—',actual[t],'新增','未实测'])
print('recipes',len(actual),collections.Counter(r[-2] for r in data))
table('光影配方对照',['游戏','引擎','平台','文件','附件依赖或版本','本次依赖或版本','入口','安卓真机'],[13,16,17,44,42,39,15,13],sorted(data))
table('Forge 处理器',['构建','上游安装器 SHA256','预期客户端 SHA1','实际 SHA1','处理器和缓存','手机'],[28,54,39,39,21,13],[[x['build'],x['installerSha256'],x['expectedClientSha1'],x['actualClientSha1'],'通过' if x['cacheRetest'] else '未通过，已拦截','未实测'] for x in series.values()])
table('模拟器测试',['游戏','版本与组合','安装','启动','退出','测试提交','证据','真机'],[13,40,16,27,18,13,52,16],[[x['game'],x['recipe'],'通过' if x['installed'] else '未确认',x['launch'],x['exit'],x['commit'],'https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/'+str(x['run'])+'/job/'+str(x['job']),'未实测'] for x in checks])
out.save(D/'picker-matrix.xlsx')
