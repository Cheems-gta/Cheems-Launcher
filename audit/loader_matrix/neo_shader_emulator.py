"""Drive the actual 1.21.1 NeoForge alternative on the pinned Lab fixture."""
from pathlib import Path
import json
import os
import runpy
import sys

assert os.environ['GAME']=='1.21.1' and os.environ['MODE']=='pickrenderforge'
sys.argv=['audit/forge_modern_emulator.py','1.21.1','--qa']
fixture=runpy.run_path(sys.argv[0])
replace=fixture['replace']
ui=fixture['ui']
local=fixture['local']
shell='independent-test.sh'
recipe=json.loads(Path('cheems_ui/assets/forge/neoculus.json').read_text())['1.21.1-neoforge']
expected=sorted(item['file']['filename'] for item in recipe)
assert len(expected)==2 and expected[1].startswith('neoculus-')
replace(ui,'if mode=="pickrenderforge": version="1.20.1"','if mode=="pickrenderforge": version="1.21.1"')
replace(ui,'"pickrenderforge":"Forge 47.4.0"','"pickrenderforge":"NeoForge 21.1.172"')
replace(shell,'if [[ "$MODE" == pickrenderforge ]]; then version=1.20.1; fi',
        'if [[ "$MODE" == pickrenderforge ]]; then version=1.21.1; fi')
replace(shell,'if [[ "$MODE" == pickrenderforge ]]; then loader=forge; fi',
        'if [[ "$MODE" == pickrenderforge ]]; then loader=neoforge; fi')
replace(shell,'if [[ "$loader" == forge ]]; then engine=oculus; fi','engine=oculus')
replace(ui,'''            assert click("光影加载器")
            xml=wait_ui("可单独安装光影加载器")
            assert "Oculus" in xml and "Iris" not in xml and "BSL" not in xml
            assert click("Oculus")''','''            assert click("光影")
            xml=wait_ui("NeOculus")
            assert "Iris" in xml and "BSL" not in xml
            assert click("NeOculus")''')
replace(ui,'            wait_ui("oculus-mc1.20.1")',f'''            wait_ui("{expected[1]}")''')
replace(ui,'            assert "oculus-mc1.20.1" in jars and "embeddium" in jars',
        f'''            assert sorted(jars.splitlines())=={expected!r},jars
            print("Verified NeOculus files",jars.splitlines(),flush=True)''')
replace(local,'        proof=adb("cat",log)\n        assert "CheemsTest.zip"',
        '''        proof=adb("cat",log)
        print("Renderer trace",adb("logcat","-d","-s","CheemsRenderer:I")[-950:],flush=True)
        assert "shader program linking failed" not in proof.lower()
        assert "CheemsTest.zip"''')
