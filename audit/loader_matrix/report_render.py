"""Append independently graded rendering runs to the frozen Lab 117 workbook."""
from pathlib import Path
import json
from collections import Counter,defaultdict
from openpyxl import load_workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

ROOT=Path(__file__).resolve().parent


def style(cell, header=False):
    cell.alignment=Alignment(wrap_text=True,vertical='center')
    cell.font=Font(name='Microsoft YaHei',size=10,bold=header,
                   color='FFFFFF' if header else '17483A')
    color='155541' if header else ('EBF5EF' if cell.row%2==0 else 'FFFFFF')
    if cell.value in ('失败','地形缺失','未通过'): color='FEE7D4'
    if cell.value in ('通过','L4'): color='B2ECCA'
    cell.fill=PatternFill('solid',fgColor=color)


def make_table(book,title,head,widths,rows,index):
    sheet=book.create_sheet(title,index)
    sheet.sheet_view.showGridLines=False
    sheet.freeze_panes='C2'
    for i,width in enumerate(widths,1):
        sheet.column_dimensions[get_column_letter(i)].width=width
    for i,row in enumerate([head,*rows],1):
        assert len(row)==len(head)==len(widths)
        sheet.append(row)
        for cell in sheet[i]:
            if str(cell.value).startswith('https://github.com/'):
                cell.hyperlink=cell.value
                cell.value='任务记录'
            style(cell,i==1)
        sheet.row_dimensions[i].height=34 if i==1 else 87
    sheet.auto_filter.ref=sheet.dimensions


def build():
    book=load_workbook(ROOT/'compatibility-lab.xlsx')
    cases=json.loads((ROOT/'render-results.json').read_text())
    matrix=book['560 条差异']
    keys={(r[0],r[1]):r[3] for r in list(matrix.values)[1:]}
    assert len(keys)==560 and len(set(g for g,_ in keys))==105
    assert len(set(k for _,k in keys))==17
    tested=defaultdict(list)
    kinds={(r['mc'],r['loader']):r['kind'] for r in json.loads((ROOT/'baseline.json').read_text())}
    assert keys.keys()==kinds.keys()
    results=[]
    for case in cases:
        for component,grade,kind in [('loader','loaderGrade','Mod'), ('shader','shaderGrade','光影')]:
            if not case[component]:
                assert case[grade]=='—'
                continue
            key=(case['game'],case[component])
            assert kinds[key].lower().startswith(kind.lower()), (key,kinds[key])
            value=case[grade]
            assert value in ('L1','L2','L3','L4','未确认')
            if value=='L4':
                assert component=='shader' and case['review']=='通过'
            tested[key].append((case['label'],value,case['job']))
        samples='\n'.join(f"{name.split('/')[-1]}  {r['textured']}/96" for name,r in case['frames'].items()
                         if name.endswith(('joined-2.png','joined-1.png','settled.png','ground.png')))
        results.append([case['game'],case['label'],case['build'],case['loader'] or '原版',
                        case['loaderGrade'],case['shader'] or '无',case['shaderGrade'],
                        case['driver'],case['review'],case['result'],samples,
                        '未实测',case['url']])
    for title,count in [('560 条差异',560),('原缺口 102 条',102),('178 条光影',178)]:
        sheet=book[title]
        assert sheet.max_row==count+1
        sheet['D1']='前次最高等级'
        sheet['J1']='前次结果或限制'
        for col,header,width in [(14,'本轮验证记录',60),(15,'累计最高',14)]:
            sheet.column_dimensions[get_column_letter(col)].width=width
            style(sheet.cell(1,col,header),True)
        for i in range(2,count+2):
            key=(sheet.cell(i,1).value,sheet.cell(i,2).value)
            entries=tested[key]
            detail='\n'.join(f'{name}  {grade}' for name,grade,_ in entries) or '本轮未复测'
            best=max([keys[key]]+[g for _,g,_ in entries if g.startswith('L')])
            style(sheet.cell(i,14,detail))
            style(sheet.cell(i,15,best))
            sheet.row_dimensions[i].height=max(sheet.row_dimensions[i].height or 0,18*(1+len(entries)))
        sheet.auto_filter.ref=sheet.dimensions
    counts=Counter(r[14] for r in list(matrix.values)[1:])
    make_table(book,'本轮说明',['项目','数量或平台','统计方法'],[26,24,90],[
        ['原候选',560,'105 个游戏版本、17 种加载器。未删失败记录。原工作表保留旧结果，差异表最后两列是本轮结果与累计最高。'],
        ['环境','API 37 x86_64','Google SwiftShader 模拟器，另测 ANGLE。ARM64 实体手机未实测。测试光影包不代表 BSL、Complementary 或其他包。'],
        ['模拟器测试',len(cases),'每行是一次任务。光影场景中加载器进入主菜单至多证明加载器 L3，不能把光影结果计入 Mod 实效。'],
        ['画面复核','人工 + 像素','统计固定区域 96 个网格中有纹理的格数，辅助发现大片纯色。L4 还需进世界、实际生效、可见地形、两帧复核及正常保存退出。'],
        *[[label,counts[label],note] for label,note in [('L1','能识别'),('L2','下载安装'),('L3','启动到游戏主菜单'),('L4','进世界并验证效果，限具体包和配置，见本轮逐项'),('未分级','缺少安装入口或发行证据')]]
    ],0)
    make_table(book,'本轮逐项',['游戏','测试组','包','Mod 加载器','Mod 等级','光影引擎','光影等级','后端','画面','结果与限制','纹理区域','实体手机','证据'],
               [14,25,11,18,13,15,13,17,17,58,33,14,15],results,1)
    for tab in ('验收说明','17 种加载器','模拟器逐项','分级证据'):
        book[tab].title='前次 '+tab
    book.active=0
    book.save(ROOT/'compatibility-render.xlsx')
    print(counts)


if __name__=='__main__':
    build()
