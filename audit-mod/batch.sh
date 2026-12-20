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
 root="$RUNNER_TEMP/fixtures"
 mkdir -p "evidence/$id"
 if [[ ! -f "$root/versions/$game/$game.json" ]] && ! (cd app/cheems_ui && (timeout 240s dart run tool/stage_demo.dart "$root" "$game" || timeout 120s dart run tool/stage_demo.dart "$root" "$game"));then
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
 if [[ "${SHADER_TEST:-}" == engine || "${SHADER_TEST:-}" == pack ]];then
    python3 audit-mod/shader_fixture.py "$folder"
 fi
 python3 audit-mod/sample.py "$game" "$loader" "$folder/mods/cheemsaudit.$ext"
 if ! python3 audit-mod/ordinary.py "$id" "$folder/mods" "evidence/$id/component.json";then
    echo "Failed to verify public library, run audit mod alone" > "evidence/$id/failed-download.txt"
 fi
 if [[ "${SAF_TEST:-}" == true ]];then
    mkdir -p picker-fixture
    mv "$folder/mods/"*.jar picker-fixture/
 fi
 tar cf - -C "$root" assets libraries "versions/$game" "instances/$id" "instances/$game" | adb shell -T "tar xf - -C '$base/files' && chown -R $uid:$uid '$base/files' && restorecon -RF '$base/files'"
 adb shell am start -W -n "$pkg/win.cheems.independent.CheemsActivity"
 if ! MODE="$id" timeout 540s python3 audit-mod/${CHECK:-run}.py;then fail=1;fi
 adb shell am force-stop "$pkg"
done
exit "$fail"
