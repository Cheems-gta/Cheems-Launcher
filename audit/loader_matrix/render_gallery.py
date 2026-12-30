"""Offline review of selected original, hash-checked PNGs, grouped by game."""
from base64 import b64encode
from collections import Counter
from hashlib import sha256
from html import escape
import json
from pathlib import Path
import sys

HEADER="""<!doctype html>
<html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Cheems Lab · 世界画面复核</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#f4f7f4;color:#173830;font:16px/1.6 system-ui,sans-serif}
main{max-width:1240px;margin:auto;padding:24px 4% 80px}header{border-bottom:1px solid #b5c9bf;padding-bottom:18px}
h1,h2,h3,p{margin:.5em 0}h1{line-height:1.25}h2{margin-top:2em}h3{font-size:1.1em}
section{background:white;padding:18px;border-radius:14px;margin:16px 0}
figure{margin:0}img{width:100%;display:block;border-radius:7px}figcaption,small{color:#47645d;font-size:14px}
.pair{display:grid;gap:10px;grid-template-columns:1fr 1fr;margin:12px 0}
a{color:#09664b;text-underline-offset:4px}nav{display:flex;gap:16px;flex-wrap:wrap}
.tag{background:#ffedd8;color:#823700;padding:4px 10px;font-size:.85em;border-radius:8px;white-space:nowrap}
.ok{background:#d9f4e6;color:#00573d}summary{cursor:pointer;color:#14684c}pre{font-size:13px;overflow:auto;background:#f2f6f4;padding:12px;white-space:pre-wrap;overflow-wrap:anywhere}
@media(max-width:720px){.pair{grid-template-columns:1fr}section{padding:12px}h1{font-size:1.6em}}
</style>
<main><header><small>CHEEMS LAUNCHER / ANDROID LAB</small><h1>世界画面复核</h1>
<p>Android API 37 · x86_64 模拟器 · 1280 × 720 · ARM64 手机未实测</p>
<p>先看有无地形，再核对测试光影的绿色滤色与双色标记。截图保留原始 PNG，文件名仅代表采集时点。失败时可能已回到启动器。测试光影的结果不代表其他光影包。</p>
<p>Mod 与光影分开计分。L2 代表安装，L3 代表进入主菜单，L4 还要求世界内实际生效。两次 ANGLE 环境中断单列，不算游戏失败。</p>"""


def frame(root, case, keys):
    for key in keys:
        name=f"frames/{case['job']}/{key}.png"
        if name in case['frames']:
            meta=case['frames'][name]
            content=(root/name).read_bytes()
            if sha256(content).hexdigest()!=meta['sha256']:
                raise ValueError(name)
            png=b64encode(content).decode('ascii')
            return (f'<figure><img alt="{key}" loading="lazy" width="1280" style="height:auto" '
                    f'src="data:image/png;base64,{png}">'
                    f'<figcaption>{key}.png · 纹理格 {meta["textured"]}/96 · '
                    f'双色标记{"可见" if meta["marker"] else "未检出"}</figcaption></figure>')
    return ''


def render(root, *, groups=None, intro=None):
    runs=json.loads((root/'render-results.json').read_text())
    groups=groups or ['1.21.1','1.18.2','1.16.5','1.17.1']
    assert set(groups)=={r['game'] for r in runs}
    header=HEADER if intro is None else HEADER.rsplit('<p>',1)[0]+'<p>'+escape(intro)+'</p>'
    out=[header,'<nav>']
    for game,count in Counter(r['game'] for r in runs).items():
        out.append(f'<a href="#mc{game}">{game} · {count} 组</a>')
    out.append('</nav></header>')
    for game in groups:
        out.append(f'<h2 id="mc{game}">Minecraft {game}</h2>')
        cases=[r for r in runs if r['game']==game]
        if game=='1.21.1':
            out.append('<p>“同档已核验”的各组在进入游戏前核对了同一份 level.dat。其余组使用各自的世界或在进入世界前中断。</p>')
        cases.sort(key=lambda r:(not bool(r['seed']),r['review']!='通过',-int(r['build'])))
        if intro:
            cases.sort(key=lambda r:-int(r['build']))
        for r in cases:
            ok=' ok' if r['review']=='通过' else ''
            title=f"Lab {r['build']} · {escape(r['label'])}"
            desc=' · '.join([f"{r['loader']} {r['loaderGrade']}" if r['loader'] else '原版',
                              f"{r['shader']} {r['shaderGrade']}" if r['shader'] else '未启用光影引擎',
                              '后端 '+r['driver']]+(['同档已核验'] if r['seed'] else []))
            out.append(f'<section><h3>{title} <span class="tag{ok}">{escape(r["review"])}</span></h3>')
            out.append(f'<small>{escape(desc)}</small><p>{escape(r["result"])}</p>')
            a=frame(root,r,['settled','joined-1','joined-2','title','downloaded'])
            b=frame(root,r,['ground','look-1','look-2','after-failure','last'])
            if a or b:
                out.append(f'<div class="pair">{a}{b}</div>')
            if r.get('stage') in ('tap','hold'):
                early=frame(root,r,['pause-first'])
                late=frame(root,r,['pause-1','pause-2'])
                if early and late:
                    out.append(f'<div>Esc 后首次采样及最终复查</div><div class="pair">{early}{late}</div>')
                saved=frame(root,r,['saved-1'])
                quit_frame=frame(root,r,['quit-1'])
                if saved and quit_frame:
                    out.append(f'<div>退出期间及返回启动器</div><div class="pair">{saved}{quit_frame}</div>')
            log=escape((root/r['log']).read_text())
            out.append(f'<details><summary>日志摘录 · {r["job"]}</summary><pre>{log}</pre></details></section>')
    (root/'Cheems-Worlds.html').write_text('\n'.join(out)+ '</main></html>')

if __name__=='__main__':
    render(Path(sys.argv[1]))
