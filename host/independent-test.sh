#!/usr/bin/env bash
set -euo pipefail
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
mkdir evidence
# On this disposable emulator only, copy the verified client into private storage.
for i in {1..6}; do
  adb root || true
  sleep 3
  adb wait-for-device
  if [[ "$(adb shell id -u | tr -d '\r')" == 0 ]]; then break; fi
done
test "$(adb shell id -u | tr -d '\r')" = 0
adb shell wm size 1280x720
adb shell wm density 160
adb shell getconf PAGE_SIZE
adb install Cheems-Launcher-cheems.25.1.apk
pkg=win.cheems.launcher.autonomous
base=/data/user/0/$pkg
uid=$(adb shell stat -c %u "$base" | tr -d '\r')
adb shell mkdir -p "$base/files"
version=1.21.1
if [[ "$MODE" == 1.* ]]; then version=$MODE; fi
mkdir -p "$RUNNER_TEMP/data/instances/$version"
printf "onboardAccessibility:false\n" > "$RUNNER_TEMP/data/instances/$version/options.txt"
if [[ "$MODE" == fabric || "$MODE" == import ]]; then
  dest="$RUNNER_TEMP/data/instances/1.21.1-fabric"
  mkdir -p "$dest/mods"
  cp "$RUNNER_TEMP/data/instances/$version/options.txt" "$dest/"
  python3 - "$dest/mods/cheems-smoke.jar" <<'PYMOD'
from zipfile import ZipFile
import sys
with ZipFile(sys.argv[1], "w") as jar:
    jar.writestr("fabric.mod.json", '{"schemaVersion":1,"id":"cheems_smoke","version":"1.0.0","name":"Cheems Smoke"}')
PYMOD
  if [[ "$MODE" == import ]]; then
    adb push "$dest/mods/cheems-smoke.jar" /sdcard/Download/cheems-smoke.jar
    mv "$dest/mods/cheems-smoke.jar" "$RUNNER_TEMP/cheems-smoke.jar"
    adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Download/cheems-smoke.jar
  fi
fi
tar cf - -C "$RUNNER_TEMP/data" . | adb shell -T "tar xf - -C '$base/files' && chown -R $uid:$uid '$base/files' && restorecon -RF '$base/files'"
if [[ "$MODE" == world || "$MODE" == import ]]; then
  adb shell cmd connectivity airplane-mode enable
  adb shell svc wifi disable
  adb shell svc data disable
  adb shell settings get global airplane_mode_on
fi
adb shell am start -W -n "$pkg/win.cheems.independent.CheemsActivity"
python3 host/independent-test.py
