"""Cheems native Android appearance overlay; preserve the FCL game implementation."""
from pathlib import Path
from PIL import Image, ImageDraw
import subprocess
import sys
import random
import xml.etree.ElementTree as ET

root = Path(sys.argv[1])
pin = "fc3cfc5e98e663e806bb38ead11f358acb74a63a"
assert subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], text=True).strip() == pin
def change(path, before, after):
    p = root / path
    s = p.read_text(encoding="utf-8")
    if s.count(before) != 1:
        raise RuntimeError(f"Unexpected source: {path}: {before}")
    p.write_text(s.replace(before, after, 1), encoding="utf-8")
base = "FCL/src/main/"
gradle = "FCL/build.gradle.kts"
change(gradle, 'applicationId = "com.tungsten.fcl"', 'applicationId = "win.cheems.reverseui"')
change(gradle, '"com.tungsten.fcl.debug.provider"', '"win.cheems.reverseui.debug.provider"')
change(gradle, 'signingConfig = signingConfigs.getByName("FCLDebugKey")', 'signingConfig = signingConfigs.getByName("debug")')
change(gradle, 'versionName = "1.3.5.0"', 'versionName = "1.3.5.0-cheems-ui.1"')
change(base+"res/values/strings.xml", '<string name="app_name" translatable="false">Fold Craft Launcher</string>', '<string name="app_name" translatable="false">Cheems Launcher</string>')
# Separate shared storage from stock FCL; no edits to runtime or touch code.
path = base+"java/com/tungsten/fclauncher/utils/FCLPath.java"
for suffix in (".minecraft", "log", "control", "share"):
    change(path, '"/FCL/'+suffix+'"', '"/CheemsReverseUI/'+suffix+'"')
# Translate the original Flutter meadow palette and translucent panels to native resources.
theme = base+"java/com/tungsten/fcllibrary/component/theme/ThemePreference.kt"
change(theme, "0xFF7797CF.toInt()", "0xFF397B60.toInt()")
change(theme, "0xFF4E77C1.toInt()", "0xFF315C52.toInt()")
change(theme, "val colorAlpha: Int = 255", "val colorAlpha: Int = 175")
main = base+"java/com/tungsten/fcl/activity/MainActivity.kt"
change(main, "setColor(ThemeEngine.getInstance().getTheme().getColor())",
       "setColor(if (ThemeEngine.isNightMode(this@MainActivity)) 0xD92A3939.toInt() else 0xC9FFFFFF.toInt())")
change(main, "cornerRadii = floatArrayOf(0f, 0f, this, this, this, this, 0f, 0f)",
       "cornerRadius = this")
change(main, "setColor(Color.TRANSPARENT)", "setColor(if (ThemeEngine.isNightMode(this@MainActivity)) 0xD93C6156.toInt() else 0xD9FFFFFF.toInt())")
# Keep all existing layout IDs, page adapters, click listeners and native controls.
layout = base+"res/layout/activity_main.xml"
change(layout, 'android:background="@drawable/bg_right_menu"', 'android:background="@drawable/cheems_home_glass"')
change(layout, 'android:id="@+id/version_card"\n                android:layout_width="0dp"', 'android:id="@+id/version_card"\n                android:background="@drawable/cheems_home_glass"\n                android:layout_width="0dp"')
for folder, color, stroke in (("drawable", "#C9FFFFFF", "#EFFFFFFF"), ("drawable-night", "#D92A3939", "#668FB6A9")):
    p=root/base/"res"/folder/"cheems_home_glass.xml"
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(f'<shape xmlns:android="http://schemas.android.com/apk/res/android"><solid android:color="{color}"/><corners android:radius="14dp"/><stroke android:width="1dp" android:color="{stroke}"/></shape>\n', encoding="utf-8")
    ET.parse(p)
# Original procedural landscape; FCL's native wallpaper chooser still takes precedence.
w,h=1600,900
for night in (False, True):
    img=Image.new("RGB",(w,h))
    d=ImageDraw.Draw(img)
    sky=((34,59,80),(126,158,163)) if night else ((91,159,215),(230,244,238))
    for y in range(h):
        t=min(1,y/(h*.76))
        d.line((0,y,w,y),fill=tuple(round(a+(b-a)*t) for a,b in zip(*sky)))
    d.ellipse((1240,137,1335,232),fill=(210,224,214) if night else (255,249,220))
    rng=random.Random(2741)
    for band, heights in enumerate(([.65,.59,.61,.50,.57,.63,.58,.62,.53,.46,.54,.62,.57,.64],[.70,.65,.63,.67,.58,.64,.69,.66,.63,.56,.59,.67,.64,.70],[.76,.70,.74,.67,.71,.76,.73,.76,.70,.64,.68,.74,.70,.75],[.84,.76,.78,.74,.81,.79,.83,.80,.76,.72,.79,.83,.76,.82])):
        palette=[(155,184,197),(127,166,172),(131,172,145),(142,183,124)]
        col=tuple(round(v*.57) for v in palette[band]) if night else palette[band]
        points=[(round(i*w/(len(heights)-1)),round(y*h)) for i,y in enumerate(heights)]
        d.polygon(points+[(w,h),(0,h)],fill=col)
    d.polygon([(912,648),(850,700),(900,753),(720,812),(464,h),(1072,h),(952,820),(880,771),(965,705)],fill=(58,108,130) if night else (75,155,179))
    for i in range(30):
        x=rng.randrange(w); y=rng.randrange(730,890)
        if 530<x<1020: continue
        t=rng.randrange(8,22)
        d.rectangle((x,y-t,x+t//4,y),fill=(85,99,81))
        d.rectangle((x-t//2,y-t*2,x+t//2,y-t),fill=(65,103,83) if night else (85,126,103))
    img.save(root/base/"res/drawable"/("background_dark.jpg" if night else "background_light.jpg"),quality=91)
ET.parse(root/layout)
print("Cheems appearance overlay applied; native launch/auth/input retained.")
