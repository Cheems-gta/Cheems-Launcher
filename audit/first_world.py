from pathlib import Path
p=Path('device/host/local-singleplayer.py')
s=p.read_text()
key='            ui["local_login"]()'
assert s.count(key)==1
p.write_text(s.replace(key,key+'''
            if mode=="local":
                wait_ui("选择版本")
                assert click("选择版本")
                wait_ui("已安装 (")
                assert click("1.21.1")
                wait_ui("1.21.1 · 已安装")
                capture("offline-selected")'''))
