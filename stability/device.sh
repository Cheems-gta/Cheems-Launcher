#!/usr/bin/env bash
set -euo pipefail
# Wait for the device transport to stabilize on cold boots.
for attempt in {1..18}; do
    if [[ "$(adb shell getprop ro.kernel.qemu 2>/dev/null | tr -d '\r')" == 1 ]]; then break; fi
    sleep 3
done
# Disposable emulator only. Do not write any credentials or owned profiles.
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
mkdir evidence
# Ordinary gameplay only needs the adb shell. Avoid restarting adbd mid-boot.
if [[ "$MODE" == crash ]]; then
    for attempt in {1..5}; do
        adb root || true
        sleep 3
        adb wait-for-device
        if [[ "$(adb shell id -u | tr -d '\r')" == 0 ]]; then break; fi
    done
    test "$(adb shell id -u | tr -d '\r')" = 0
fi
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
