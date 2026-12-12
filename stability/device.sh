#!/usr/bin/env bash
set -euo pipefail
# Disposable emulator only. Do not write any credentials or owned profiles.
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
mkdir evidence
adb root
adb wait-for-device
adb shell wm size 1280x720
adb shell wm density 160
adb shell getconf PAGE_SIZE
adb install Cheems-Launcher-cheems.24-x86_64.apk
pkg=win.cheems.launcher.debug
adb shell appops set "$pkg" MANAGE_EXTERNAL_STORAGE allow
adb shell mkdir -p /sdcard/Cheems/.minecraft
tar cf - -C "$RUNNER_TEMP/demo-data" . | adb shell -T 'tar xf - -C /sdcard/Cheems/.minecraft'
adb shell am start -W -n "$pkg/com.tungsten.fcl.activity.CheemsActivity"
python3 stability/device.py
