#!/usr/bin/env bash
set -eu
if adb shell pm list packages | grep -Ei 'fcl|pojav|win\.cheems'; then
  echo 'Expected a fresh emulator'
  exit 1
fi
adb install Cheems-Independent-0.8.apk
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell am start -W -n win.cheems.independent/.HomeActivity
for attempt in {1..10}; do
  if adb shell uiautomator dump /sdcard/home.xml >/dev/null &&
     adb shell cat /sdcard/home.xml | grep -F '游戏运行环境待接入' >/dev/null &&
     adb shell cat /sdcard/home.xml | grep -F '微软正版登录' >/dev/null &&
     adb shell cat /sdcard/home.xml | grep -F 'Mod 中心' >/dev/null &&
     adb shell cat /sdcard/home.xml | grep -F '下载正版游戏文件' >/dev/null &&
     adb shell cat /sdcard/home.xml | grep -F '开始游戏' >/dev/null; then
    adb exec-out screencap -p > home.png
    adb install app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk
    adb shell am instrument -w win.cheems.independent.test/win.cheems.independent.PadCheck | grep -F CHEEMS_PAD_OK
    exit 0
  fi
  sleep 1
done
adb shell cat /sdcard/home.xml || true
exit 1
