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
change(gradle, 'versionName = "1.3.5.0"', 'versionName = "1.3.5.0-cheems-ui.2"')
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

# Brand overlay: original Cheems toolbar terrain symbol, recreated as native icon.
res = root/base/"res"
import hashlib
import re
def brand_image(size, adaptive=False):
    image=Image.new("RGBA",(512,512),(0,0,0,0))
    draw=ImageDraw.Draw(image)
    if not adaptive:
        draw.rounded_rectangle((0,0,511,511),radius=108,fill=(57,123,96,255))
    draw.polygon([(143,325),(236,170),(292,258),(322,218),(388,325)],fill=(255,255,255,255))
    draw.polygon([(203,225),(236,170),(268,221),(240,210),(224,229)],fill=(190,225,208,255))
    return image.resize((size,size),Image.Resampling.LANCZOS)
for icon in res.glob("mipmap*/ic_launcher*"):
    if icon.suffix not in (".png",".webp"):
        continue
    with Image.open(icon) as old:
        size=old.width
    image=brand_image(size, "foreground" in icon.name)
    image.save(icon,lossless=True) if icon.suffix==".webp" else image.save(icon)
brand_image(512).save(res/"drawable"/"img_app.png")
change(base+"res/values/colors.xml", '<color name="icon_background_color">#FFFFFF</color>', '<color name="icon_background_color">#397B60</color>')
own_names={"splash_title","splash_permission_msg","splash_agreement","notification_permission","notification_title","crash_reporter_hint","folder_fcl_log","upload_fcl_log","modpack_unsupported"}
for strings in res.glob("values*/strings.xml"):
    s=strings.read_text(encoding="utf-8")
    def label(m):
        if m.group(1) not in own_names:
            return m.group(0)
        return re.sub(r"Fold Craft Launcher|FoldCraftLauncher|(?<![A-Za-z])FCL(?![A-Za-z-])","Cheems Launcher",m.group(0))
    s=re.sub(r'<string\s+name="([^"]+)"[^>]*>.*?</string>',label,s,flags=re.S)
    if strings.parent.name in ("values","values-zh"):
        replacements={
            "about_launcher":"Cheems Launcher",
            "about_desc":("Cheems Launcher is an unofficial Android launcher derived from Fold Craft Launcher by FCL-Team. Uses upstream HMCL, Amethyst/Pojav and other open-source components. Distributed under GPL-3.0; upstream copyright and credits remain."
                if strings.parent.name=="values" else "Cheems Launcher 是基于 FCL-Team 的 Fold Craft Launcher 开发的非官方安卓启动器，保留 HMCL、Amethyst/Pojav 等上游开源组件及版权声明，遵循 GPL-3.0 协议。"),
            "splash_agreement":("Storage access is needed to manage game files. Review the permissions before continuing." if strings.parent.name=="values" else "管理游戏文件需要存储权限。继续前请阅读权限说明。")
        }
        for name,value in replacements.items():
            s=re.sub(r'(<string\s+name="'+name+r'"[^>]*>).*?(</string>)',lambda m:m.group(1)+value+m.group(2),s,flags=re.S)
    strings.write_text(s,encoding="utf-8")
    ET.parse(strings)
home=base+"res/layout/ui_main.xml"
home_path=root/home
original=home_path.read_text(encoding="utf-8")
card="""    <LinearLayout
        android:id="@+id/cheems_home_brand"
        android:layout_width="0dp"
        android:layout_height="wrap_content"
        android:orientation="vertical"
        android:padding="16dp"
        android:background="@drawable/cheems_home_glass"
        app:layout_constraintStart_toStartOf="parent"
        app:layout_constraintTop_toTopOf="parent"
        app:layout_constraintWidth_percent="0.48">
        <ImageView android:layout_width="44dp" android:layout_height="44dp"
            android:src="@drawable/img_app" android:contentDescription="@string/app_name" />
        <com.tungsten.fcllibrary.component.view.FCLTextView
            android:layout_width="match_parent" android:layout_height="wrap_content"
            android:text="@string/app_name" android:textSize="23sp" android:textStyle="bold"
            app:use_theme_color="true" />
        <com.tungsten.fcllibrary.component.view.FCLTextView
            android:layout_width="match_parent" android:layout_height="wrap_content"
            android:text="@string/cheems_home_subtitle" android:textSize="13sp"
            app:use_theme_color="true" />
    </LinearLayout>
"""
marker='    <androidx.appcompat.widget.LinearLayoutCompat'
assert marker in original
home_path.write_text(original.replace(marker,card+"\n"+marker,1),encoding="utf-8")
for folder,subtitle in (("values","Minecraft: Java Edition"),("values-zh","我的世界 Java 版 · 选择版本，开始游戏")):
    s=res/folder/"strings.xml"
    data=s.read_text(encoding="utf-8")
    assert data.count("</resources>")==1
    s.write_text(data.replace("</resources>",'<string name="cheems_home_subtitle">'+subtitle+'</string>\n</resources>'),encoding="utf-8")
    ET.parse(s)
change(base+"java/com/tungsten/fcl/ui/main/MainUI.java","        checkAnnouncement();","        // Cheems home uses its own branding, not upstream announcements.")
ET.parse(home_path)
for icon in list(res.glob("mipmap*/ic_launcher*"))+[res/"drawable"/"img_app.png"]:
    if icon.suffix not in (".png",".webp"): continue
    previous=subprocess.check_output(["git","-C",str(root),"show","HEAD:"+str(icon.relative_to(root))])
    assert hashlib.sha256(previous).digest()!=hashlib.sha256(icon.read_bytes()).digest(),icon
print("Cheems brand verified: adaptive, legacy, round, splash/about and home assets.")

# The landing screen owns the full viewport. Reuse native listeners for actions.
landing = ET.Element("LinearLayout", {
    "xmlns:android": "http://schemas.android.com/apk/res/android",
    "android:layout_width": "match_parent", "android:layout_height": "match_parent",
    "android:orientation": "vertical", "android:padding": "18dp",
    "android:clickable": "true", "android:background": "@drawable/cheems_landscape"})
def widget(parent, kind, **attrs):
    return ET.SubElement(parent, kind, {"android:" + k: v for k, v in attrs.items()})
top = widget(landing, "LinearLayout", layout_width="match_parent", layout_height="wrap_content", gravity="center_vertical")
hero = widget(top, "LinearLayout", layout_width="wrap_content", layout_height="wrap_content", orientation="vertical", padding="12dp", background="@drawable/cheems_home_glass")
for label, size in (("Cheems Launcher", "16sp"), ("@string/cheems_world", "26sp")):
    widget(hero, "TextView", text=label, textSize=size, textStyle="bold", layout_width="wrap_content", layout_height="wrap_content")
widget(top, "Space", layout_width="0dp", layout_height="1dp", layout_weight="1")
actions = [("account","账号","Account"),("setting","设置","Settings"),("version_card","版本","Versions"),("download","下载","Downloads"),("start","开始游戏","Play")]
widget(landing, "Space", layout_width="1dp", layout_height="0dp", layout_weight="1")
bar = widget(landing,"HorizontalScrollView",layout_width="match_parent",layout_height="wrap_content",fillViewport="true")
row = widget(bar,"LinearLayout",layout_width="wrap_content",layout_height="wrap_content",gravity="end")
for key, zh, en in actions:
    widget(top if key in ("account","setting") else row,"Button",id="@+id/cheems_"+key,text="@string/cheems_"+key,layout_width="wrap_content",layout_height="wrap_content")
for folder, chinese in (("values",False),("values-zh",True)):
    labels = [(key,zh if chinese else en) for key,zh,en in actions]
    labels.append(("world","开启你的世界" if chinese else "Open your world"))
    ET.ElementTree(ET.fromstring("<resources>"+ "".join(f'<string name="cheems_{key}">{value}</string>' for key,value in labels)+"</resources>")).write(res/folder/"cheems_home.xml",encoding="utf-8")
(res/"drawable"/"cheems_landscape.xml").write_text('<bitmap xmlns:android="http://schemas.android.com/apk/res/android" android:src="@drawable/background_light" android:gravity="fill"/>')
ET.ElementTree(landing).write(res/"layout"/"cheems_landing.xml",encoding="utf-8")
change(layout,"    <com.tungsten.fcllibrary.component.view.FCLDynamicIsland", '    <include android:id="@+id/cheems_landing" layout="@layout/cheems_landing" />\n\n    <com.tungsten.fcllibrary.component.view.FCLDynamicIsland')
anchor="                uiManager.init()"
listeners="\n".join(f"                findViewById<View>(R.id.cheems_{key}).setOnClickListener {{ {'versionCard' if key == 'version_card' else key}.performClick() }}" for key,_,_ in actions)
change(main,anchor,anchor+"\n"+listeners+"\n                title.visibility = View.GONE")
change(main,"uiManager.pageSelectedListener = { position ->","uiManager.pageSelectedListener = { position ->\n                    findViewById<View>(R.id.cheems_landing).visibility = if (position == 0) View.VISIBLE else View.GONE\n                    title.visibility = if (position == 0) View.GONE else View.VISIBLE")

# Give secondary pages their own horizontal navigation and the full content width.
nav = ET.Element("HorizontalScrollView", {
    "xmlns:android":"http://schemas.android.com/apk/res/android",
    "android:layout_width":"match_parent", "android:layout_height":"48dp",
    "android:background":"@drawable/cheems_home_glass", "android:scrollbars":"none",
    "android:fillViewport":"true", "android:visibility":"gone"})
tabs = widget(nav,"LinearLayout",layout_width="wrap_content",layout_height="match_parent", gravity="center_vertical")
routes = [("home","Cheems"),("versionCard","version"),("manage","manage"),("download","download"),("account","account"),("controller","controller"),("multiplayer","multiplayer"),("setting","setting"),("back","button_back")]
for target,label in routes:
    widget(tabs,"Button",id="@+id/cheems_nav_"+target.lower(),layout_width="wrap_content",
           layout_height="match_parent",minWidth="56dp",text=label if target=="home" else "@string/"+label,
           textAllCaps="false",background="?attr/selectableItemBackground")
ET.ElementTree(nav).write(res/"layout"/"cheems_navigation.xml",encoding="utf-8")
pager = (root/layout).read_text().split('    <androidx.viewpager2.widget.ViewPager2')[1].split('/>')[0]
change(layout, '    <androidx.viewpager2.widget.ViewPager2'+pager+'/>',
       '''    <include android:id="@+id/cheems_navigation" layout="@layout/cheems_navigation"
        android:layout_width="0dp" android:layout_height="48dp"
        app:layout_constraintStart_toStartOf="parent" app:layout_constraintEnd_toEndOf="parent"
        app:layout_constraintTop_toTopOf="parent" />
    <androidx.viewpager2.widget.ViewPager2 android:id="@+id/ui_layout"
        android:layout_width="0dp" android:layout_height="0dp"
        app:layout_constraintTop_toBottomOf="@id/cheems_navigation" app:layout_constraintBottom_toBottomOf="parent"
        app:layout_constraintStart_toStartOf="parent" app:layout_constraintEnd_toEndOf="parent"/>''')
wire = "\n".join(f"                findViewById<View>(R.id.cheems_nav_{target.lower()}).setOnClickListener {{ {target}.performClick() }}" for target,_ in routes)
change(main,anchor,anchor+"\n"+wire+"\n                leftMenu.visibility = View.GONE\n                rightMenu.visibility = View.GONE")
change(main,"uiManager.pageSelectedListener = { position ->","uiManager.pageSelectedListener = { position ->\n                    findViewById<View>(R.id.cheems_navigation).visibility = if (position == 0) View.GONE else View.VISIBLE")
# Components under the pager are kept for data binding and dialog launch callbacks.
change(layout,'android:elevation="100dp"\n        android:paddingStart','android:visibility="gone"\n        android:paddingStart')
change(layout,'android:elevation="100dp"\n        app:layout_constraintEnd','android:visibility="gone"\n        app:layout_constraintEnd')
for page in ("manage","setting","controller","multiplayer","download","version","account"):
    page_file=res/"layout"/f"ui_{page}.xml"
    data=page_file.read_text()
    first=data.index('android:layout_width=')
    data=data[:first]+'android:background="@drawable/cheems_home_glass"\n    '+data[first:]
    page_file.write_text(data.replace('@drawable/bg_tab_top_rounded','@drawable/cheems_home_glass'))
    ET.parse(page_file)

# Show the active destination, including pages reached with the Android back key.
order = ("home","manage","download","controller","multiplayer","setting","account","versioncard")
ids = ", ".join("R.id.cheems_nav_"+key for key in order)
selection = f"""
                    listOf({ids}).forEachIndexed {{ index, id ->
                        findViewById<android.widget.Button>(id).apply {{
                            isSelected = index == position
                            paint.isUnderlineText = isSelected
                            invalidate()
                        }}
                    }}"""
change(main,"uiManager.pageSelectedListener = { position ->","uiManager.pageSelectedListener = { position ->"+selection)
change(gradle,"1.3.5.0-cheems-ui.2","1.3.5.0-cheems-ui.2.1")

# Recompose the account screen around saved profiles and a row of login methods.
android = "{http://schemas.android.com/apk/res/android}"
app_ns = "{http://schemas.android.com/apk/res-auto}"
ET.register_namespace("android", android[1:-1])
ET.register_namespace("app", app_ns[1:-1])
account_file = res/"layout/ui_account.xml"
old_account = ET.parse(account_file)
by_id = {node.get(android+"id"): node for node in old_account.iter() if node.get(android+"id")}
def account_view(kind, **attrs):
    return ET.Element(kind, {android+key:value for key,value in attrs.items()})

account_page = account_view("LinearLayout", layout_width="match_parent",layout_height="match_parent",
                            orientation="vertical",padding="12dp",background="@drawable/cheems_home_glass")
method_scroll = account_view("HorizontalScrollView",layout_width="match_parent",layout_height="wrap_content",scrollbars="none")
methods = account_view("LinearLayout",layout_width="wrap_content",layout_height="wrap_content",orientation="horizontal")
account_page.append(method_scroll)
method_scroll.append(methods)
for method in ("microsoft","offline","add_login_server"):
    tile = by_id["@+id/"+method]
    tile.set(android+"layout_width","wrap_content")
    tile.set(android+"layout_marginTop","0dp")
    tile.set(android+"layout_marginEnd","8dp")
    tile.set(android+"minHeight","48dp")
    tile.set(android+"gravity","center_vertical")
    tile.set(android+"background","@drawable/cheems_home_glass")
    tile.set(android+"foreground","?attr/selectableItemBackground")
    methods.append(tile)
columns = account_view("LinearLayout",layout_width="match_parent",layout_height="0dp",layout_weight="1",orientation="horizontal",layout_marginTop="8dp")
account_page.append(columns)
for key,weight,label in (("recycler_view","2","profiles"),("server_list","1","servers")):
    section = account_view("LinearLayout",layout_width="0dp",layout_height="match_parent",layout_weight=weight,orientation="vertical",padding="6dp")
    columns.append(section)
    section.append(account_view("TextView",layout_width="match_parent",layout_height="wrap_content",text="@string/cheems_"+label,textStyle="bold",textSize="16sp"))
    items = by_id["@+id/"+key]
    items.attrib = {android+"id":"@+id/"+key,android+"layout_width":"match_parent",android+"layout_height":"match_parent"}
    section.append(items)
for folder,profiles,servers in (("values","Saved accounts","Login servers"),("values-zh","已保存账号","登录服务器")):
    f=res/folder/"cheems_home.xml"
    labels=ET.parse(f)
    for key,value in (("profiles",profiles),("servers",servers)):
        ET.SubElement(labels.getroot(),"string",name="cheems_"+key).text=value
    labels.write(f,encoding="utf-8")
ET.ElementTree(account_page).write(account_file,encoding="utf-8")
assert set(by_id) == {node.get(android+"id") for node in ET.parse(account_file).iter() if node.get(android+"id")}
change(base+"res/layout/item_account.xml",'android:background="@drawable/bg_container_white"\n        app:auto_tint="true"',
       'android:background="@drawable/cheems_home_glass"\n        android:minHeight="52dp"')
dialog = base+"res/layout/dialog_create_account.xml"
change(dialog,'android:padding="10dp">','android:background="@drawable/cheems_home_glass" android:padding="16dp">')
change(dialog,'app:layout_constraintHorizontal_bias="0.5"','android:textSize="20sp" android:textStyle="bold" app:layout_constraintHorizontal_bias="0"')
change(gradle,"1.3.5.0-cheems-ui.2.1","1.3.5.0-cheems-ui.2.2")

# Startup runs in SplashActivity before the home activity is inflated.
runtime_file = res/"layout/fragment_runtime.xml"
source = ET.parse(runtime_file)
def bound_types(tree):
    return {n.get(android+"id"):n.tag for n in tree.iter() if n.get(android+"id")}
before = bound_types(source)
runtime_page = account_view("LinearLayout",layout_width="match_parent",layout_height="match_parent",
                            orientation="vertical",padding="12dp")
header = account_view("LinearLayout",layout_width="match_parent",layout_height="wrap_content",
                      gravity="center_vertical",background="@drawable/cheems_home_glass",padding="8dp")
runtime_page.append(header)
header.append(account_view("ImageView",layout_width="44dp",layout_height="44dp",src="@drawable/img_app"))
titles = account_view("LinearLayout",layout_width="0dp",layout_weight="1",layout_height="wrap_content",
                      orientation="vertical",paddingStart="10dp")
header.append(titles)
titles.append(account_view("TextView",layout_width="wrap_content",layout_height="wrap_content",text="@string/app_name"))
titles.append(account_view(before["@+id/title"],id="@+id/title",layout_width="wrap_content",layout_height="wrap_content",
                           text="@string/splash_runtime_title",textStyle="bold",textSize="20sp"))
install = source.find(".//*[@"+android+"id='@+id/install']")
install.attrib = {k:v for k,v in install.attrib.items() if not k.startswith(app_ns+"layout_constraint")}
install.set(android+"layout_width","wrap_content")
header.append(install)
scroll = account_view("ScrollView",id="@+id/runtime_parent",layout_width="match_parent",layout_height="0dp",layout_weight="1")
runtime_page.append(scroll)
grid = account_view("LinearLayout",layout_width="match_parent",layout_height="wrap_content",orientation="vertical")
scroll.append(grid)
cards = [n for n in source.find('ScrollView')[0] if n.tag != 'View']
assert len(cards)==8
for i,card in enumerate(cards):
    if i%2==0:
        row=account_view("LinearLayout",layout_width="match_parent",layout_height="wrap_content",baselineAligned="false")
        grid.append(row)
    for key,value in dict(layout_width="0dp",layout_weight="1",layout_margin="4dp",background="@drawable/cheems_home_glass").items():
        card.set(android+key,value)
    row.append(card)
assert bound_types(runtime_page) == {k:v for k,v in before.items() if k!="@+id/split"}
ET.ElementTree(runtime_page).write(runtime_file,encoding="utf-8")
change(gradle,"1.3.5.0-cheems-ui.2.2","1.3.5.0-cheems-ui.2.3")
