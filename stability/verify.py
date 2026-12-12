"""Reject a shell-only build or a runtime built for the wrong ABI."""
import json
from sys import argv
from zipfile import ZipFile

with ZipFile(argv[1]) as apk:
    for java in (8, 17, 21, 25):
        for part in ("universal", f"bin-{argv[2]}"):
            path = f"assets/app_runtime/java/jre{java}/{part}.tar.xz"
            assert apk.getinfo(path).file_size > 0, path
    dex = b"".join(apk.read(p) for p in apk.namelist() if p.endswith(".dex"))
    for component in ("CheemsActivity", "GameBootstrap", "CheemsGameWindow", "GameMenu",
                      "DefaultLauncher", "FCLauncher", "NativeCrashTrace", "GameExitReport"):
        assert f"/{component};".encode() in dex, component
    layout = json.loads(apk.read("assets/controllers/cheems-touch-mobile-mod.json"))
    sprint = [button for group in layout["viewGroups"] for button in group["viewData"]["buttonList"]
              if button["text"] == "疾跑"]
    assert len(sprint) == 1
    events = sprint[0]["event"]
    assert events["pressEvent"]["outputKeycodes"] == [29] and not events["pressEvent"]["autoKeep"]
    assert not events["clickEvent"]["outputKeycodes"] and not events["clickEvent"]["autoKeep"]
    assert apk.testzip() is None
