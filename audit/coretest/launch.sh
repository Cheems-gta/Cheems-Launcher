#!/usr/bin/env bash
set -euo pipefail
adb root
adb wait-for-device
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
adb install apk/Cheems-core-x86_64.apk
package=win.cheems.launcher.coretest
base=/data/user/0/$package
adb shell wm size 1080x2160
adb shell wm density 270
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
adb shell mkdir -p "$base/files" "$base/shared_prefs"
loader=""
if [[ "$MODE" == iris ]]; then loader='<string name="flutter.cheems.loader.1.21.1">fabric@0.16.14</string>'; fi
# Only seed a disposable Google APIs emulator, never a connected phone.
printf '<map><string name="flutter.cheems.home.installedSelection">1.21.1</string><boolean name="flutter.cheems_agreement_v2" value="true"/><string name="flutter.launcher_local_profile">CoreLab</string>%s</map>' "$loader" |
  adb shell -T "cat > '$base/shared_prefs/FlutterSharedPreferences.xml'"
uid=$(adb shell stat -c %u "$base" | tr -d '\r')
tar -cf - -C "$RUNNER_TEMP/data" . | adb shell -T "tar -xf - -C '$base/files' && chown -R $uid:$uid '$base/files' '$base/shared_prefs' && restorecon -RF '$base/files' '$base/shared_prefs'"
adb logcat -c
adb shell am start -W -n "$package/com.tungsten.fcl.activity.CheemsActivity"
python3 audit/coretest/observe.py
