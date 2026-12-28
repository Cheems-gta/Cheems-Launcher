"""Adapt the fixed, disposable Forge UI test to the three ModLauncher profiles."""
import json
from pathlib import Path
import sys

game=sys.argv[1]
if game not in ('1.13.2','1.16.5','1.18.2'):
    raise ValueError(game)
version=json.loads(Path('audit/loader_matrix/inventory-39.25.json').read_text())[game+'/Forge']['routes'][0]


def replace(filename, old, new):
    path=Path('device/host')/filename
    source=path.read_text()
    if old not in source:
        raise ValueError(old)
    path.write_text(source.replace(old,new))


ui='independent-test.py'
local='local-singleplayer.py'
replace(ui,'游戏下载 (933)','游戏下载 (')
replace(ui,'wait_ui("26.4")','wait_ui("搜索版本号")')
replace(ui,'xml = wait_ui("Mod 加载器")','xml = wait_ui("加载器")')
replace(ui,'assert "光影加载器" in xml and "BSL" not in xml',
        'assert "光影" in xml and "Mod" in xml and "BSL" not in xml')
replace(ui,'"pickforge12":"Forge 14.23.5.2860"',f'"pickforge12":"Forge {version}"')
replace(ui,'if mode in ("pickforge12","picklite12"): version="1.12.2"',
        f'if mode == "pickforge12": version="{game}"')
replace('independent-test.sh','if [[ "$MODE" == pickforge12 || "$MODE" == picklite12 ]]; then version=1.12.2; fi',
        f'if [[ "$MODE" == pickforge12 ]]; then version={game}; fi')
# Modern FML emits different load events. Require the requested build in logs,
# an active renderer, no extra mods, a visible menu and the normal exit path.
replace(local,'wait_for(pid, "Forge Mod Loader has successfully loaded", 240)\n        time.sleep(12)',
        '''wait_for(pid, "Created:", 300)
        time.sleep(30)
        capture("renderer")''')
replace(local,'        proof = adb("cat",log).lower()', '''        proof = adb("cat",log).lower()
        if mode == "pickforge12":
            proof += adb("cat",instance+"/logs/debug.log").lower()
            assert ui["selection"].split()[-1] in proof, "Missing selected Forge revision"
            assert "failed to start minecraft" not in proof
            assert "error computing listener list" not in proof, "Forge listener registration failed"
            assert "failed to complete lifecycle event" not in proof, "FML lifecycle failure"''')
replace(ui,'[606,534]', '[606,534,570,624,576,510]')
