"""Generate a conservative evidence ledger. Never feed this sheet into the installer."""
import argparse, json, pathlib, collections, datetime
import mods, shaders
from upstream import fetch

root = pathlib.Path(__file__).resolve().parent
baseline = json.loads((root/'baseline.json').read_text())
manifest_url = 'https://piston-meta.mojang.com/mc/game/version_manifest_v2.json'
notes = {
'Cleanroom':'只确认 1.12.2 发行。需独立适配 Java 25、安装器和原生库。',
'Fabric':'复用 Knot。按游戏版核对映射，26 系列不附加旧映射。',
'Forge':'旧版安装器、补丁流程和 Java 兼容性逐版待查。',
'Legacy Fabric':'使用独立 intermediary 映射。更早的非 Main 启动入口待适配。',
'LiteLoader':'官网安装器记录不保证旧下载地址仍然有效。',
'NeoForge':'需匹配 NeoForm 目标、安装处理器和模块路径。',
'NilLoader':'未确认逐游戏版本发行。Java Agent 不等于通用 Mod 加载器。',
'Ornithe':'只使用精确匹配的 Gen 1 客户端映射，排除服务端配置。',
'Quilt':'26 系列按具体配置核对。26.4 和 26.4.1 不列 0.30.2。',
'Rift':'1.13 有上游发行记录，LaunchWrapper 适配待做。',
'Risugami ModLoader':'未确认对应的可信历史发行文件、补丁方法和再分发权。',
'Angelica':'1.7.10 的依赖及渲染桥待核对，未加入自动安装。',
'Iris':'只自动提供通过平台和依赖检查的组合。暂停 1.17、1.18、1.18.1 Quilt 上的自动安装。',
'NeOculus':'仅 1.21.1 NeoForge 可选 1.8.7 和 Embeddium 1.0.15。已验导入，渲染待测。',
'Oculus':'已纠正 1.19 的 Rubidium 依赖。1.19.1 Forge 暂停自动安装。',
'OptiFine':'官方本地文件导入。须另查光影能力、Forge 混装和授权。',
'ShadersMod':'历史作者发布帖只能证明发行记录。旧链接和文件仍待验证。',
}
def collect():
    releases={r['id'] for r in json.loads(fetch(manifest_url))['versions'] if r['type']=='release'}
    found={**mods.collect(baseline,fetch),**shaders.collect(baseline,fetch)}
    result=[]
    for row in baseline:
        key=(row['mc'],row['loader'])
        proofs=found.get(key,[])
        for item in proofs:
            if not item['release'] or not item['source'].startswith('https://'):
                raise ValueError(key)
        result.append(dict(row, mojang=row['mc'] in releases, evidence=proofs))
    return result

def export(records,inventory,path):
    import openpyxl as xl
    from openpyxl.styles import Font,PatternFill,Alignment
    from openpyxl.utils import get_column_letter
    installs=json.loads((root/'install-39.23.json').read_text())
    book=xl.Workbook()
    totals=book.active
    totals.title='进度概览'
    totals.append(['类别','加载器','候选','上游有记录','待查','现有入口','本轮依赖实测','未解决问题与限制'])
    details=book.create_sheet('逐项核查')
    details.append(['游戏版本','类别','加载器','需求类型','原表','Mojang 正式版','本轮等级','发行记录示例','Cheems 内的选项','默认依赖安装与断网复检','实机','来源','备注','安装测试记录'])
    proof=book.create_sheet('上游证据')
    proof.append(['游戏版本','加载器','上游版本','平台','依赖记录','来源','说明'])
    count=collections.defaultdict(collections.Counter)
    for r in records:
        g,k,n=r['mc'],r['kind'],r['loader']
        witnesses=r['evidence']
        entry=inventory.get(g+'/'+n,{})
        ok=bool(entry.get('verified'))
        options=entry.get('routes',[])
        c=count[k,n]
        c['n']+=1;c['up']+=bool(witnesses);c['app']+=bool(options);c['check']+=ok
        for item in witnesses:
            proof.append([g,n,item['release'],item['platform'],' · '.join(item['dependencies']) or '未列出',item['source'],item['note']])
        level='L1' if witnesses else 'L0'
        why=('未列入当前 Mojang 正式版清单，未做别名映射。' if not r['mojang'] else '')+notes[n]
        install=installs.get(g+'/'+n)
        if install and install['release'] in options and witnesses:
            level='L2'
            why=install['platform']+' · '+install['release']+' · '+install['record']
        else:
            install=None
        details.append([g,k,n,r['category'],r['level'],'匹配' if r['mojang'] else '未匹配',level,
            witnesses[0]['release'] if witnesses else '待调查',' / '.join(options) if options else ('无' if entry else '未统计'),
            ('通过 · %s 个库'%entry['verified']) if ok else ('未通过' if entry.get('error') else '未测'),
            '待验证',witnesses[0]['source'] if witnesses else '',why,install['proof'] if install else ''])
    for (k,n),c in sorted(count.items()):
        totals.append([k,n,c['n'],c['up'],c['n']-c['up'],c['app'],c['check'],notes[n]])
    guide=book.create_sheet('核查口径')
    guide.append(['项目','核查范围与证据'])
    for item in [
        ('版本','Cheems 39.23 · 645b7e2 · 2026-12-26'),
        ('基线','原始明细 105 个游戏版本、17 种加载器、560 个组合。原始等级未改写。'),
        ('上游','L0 仍待调查，L1 有逐项发行记录。示例版本不代表默认安装版本。不匹配 Mojang 清单的版本单独标记。'),
        ('入口','有安装选项不代表安装成功。已有历史选项、独立导入和自动安装分开核对，未用候选表生成按钮。'),
        ('依赖实测','使用 Cheems 的 prepareLoader 安装默认加载器依赖，再阻断网络读取缓存。不等于完整游戏安装，未提升到 L2。'),
        ('L2 至 L4','1.12.2 Forge 14.23.5.2860 在模拟器上通过安装和进菜单，计 L2。L3 实机和 L4 稳定性均待验证。'),
        ('光影','光影包不是引擎。依赖字段记录上游声明，缺少声明不等于没有依赖。已有用户实例不删除。'),
        ('Mojang',manifest_url),
        ('构建','https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51975499542'),
        ('依赖安装和断网复检','https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51975671864'),
        ('签名及覆盖安装','https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51976728763'),
        ('触控客户端协议','https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51937833676'),
        ('布局及优化组件','https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51976665818'),
        ('1.21.1 离线存档测试','https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51975780383'),
        ('语言列表','https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/51975671801')]:
        guide.append(item)
    source_dir = root.parent / 'integration'
    repos=book.create_sheet('第三方仓库')
    repos.append(['上游','API 许可证标识','稳定标签快照','源码 HEAD 快照','仓库归档','来源'])
    for r in json.loads((source_dir/'repos.json').read_text()):
        repos.append([r['repo'],r['license'] or '需单独核查',r['release'] or '无稳定标签',r['sha'],'是' if r['archived'] else '否',r['source'] or 'https://github.com/'+r['repo']])
    components=book.create_sheet('优化及兼容组件')
    components.append(['项目','Modrinth 许可证标识','上游正式版示例','本轮范围','发行页','源码或项目页'])
    scope={
        'lithium':'可选 0.15.4，空白 1.21.1 Fabric，实机待验',
        'ferrite-core':'可选 7.0.3，空白 1.21.1 Fabric，实机待验',
        'embeddium':'1.21.1 NeoForge 光影依赖 1.0.15',
        'neoculus':'1.21.1 NeoForge 可选 1.8.7，导入测试已过',
        'sodium':'部分 Iris 组合的依赖，未加入一键优化',
        'architectury-api':'按现有前置组件清单筛选',
        'touchcontroller':'集成代理 0.0.9，游戏侧 0.3.2 为 alpha，未内置',
        'connector':'跨加载器待验证，未自动转换',
        'forgified-fabric-api':'跨加载器待验证，未自动添加',
    }
    for r in json.loads((source_dir/'projects.json').read_text()):
        components.append([r['project'],r['license'] or '待查',r['latest'] or '无正式版记录',scope.get(r['slug'],'仅调研，未加入一键优化'),r['url'],r['upstream'] or r['url']])
    guide.append(['许可说明','列出调研对象及元数据。实际打包范围见构建检查和随包许可。上游示例不表示可安装或已打包。'])
    for ws,widths in [(repos,[38,28,32,48,12,52]),(components,[30,33,35,46,47,48]),(totals,[12,26,10,17,10,14,19,65]),(details,[15,12,26,15,10,19,14,38,47,27,13,45,63,44]),(proof,[15,25,40,20,65,45,62]),(guide,[20,104])]:
        ws.freeze_panes='C2' if ws!=guide else 'A2'
        ws.auto_filter.ref=ws.dimensions
        ws.sheet_view.showGridLines=False
        for i,w in enumerate(widths,1):ws.column_dimensions[get_column_letter(i)].width=w
        for i,row in enumerate(ws.rows,1):
            ws.row_dimensions[i].height=32 if i==1 else (106 if ws==proof else 56)
            for cell in row:
                link=isinstance(cell.value,str) and cell.value.startswith('https://')
                if link:cell.hyperlink=cell.value
                if cell.data_type=='f':cell.data_type='s'
                cell.font=Font(name='Microsoft YaHei',size=10,bold=i==1,color='FFFFFF' if i==1 else ('146B9A' if link else '173D35'))
                color='176952' if i==1 else ('ECF5F1' if i%2==0 else 'FFFFFF')
                if cell.value in ('L0','未通过','未匹配'):color='FFEDCC'
                if cell.value in ('L1','L2'):color='C8EBDD'
                cell.fill=PatternFill('solid',fgColor=color)
                cell.alignment=Alignment(vertical='center',wrap_text=True)
    book.save(path)
    print({k:sum(c[k] for c in count.values()) for k in ['n','up','app','check']})
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--refresh',action='store_true')
    p.add_argument('--inventory',type=pathlib.Path)
    p.add_argument('--xlsx')
    args=p.parse_args()
    data=root/'evidence.json'
    if args.refresh:
        results=collect()
        data.write_text(json.dumps(results,ensure_ascii=False,indent=1)+'\n')
    if args.xlsx:
        export(json.loads(data.read_text()),json.loads(args.inventory.read_text()) if args.inventory else {},args.xlsx)
