#!/usr/bin/env bash
set -eu
adb install Cheems-Launcher-cheems.19.apk
adb shell wm size 1280x720
adb shell wm density 160
adb shell am start -W -n win.cheems.migration/win.cheems.independent.CheemsActivity
for i in {1..30}; do
  adb shell uiautomator dump /sdcard/cheems.xml >/dev/null 2>&1 || continue
  adb shell cat /sdcard/cheems.xml > "$RUNNER_TEMP/cheems-ui.xml"
  if grep -q '开启你的世界' "$RUNNER_TEMP/cheems-ui.xml" && grep -q '开始游戏' "$RUNNER_TEMP/cheems-ui.xml"; then
    adb exec-out screencap -p > cheems-home.png
    exit 0
  fi
  sleep 1
done
adb shell dumpsys activity activities | grep mResumedActivity || true
cat "$RUNNER_TEMP/cheems-ui.xml"
exit 1
