"""Apply clean Forge fixture to the release candidate and exercise the language list."""
from pathlib import Path
setup = Path('audit/scenery-viewport.py').read_text().split('# Select through Flutter')[0]
exec(setup)
patch('local-singleplayer.py', '        print("Runtime loader log verified",ui["selection"],flush=True)', '''        print("Runtime loader log verified",ui["selection"],flush=True)
        from language_drag import exercise
        exercise(adb,tap,capture,instance,pid,ui["same_process"])''')
Path("device/host/language_drag.py").write_text(Path("audit/language_drag.py").read_text())
