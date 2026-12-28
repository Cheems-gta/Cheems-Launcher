"""Export the frozen 39.25 audit. Never use the workbook to populate the app."""
import math
import sys
import unicodedata
from collections import Counter, defaultdict
from openpyxl import Workbook, load_workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

from test_delta_3925 import read, rows
from review import notes

RUN = 'https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/'
GAMES = read('mojang-39.25')
FILES = {g+'/Forge': p for g,p in read('forge-39.25').items()}
FILES.update(read('other-39.25'))
EARLY = read('forge-archives-39.25')
HIST = read('historical-39.25')
LITE = read('lite-39.25')
CHECK = read('verification-39.25')
ANDROID = read('emulator-39.25')
PROOF = read('route-proof-39.25')
PENDING = read('forge-pending-39.25')
LISTENERS = read('listener-39.25')['results']


def listener(record):
    return next((lib.split(':')[2] for lib in record['libraries'] if lib.startswith('net.jodah:typetools:')),None)

LIMITS = {
    **notes,
    'Forge':'补 5 个版本。待查旧式 ZIP、不同的安装处理器和 Java 25 入口。',
    'Oculus':'新增两组引擎与 Rubidium。1.19.1 指定的依赖只声明 1.19.2。',
    'NeoForge':'26 系列已验官方安装器和 NeoForm，待验证 Java 25、处理器及模块路径。',
    'Ornithe':'早期 Gen 1 的原版配置和映射需配套。未用 1.5.1 代替 1.5。',
    'Angelica':'已验 FML 核心插件，待测 GTNH Lib、UniMixins 及安卓渲染桥。',
    'NeOculus':'1.21.1 可选 NeOculus 与 Embeddium，渲染仍待测。',
    'Rift':'LaunchWrapper 与 Mixin 快照，旧配置含 HTTP 依赖，发行方未给出文件摘要。',
    'Cleanroom':'安装器明确要求 Java 25，待适配 Foundation 入口和原生库。',
    'LiteLoader':'HMCL 有对应条目。本轮 5 个早期版本的上游文件地址均返回 HTTP 500。',
}


def issue(r):
    g, n = r['mc'], r['loader']
    if not r['mojang']:
        return 'Mojang 正式版清单未精确匹配此 ID。保留候选，不代用相近版本。'
    if not r['evidence']:
        return LIMITS[n] if n in ('NilLoader','Risugami ModLoader') else '未核实对应游戏版本的上游发行。'
    if r['before']:
        return '保留本地文件导入。' if n=='OptiFine' else '保留旧入口，未复测游戏运行。'
    if r['after']:
        if n=='Oculus':
            return '已验引擎与 Rubidium、FML 下限、导入去重和冲突回滚。渲染待测。'
        return '已验下载与缓存。此行的安装和启动针对默认构建。其余版本见构建表。尚需真机和存档回归。'
    if n=='Forge':
        if g in EARLY:
            return '标准安装器摘要 404。另核对了官方旧式 ZIP，不含现代安装配置。'
        dep = listener(PENDING[g])
        if dep and LISTENERS[dep]['outcome']=='unknown':
            return 'TypeTools '+dep+' 的 Java 21 监听器探针失败。需适配事件注册并验证安装和启动。'
        if g.startswith('26.'):
            return '原版要求 Java 25，需适配安装处理器、模块和启动参数。'
        return ('待验证 LaunchWrapper、FML 入口和历史依赖。'
                if 'launchwrapper' in FILES[r['key']]['main'] else '待验证处理器产物摘要、模块路径与 JVM 启动。')
    return LIMITS[n]


def probe(r):
    g,n,key = r['mc'],r['loader'],r['key']
    if n=='Forge' and g in EARLY:
        d=EARLY[g]
        return ['已验 '+d['url'].split('-')[-1], '旧式 ZIP，未见 install_profile.json', d['sha1'], d['index']]
    if key in FILES:
        d=FILES[key]
        return ['映射摘要匹配' if 'header' in d else '安装器目标与摘要匹配',
                d.get('main') or d['header'],d['sha1'],d['url']]
    if key in HIST:
        d=HIST[key]
        return ['已核对 JAR 内声明' if d['publisherDigest'] else '内置配置匹配，缺官方摘要',
                d.get('main') or ' · '.join(d['plugins']),d['sha256'],d['url']]
    if n=='LiteLoader' and g in LITE:
        d=LITE[g]
        return ['HMCL 记录匹配，文件 '+d['error'], d['tweak']+' · '+' · '.join(d['libraries']),'未取得',d['index']]
    item=r['evidence'][0]
    return ['两份 JAR 与 FML 下限匹配' if n=='Oculus' and r['after'] else '上游记录已核',
            item['note'],'见光影依赖' if r['after'] else '未核实',item['source']]


def width(s):
    return sum(2 if unicodedata.east_asian_width(c) in 'WFA' else 1 for c in str(s))


def table(book,name,headers,widths,data,freeze=2,color='175E53'):
    sheet=book.create_sheet(name)
    sheet.sheet_view.showGridLines=False
    sheet.sheet_view.zoomScale=85
    sheet.sheet_properties.pageSetUpPr.fitToPage=True
    sheet.sheet_properties.tabColor=color
    sheet.page_setup.orientation='landscape'
    sheet.page_setup.fitToWidth, sheet.page_setup.fitToHeight=1,0
    sheet.print_title_rows='1:1'
    sheet.freeze_panes=get_column_letter(freeze+1)+'2'
    for j,w in enumerate(widths,1):
        sheet.column_dimensions[get_column_letter(j)].width=w
    for i,record in enumerate([headers,*data],1):
        assert len(record)==len(widths), (name,record)
        lines=1
        for j,val in enumerate(record,1):
            cell=sheet.cell(i,j,val)
            fg,bg=('FFFFFF',color) if i==1 else ('203B3B','F0F6F4' if i%2==0 else 'FFFFFF')
            if isinstance(val,str) and val.startswith('https://'):
                cell.hyperlink=val
                cell.value='打开来源 ↗'
                fg='12689C'
            if i>1 and val in ('新增','通过','L1','L2','匹配','模拟器安装通过','断网进主菜单'):
                fg,bg='125841','CDECDD'
            if i>1 and val in ('待补','待调查','L0','未匹配','启动失败','类型识别失败'):
                fg,bg='864B1C','FFEDD7'
            cell.font=Font(name='Microsoft YaHei',size=10,color=fg,bold=i==1 or j==1)
            cell.fill=PatternFill('solid',fgColor=bg)
            cell.alignment=Alignment(wrap_text=True,vertical='center',horizontal='left',indent=1)
            lines=max(lines,sum(max(1,math.ceil(width(s)/(widths[j-1]-4))) for s in str(cell.value).splitlines()))
        sheet.row_dimensions[i].height=min(340,max(36 if i==1 else 28,19*lines+12))
    sheet.auto_filter.ref=sheet.dimensions


def export(path):
    book=Workbook()
    book.remove(book.active)
    book.properties.title='Cheems Launcher · 39.25 加载器差异'
    book.properties.creator='Cheems Launcher'
    full,gap,sources,games,probes,tests=[],[],[],[],[],[]
    groups=defaultdict(Counter)
    for r in rows():
        g,k,n,key=r['mc'],r['kind'],r['loader'],r['key']
        up,before,after=r['evidence'],r['before'],r['after']
        state='保留' if before else '新增' if after else '待补' if up else '待调查'
        c=groups[k,n]
        c['全部']+=1
        c[state]+=1
        c['上游']+=bool(up)
        release=up[0]['release'] if up else '待调查'
        java=GAMES.get(g,{}).get('java') or ('未声明' if g in GAMES else '未匹配')
        check=ANDROID['results'].get(key,{}) if n=='Forge' else ANDROID.get('shaders',{}).get(key,{})
        if check and n=='Forge':
            assert check['revision']==after[0]
        install=check.get('install','未测')
        launch=check.get('launch','未测')
        grade=check.get('grade','L1' if up else 'L0')
        route=' / '.join(after) or '无'
        note=check.get('note',issue(r))
        full.append([g,n,state,k,r['category'],r['level'],grade,release,java,' / '.join(before) or '无',
                     route,install,launch,'未实测','未验证',note])
        if not before and up:
            result=probe(r)
            probes.append([g,n,release,*result])
            gap.append([g,n,state,release,java,route,result[0],install,launch,note,up[0]['source']])
        for item in up:
            sources.append([g,n,item['release'],item['platform'],item['source'],
                            ' · '.join(item['dependencies']) or '未列出',item['note']])
    for g in dict.fromkeys(r[0] for r in full):
        entry=GAMES.get(g,{})
        games.append([g,'匹配' if entry else '未匹配',entry.get('java') or '未声明',
                      entry.get('main','—'),entry.get('sha1','—'),entry.get('url','—')])
    overview=[
        ['范围','39.25 稳定版 966d328 与运行代码 69f7f72 对比。未调整更新模块或发布新 APK。'],
        ['统计口径','105 个游戏版本，210 条版本分类，17 种加载器，461 条目标候选和 99 条额外调查。每个游戏版本和加载器组合只计一次。'],
        ['入口变化','280 条保留，新增 5 条 Forge 和 2 条 Oculus，合计 287 条。入口包含需要用户提供文件的导入选项。'],
        ['缺口复核','382 条有上游记录，原有 102 条缺入口。开发分支仍有 95 条待补，另有 178 条未找到精确发行证据。'],
        ['验证等级','L0 待调查，L1 有上游发行记录，L2 完成安装，L3 安卓实体机运行，L4 稳定性验证。模拟器结果单列，下载依赖不计 L2。'],
        ['模拟器','Android 37 x86_64，先准备原版文件，在应用内安装加载器后断网启动。Forge 总表只列未加第三方 Mod 的默认构建。备用构建及附加组件单独列出。'],
        ['原版 Java','来自 Mojang 元数据。104 个游戏精确匹配。1.5 未精确匹配，1.6.1、1.6.2、1.6.4 缺 Java 声明。桌面处理器探针使用 OpenJDK 21.0.13。'],
        ['上游与依赖','发行示例及开发分支默认版本分列。未列出不表示没有依赖。40 位文件摘要为 SHA-1，64 位为 SHA-256。Rift 仅记录本地摘要。'],
        ['Forge','8 个构建实际下载和缓存复检通过。6 个处理器配置通过中断恢复测试，另 2 个为旧版直接加载。'],
        ['光影','Oculus 与 Rubidium 的桌面导入、重复检测和冲突回滚均通过。模拟器安装与启动单列。未安装光影包，渲染待测。'],
        ['首次构建',RUN+str(CHECK['reviewRun'])],
        ['初次模拟器测试',RUN+'52111205765'],
        ['旧日志接口复测',RUN+'52112743750'],
        ['旧版注册接口复测',RUN+str(ANDROID['run'])],
        ['ModLauncher 模拟器',RUN+'52301755128'],
        ['1.13.2 监听器复测',RUN+'52305082160'],
        ['备用 Forge 和 Oculus',RUN+'52305323568'],
        ['游戏内 Mods 列表',RUN+'52307879102'],
        ['1.16.5 独立复核',RUN+'52309236915'],
        ['原表 SHA-256',CHECK['spreadsheetSha256']],
        ['稳定版入口导出',RUN+str(PROOF['stable']['run'])],
        ['稳定版清单 SHA-256',PROOF['stable']['sha256']],
        ['开发版入口导出',RUN+str(PROOF['candidate']['run'])],
        ['开发版清单 SHA-256',PROOF['candidate']['sha256']],
    ]
    table(book,'阅读说明',['项目','Cheems Launcher   /   加载器核查   ·   2026-12-28'],[33,112],overview,1)
    summary=[[n,k,c['全部'],c['上游'],c['待调查'],c['保留'],c['新增'],c['保留']+c['新增'],c['待补'],LIMITS[n]]
             for (k,n),c in sorted(groups.items())]
    table(book,'17 种加载器',['加载器','分类','候选','上游','待查','原入口','新增','现入口','待补','限制与后续核验'],[26,12,11,11,11,12,11,12,11,64],summary)
    table(book,'102 条原缺口',['游戏版本','加载器','进度','上游样例','原版 Java','当前入口','文件复核','应用内安装','游戏启动','待解决问题','依据'],[15,22,12,33,17,38,32,23,24,56,18],gap,2,'95541E')
    table(book,'560 条差异',['游戏版本','加载器','进度','分类','需求范围','原表','本轮','上游样例','原版 Java','稳定版入口','开发版入口','应用内安装','游戏启动','L3 实机','L4 稳定','问题与限制'],[15,25,12,11,15,11,11,34,17,36,36,25,27,14,14,58],full)
    for r in CHECK['forge']:
        test=ANDROID['results'].get(r['game']+'/Forge',{})
        if test.get('revision')!=r['revision']:
            test=ANDROID.get('alternate',{}).get(r['game']+'/Forge',{})
            assert not test or test['revision']==r['revision']
        tests.append([r['game'],r['revision'],r['files'],'通过',r.get('processors','无'),
                      '通过' if r.get('cacheHit') else '不适用',test.get('install','未测'),test.get('launch','未测'),
                      '\n'.join(r.get('outputSha1',[])) or '旧版 universal',r['bootStop'],test.get('mods','—'),RUN+str(test['run'])+'/job/'+str(test['job']) if test else '未测'])
    table(book,'8 个 Forge 构建',['游戏版本','构建','文件数','下载及断网','处理器数','中断恢复','模拟器安装','游戏启动','处理产物 SHA-1','Linux 无图形探针停止位置','模拟器附加组件','任务记录'],[15,28,13,18,16,16,25,25,50,45,36,18],tests,2,'355F80')
    shaders=[[r['mc'],r['mod'],r['file'],r['fmlMinimum'],r['bytes'],r['sha512'],
              'https://api.modrinth.com/v2/version/'+r['id'],'待实测'] for r in read('oculus-39.25')]
    table(book,'光影依赖',['游戏版本','组件','已核对文件','FML 下限','字节数','已核对 SHA-512','版本来源','渲染'],[15,18,38,16,16,60,18,15],shaders,2,'355F80')
    table(book,'缺口证据',['游戏版本','加载器','上游构建','核验结果','入口类、映射或限制','文件摘要','核验地址'],[15,23,29,33,59,54,18],probes,2,'355F80')
    table(book,'原版 Java',['游戏版本','官方清单','原版 Java','原版入口类','元数据 SHA-1','版本来源'],[15,17,17,46,51,18],games,1,'355F80')
    table(book,'上游证据',['游戏版本','加载器','发行记录','平台','核验来源','上游依赖摘录','核验依据与限制'],[15,25,38,22,18,70,60],sources,2,'355F80')
    runs=[]
    for group,records in [('早期故障',ANDROID['history']),('默认',ANDROID['results'].values()),('备用',ANDROID.get('alternate',{}).values()),('其他轮次',ANDROID.get('rechecks',[]))]:
        for check in records:
            if 'screenshot' not in check:
                continue
            runs.append([group,check['revision'],check['mods'],check['install'],check['launch'],
                         check.get('failure','—'),check['commit'][:7],RUN+str(check['run'])+'/job/'+str(check['job']),
                         '\n'.join([check['screenshot'],*check.get('additionalScreenshots',{})]),'\n'.join([check['screenshotSha256'],*check.get('additionalScreenshots',{}).values()]),check['sha256']])
    table(book,'模拟器证据',['轮次','Forge 构建','附加组件','安装','启动','错误摘要','提交','任务记录','证据包截图','截图 SHA-256','原始证据 ZIP SHA-256'],
          [13,27,32,23,22,52,14,18,34,44,44],runs,2,'355F80')
    pending=[]
    for game,record in PENDING.items():
        dep=listener(record)
        status={'resolved':'类型识别通过','unknown':'类型识别失败'}.get(LISTENERS[dep]['outcome']) if dep else '未列 TypeTools'
        pending.append([game,GAMES[game].get('java') or '未声明',record['main'],record.get('launchTarget') or record['tweak'],
                        len(record['libraries']),dep or '—',status,
                        ' → '.join(p.split(':')[1] for p in record.get('clientProcessors',[])) or '内置文件',
                        record.get('embedded') or '待执行安装处理器',record.get('expectedClientSha1') or record['embeddedSha256'],
                        record['installerSha256'],FILES[game+'/Forge']['url']])
    table(book,'35 份待适配安装器',['游戏版本','原版 Java','启动类','启动目标或 Tweaker','运行库数','TypeTools','Java 21 最小探针','客户端处理器顺序',
          '内置文件或进度','内置文件 SHA-256 或客户端预期 SHA-1','安装器 SHA-256','上游安装器'],
          [15,16,50,54,14,16,22,57,56,48,48,18],pending,2,'95541E')
    book.save(path)
    saved=load_workbook(path,read_only=True)
    for name,num in zip(saved.sheetnames[1:],[17,102,560,8,4,102,105,428,len(runs),35],strict=True):
        assert saved[name].max_row==num+1,name
    assert Counter(row[2] for row in saved['560 条差异'].values if row[2]!='进度')=={
        '保留':280,'新增':7,'待补':95,'待调查':178}
    saved.close()


if __name__=='__main__':
    export(sys.argv[1])
