#!/usr/bin/env bash
set -euo pipefail
# Boot completion may precede the adb reconnect on API 37.
# Check the emulator identity *before* requesting a privileged fixture shell.
ready=false
for attempt in {1..6}; do
  if timeout 30 adb wait-for-device &&
     [[ "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" == 1 ]] &&
     timeout 20 adb root && timeout 30 adb wait-for-device &&
     [[ "$(adb shell id -u | tr -d '\r')" == 0 ]]; then
    ready=true
    break
  fi
  sleep 4
done
if [[ "$ready" != true ]]; then echo 'Emulator fixture shell unavailable' >&2; exit 1; fi
pages=$(adb shell getconf PAGE_SIZE | tr -d '\r')
echo "Page size $pages" | tee evidence/device.txt
adb shell getprop ro.product.cpu.abi >>evidence/device.txt
adb shell getprop ro.build.version.sdk >>evidence/device.txt
if [[ "$MODE" == vanilla-16k ]]; then test "$pages" = 16384; fi
adb install apk/Cheems-core-x86_64.apk
package=win.cheems.launcher.coretest
base=/data/user/0/$package
adb shell wm size 1080x2160
adb shell wm density 270
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
adb shell mkdir -p "$base/files" "$base/shared_prefs"
loader=""
if [[ "$MODE" == iris* || "$MODE" == sodium* || "$MODE" == fabric ]]; then loader='<string name="flutter.cheems.loader.1.21.1">fabric@0.16.14</string>'; fi
if [[ "$MODE" == *-zink ]]; then
  printf 'renderDistance:4\nsimulationDistance:5\n' >"$RUNNER_TEMP/data/instances/1.21.1-fabric/options.txt"
  loader+='<string name="flutter.coreLabMesa.1.21.1">zink</string>'
fi
if [[ "$MODE" == vanilla-16k ]]; then
  # Use the rebuilt OSMesa, not a legacy 4 KiB GL translation library.
  loader+='<string name="flutter.coreLabMesa.1.21.1">softpipe</string>'
fi
if [[ "$MODE" == *-softpipe ]]; then
  printf 'renderDistance:4\nsimulationDistance:5\n' >"$RUNNER_TEMP/data/instances/1.21.1-fabric/options.txt"
  loader+='<boolean name="flutter.coreLabSoftpipe.1.21.1" value="true"/>'
fi
# Only seed a disposable Google APIs emulator, never a connected phone.
printf '<map><string name="flutter.cheems.home.installedSelection">1.21.1</string><boolean name="flutter.cheems_agreement_v2" value="true"/><string name="flutter.launcher_local_profile">CoreLab</string>%s</map>' "$loader" |
  adb shell -T "cat > '$base/shared_prefs/FlutterSharedPreferences.xml'"
uid=$(adb shell stat -c %u "$base" | tr -d '\r')
tar -cf - -C "$RUNNER_TEMP/data" . | adb shell -T "tar -xf - -C '$base/files' && chown -R $uid:$uid '$base/files' '$base/shared_prefs' && restorecon -RF '$base/files' '$base/shared_prefs'"
adb logcat -c
adb shell am start -W -n "$package/com.tungsten.fcl.activity.CheemsActivity"
python3 audit/coretest/observe.py
