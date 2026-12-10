#!/usr/bin/env bash
set -eu
if adb shell pm list packages | grep -Ei 'fcl|pojav|win\.cheems'; then
  echo 'Expected a fresh emulator'
  exit 1
fi
adb install Cheems-Independent-0.1.apk
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell am start -W -n win.cheems.independent/.HomeActivity
for attempt in {1..10}; do
  if adb shell uiautomator dump /sdcard/home.xml >/dev/null &&
     adb shell cat /sdcard/home.xml | grep -F '游戏运行环境待接入' >/dev/null; then
    adb exec-out screencap -p > home.png
    exit 0
  fi
  sleep 1
done
exit 1
