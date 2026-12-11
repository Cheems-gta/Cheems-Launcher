#!/usr/bin/env bash
set -eu
adb root
adb wait-for-device
adb install Cheems-Launcher-cheems.19.1.apk
adb shell am start -W -n win.cheems.standalone/win.cheems.independent.CheemsActivity
base=/data/user/0/win.cheems.standalone
adb shell mkdir -p "$base/files"
uid=$(adb shell stat -c %u "$base" | tr -d '\r')
tar -cf - -C "$RUNNER_TEMP/demo-data" . | adb shell -T "tar -xf - -C '$base/files' && chown -R $uid:$uid '$base/files' && restorecon -RF '$base/files'"
python3 host/game-smoke.py
