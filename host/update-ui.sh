#!/usr/bin/env bash
set -euo pipefail
pkg=win.cheems.launcher.autonomous.stable
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
for i in {1..6}; do
  adb root || true
  sleep 3
  adb wait-for-device
  if [[ "$(adb shell id -u | tr -d '\r')" == 0 ]]; then break; fi
done
test "$(adb shell id -u | tr -d '\r')" = 0
adb shell wm size 1280x720
adb shell wm density 160
mkdir -p evidence
adb install previous.apk
adb shell dumpsys package "$pkg" | grep -F "versionCode=$PREVIOUS_CODE "
base=/data/user/0/$pkg
uid=$(adb shell stat -c %u "$base" | tr -d '\r')
for item in saves/Example/level.dat mods/example.jar shaderpacks/example.zip options.txt; do
  out="$base/files/instances/1.21.1-fabric/$item"
  adb shell "mkdir -p \"$(dirname "$out")\"; echo fixture > '$out'"
done
adb shell "chown -R $uid:$uid '$base/files' && restorecon -RF '$base/files'"
adb shell am start -W -n "$pkg/win.cheems.independent.CheemsActivity"
MODE=update python3 host/update-ui.py
for item in saves/Example/level.dat mods/example.jar shaderpacks/example.zip options.txt; do
  adb shell "cat '$base/files/instances/1.21.1-fabric/$item'" | grep fixture
done
test "$uid" = "$(adb shell stat -c %u "$base" | tr -d '\r')"
echo 'Verified private world, Mod, shader and options fixture retention after in-app update'
adb shell "test ! -f '$base/cache/cheems-updates/update.apk'"
echo 'Verified cached installer is absent after latest-version check'
