"""Prepare a pinned upstream source checkout as a compile-only runtime prototype."""
from pathlib import Path
import os, shutil, sys, xml.etree.ElementTree as ET

host, module, source = [Path(x).resolve() for x in sys.argv[1:]]
app = host / 'app_pojavlauncher'
repo = module / 'build/host/outputs/repo'
poms = list(repo.rglob('flutter_debug-*.pom'))
if len(poms) != 1:
    raise RuntimeError(f'Expected one Flutter debug POM, got {poms}')
pom = ET.parse(poms[0]).getroot()
def value(key):
    item = pom.find('{*}'+key)
    if item is None or not item.text:
        raise RuntimeError(f'POM missing {key}')
    return item.text
coordinate = ':'.join(value(k) for k in ('groupId', 'artifactId', 'version'))
settings = host / 'settings.gradle'
s = settings.read_text()
anchor = 'mavenCentral()'
assert s.count(anchor) == 1
# AAR transitive Flutter embedding artifacts live in the official Flutter Maven repository.
s = s.replace(anchor, anchor + "\n        maven { url uri('" + repo.as_posix() + "') }\n        maven { url 'https://storage.googleapis.com/download.flutter.io' }")
settings.write_text(s)
gradle = app / 'build.gradle'
s = gradle.read_text()
assert s.count('applicationId "org.angelauramc.amethyst"') == 1
s = s.replace('applicationId "org.angelauramc.amethyst"', 'applicationId "win.cheems.runtimepreview"')
s = s.replace('org.angelauramc.amethyst', 'win.cheems.runtimepreview')
s = s.replace('minSdkVersion 21', 'minSdkVersion 24')
s = s.replace('versionName getVersionName()', 'versionName "0.1.6-runtime"')
s = s.replace('versionCode 10000000', 'versionCode 7')
s = s.replace('"Amethyst (Debug)"', '"Cheems Runtime Experiment"')
s += "\ndependencies { debugImplementation '" + coordinate + "' }\n"
gradle.write_text(s)
manifest = app / 'src/main/AndroidManifest.xml'
ET.register_namespace('android','http://schemas.android.com/apk/res/android')
ET.register_namespace('tools','http://schemas.android.com/tools')
tree = ET.parse(manifest)
root = tree.getroot()
a = '{http://schemas.android.com/apk/res/android}'
application = root.find('application')
assert application is not None
for activity in application.findall('activity'):
    # No upstream account/game entry or other external activity is exposed.
    activity.set(a+'exported','false')
    for intent in list(activity.findall('intent-filter')):
        activity.remove(intent)
entry = ET.SubElement(application,'activity',{
    a+'name':'.CheemsActivity',a+'exported':'true',
    a+'screenOrientation':'sensorLandscape',
    a+'theme':'@android:style/Theme.Material.NoActionBar',
    a+'configChanges':'orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode',
    a+'hardwareAccelerated':'true',a+'windowSoftInputMode':'adjustResize',
})
intent=ET.SubElement(entry,'intent-filter')
ET.SubElement(intent,'action',{a+'name':'android.intent.action.MAIN'})
ET.SubElement(intent,'category',{a+'name':'android.intent.category.LAUNCHER'})
ET.SubElement(application,'meta-data',{a+'name':'flutterEmbedding',a+'value':'2'})
tree.write(manifest,encoding='utf-8',xml_declaration=True)
shutil.copyfile(source/'runtime/CheemsActivity.java',app/'src/main/java/net/kdt/pojavlaunch/CheemsActivity.java')
shutil.copyfile(source/'runtime/probe-build/cheems-probe.jar',app/'src/main/assets/cheems-probe.jar')
