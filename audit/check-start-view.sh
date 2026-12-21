#!/usr/bin/env bash
# Isolated view test. Does not start Minecraft or assert game compatibility.
set -euo pipefail
mkdir -p view-test
cd view-test
if [[ "$1" = build ]]; then
  sdk=$(find "$ANDROID_HOME/platforms" -name android.jar | sort -V | tail -1)
  tools=$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)
  mkdir -p res/drawable out
  cp ../host/cheems_mark.xml res/drawable/
  cat > AndroidManifest.xml <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="win.cheems.viewcheck">
<uses-sdk android:minSdkVersion="26" android:targetSdkVersion="35"/>
<application android:icon="@drawable/cheems_mark" android:theme="@android:style/Theme.Material.NoActionBar.Fullscreen">
<activity android:name="win.cheems.independent.ViewCheck" android:screenOrientation="sensorLandscape" android:exported="true"/>
</application></manifest>
XML
  cat > ViewCheck.java <<'JAVA'
package win.cheems.independent;
public final class ViewCheck extends android.app.Activity {
    @Override public void onCreate(android.os.Bundle state) {
        super.onCreate(state);
        ForgeStartView panel = new ForgeStartView(this,
            () -> setTitle("inspect"), this::finish);
        setContentView(panel);
        panel.update("等待游戏刷新画面", 12, true);
    }
}
JAVA
  "$tools/aapt2" compile --dir res -o res.zip
  "$tools/aapt2" link -o view.apk -I "$sdk" --manifest AndroidManifest.xml res.zip
  javac --release 11 -cp "$sdk" -d out ViewCheck.java ../host/java/ForgeStartView.java
  "$tools/d8" --lib "$sdk" --min-api 26 --output . out/win/cheems/independent/*.class
  zip -q view.apk classes.dex
  keytool -genkeypair -keystore view.jks -storepass android -alias viewtest -keyalg RSA -dname CN=ViewTest -validity 2
  "$tools/apksigner" sign --ks view.jks --ks-pass pass:android view.apk
  exit
fi
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
adb install view.apk
adb shell wm size 1280x582
for dpi in 250 160; do
  adb shell wm density "$dpi"
  sleep 2
  adb shell am start -S -W -n win.cheems.viewcheck/win.cheems.independent.ViewCheck
  sleep 3
  adb exec-out screencap -p > "panel-$dpi.png"
  adb shell uiautomator dump /sdcard/probe.xml
  adb shell cat /sdcard/probe.xml > view.xml
  python3 - <<'PY'
from xml.etree import ElementTree as E
import re, subprocess
nodes={n.get('text'):n for n in E.parse('view.xml').iter('node')}
for title in ('Cheems Launcher','Minecraft 1.12.2  ·  Forge','启动详情','查看游戏'):
    x,y,r,b=map(int,re.findall(r'\d+',nodes[title].get('bounds')))
    assert 0<=x<r<=1280 and 0<=y<b<=582
assert nodes['查看游戏'].get('enabled')=='true'
subprocess.run(['adb','shell','input','tap',str((x+r)//2),str((y+b)//2)],check=True)
PY
  sleep 1
  if adb shell dumpsys activity activities |grep 'mResumedActivity'|grep -q 'viewcheck'; then exit 1; fi
done
