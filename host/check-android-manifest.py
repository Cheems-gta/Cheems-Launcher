"""Check both the source manifest and apkanalyzer's decoded release manifest."""
import sys
from xml.etree import ElementTree

android = "{http://schemas.android.com/apk/res/android}"
for path in sys.argv[1:]:
    root = ElementTree.parse(path).getroot()
    app = root.find("application")
    assert app is not None, f"{path}: missing application"
    assert app.get(android + "allowNativeHeapPointerTagging") == "false", (
        f"{path}: Android 11+ can abort this ARM64 JVM on truncated heap pointer tags"
    )
    game, = (activity for activity in app.findall("activity")
             if activity.get(android + "name") == "win.cheems.independent.GameActivity")
    assert game.get(android + "process") == ":game", f"{path}: missing isolated game process"
    assert game.get(android + "exported") == "false", f"{path}: game activity exposed"
    print(f"{path}: native heap pointer tagging opt-out and private :game process verified")
