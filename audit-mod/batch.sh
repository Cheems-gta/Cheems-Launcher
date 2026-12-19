#!/usr/bin/env bash
set -euo pipefail
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
mkdir -p evidence
for attempt in {1..5};do
 adb root || true
 sleep 3
 adb wait-for-device
 if [[ "$(adb shell id -u | tr -d '\r')" == 0 ]];then break;fi
done
test "$(adb shell id -u | tr -d '\r')" = 0
adb shell wm size 1280x720
adb shell wm density 160
pkg=win.cheems.launcher.autonomous.stable
adb install cheems.apk
base=/data/user/0/$pkg
fail=0
for id in $CASES;do
 game=${id%-*}
 loader=${id#*-}
 echo "=== $id ==="
 adb shell am force-stop "$pkg"
 adb shell pm clear "$pkg" | grep -F Success
 adb shell mkdir -p "$base/files"
 uid=$(adb shell stat -c %u "$base" | tr -d '\r')
 root="$RUNNER_TEMP/fixture-$id"
 mkdir -p "evidence/$id"
 if ! (cd app/cheems_ui && timeout 260s dart run tool/stage_demo.dart "$root" "$game");then
    echo "{\"case\":\"$id\",\"state\":\"game-files\"}" > "evidence/$id/result.json"
    fail=1
    continue
 fi
 folder="$root/instances/$id"
 mkdir -p "$folder/mods" "$root/instances/$game"
 printf "onboardAccessibility:false\n" > "$folder/options.txt"
 cp "$folder/options.txt" "$root/instances/$game/"
 ext=jar
 if [[ "$loader" == liteloader ]];then ext=litemod;fi
 python3 audit-mod/sample.py "$game" "$loader" "$folder/mods/cheemsaudit.$ext"
 tar cf - -C "$root" . | adb shell -T "tar xf - -C '$base/files' && chown -R $uid:$uid '$base/files' && restorecon -RF '$base/files'"
 adb shell am start -W -n "$pkg/win.cheems.independent.CheemsActivity"
 if ! MODE="$id" timeout 540s python3 audit-mod/run.py;then fail=1;fi
 adb shell am force-stop "$pkg"
done
exit "$fail"
