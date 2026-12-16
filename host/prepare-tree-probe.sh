#!/bin/bash
set -euo pipefail
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
tools=$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)
android=$(find "$ANDROID_HOME/platforms" -name android.jar | sort -V | tail -1)
dir=$(mktemp -d)
cp host/TreeProbe.java "$dir"
cd "$dir"
cat > AndroidManifest.xml <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="win.cheems.probe">
  <uses-sdk android:minSdkVersion="30" android:targetSdkVersion="35" />
  <application android:label="Cheems SAF test"><activity android:name=".TreeProbe" android:exported="true" android:screenOrientation="landscape"/></application>
</manifest>
XML
javac -classpath "$android" -d . TreeProbe.java
"$tools/d8" --lib "$android" --min-api 30 win/cheems/probe/TreeProbe.class
"$tools/aapt2" link -I "$android" --manifest AndroidManifest.xml -o probe.apk
zip -q probe.apk classes.dex
keytool -genkeypair -keystore disposable.jks -alias probe -keyalg RSA -storepass disposable -dname "CN=Test" -validity 1
"$tools/apksigner" sign --ks disposable.jks --ks-pass pass:disposable probe.apk
adb install probe.apk
