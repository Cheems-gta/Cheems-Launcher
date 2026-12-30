"""Point the pinned lab fixture at the current Iris picker, never a user instance."""
import json
from pathlib import Path
import runpy
import sys

game = sys.argv[1]
assert game in ('1.17','1.19','1.19.1','1.19.3','1.20','1.20.1','1.21','1.16.5', '1.18.2', '1.21.1', '1.17.1', '1.18', '1.18.1', '1.19.2', '1.19.4')
sys.argv = ['audit/forge_modern_emulator.py', game, '--qa', '--iris']
fixture = runpy.run_path(sys.argv[0])
replace = fixture['replace']
ui = fixture['ui']
local = fixture['local']
replace(ui, 'if mode=="pickrender": version="1.21.1"', f'if mode=="pickrender": version="{game}"')
replace('independent-test.sh', 'if [[ "$MODE" == pickrender ]]; then version=1.21.1; fi',
        f'if [[ "$MODE" == pickrender ]]; then version={game}; fi')
replace(ui, '''            assert click("光影加载器")
            wait_ui("可单独安装光影加载器")
            assert click("Iris")''','''            assert click("光影")
            wait_ui("Iris")
            assert click("Iris")''')
items = json.loads(Path('cheems_ui/assets/forge/shaders.json').read_text())[game+'-fabric']
names = sorted(item['file']['filename'] for item in items)
replace(ui, '            print("Verified installed Iris files",jars,flush=True)',
        f'''            assert sorted(jars.splitlines())=={names!r}
            print("Verified installed Iris files",jars.splitlines(),flush=True)''')
replace(local, '        proof=adb("cat",log)\n        assert "CheemsTest.zip"',
        '''        proof=adb("cat",log)
        print("Renderer trace",adb("logcat","-d","-s","CheemsRenderer:I")[-950:],flush=True)
        assert "shader program linking failed" not in proof.lower()
        assert "CheemsTest.zip"''')

if game in ('1.21.1','1.21','1.20.1'):
    # Wait for actual game controls. A server join does not mean terrain is ready.
    replace(local,'    time.sleep(16)\n    capture(f"joined-{n}")',
            '    time.sleep(16)\n    wait_ui("疾跑",160)\n    capture(f"joined-{n}")')
