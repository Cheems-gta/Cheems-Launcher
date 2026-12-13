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
abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r')
echo "Device ABI $abi"
if [[ "$MODE" == arm ]]; then test "$abi" = arm64-v8a; fi
adb install Cheems-Launcher-cheems.29.1.apk
pkg=win.cheems.launcher.autonomous.v29
base=/data/user/0/$pkg
uid=$(adb shell stat -c %u "$base" | tr -d '\r')
adb shell mkdir -p "$base/files"
version=1.21.1

if [[ "$MODE" == 1.* ]]; then version=$MODE; fi
for release in ${version//_/ }; do
  mkdir -p "$RUNNER_TEMP/data/instances/$release"
  if [[ "$MODE" == fresh ]]; then continue; fi
  printf "onboardAccessibility:false\n" > "$RUNNER_TEMP/data/instances/$release/options.txt"
done
if [[ "$MODE" == quilt ]]; then
  mkdir -p "$RUNNER_TEMP/data/instances/1.21.1-quilt"
  cp "$RUNNER_TEMP/data/instances/$version/options.txt" "$RUNNER_TEMP/data/instances/1.21.1-quilt/"
fi
if [[ "$MODE" == fabric || "$MODE" == import ]]; then
  dest="$RUNNER_TEMP/data/instances/1.21.1-fabric"
  mkdir -p "$dest/mods"
  cp "$RUNNER_TEMP/data/instances/$version/options.txt" "$dest/"
  # Use the published distribution. Only the Android document picker can install it.
  jar="$RUNNER_TEMP/fabric-api.jar"
  curl -fsSL --retry 3 'https://maven.fabricmc.net/net/fabricmc/fabric-api/fabric-api/0.116.5+1.21.1/fabric-api-0.116.5+1.21.1.jar' -o "$jar"
  echo "0e66918a77abbfac7b564e7002e608fe7d3213c773f05844166032e7eae9569c  $jar" | sha256sum -c -
  adb push "$jar" /sdcard/Download/fabric-api.jar
  adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Download/fabric-api.jar
fi
tar cf - -C "$RUNNER_TEMP/data" . | adb shell -T "tar xf - -C '$base/files' && chown -R $uid:$uid '$base/files' && restorecon -RF '$base/files'"
if [[ "$MODE" == local || "$MODE" == world || "$MODE" == import ]]; then
  adb shell cmd connectivity airplane-mode enable
  adb shell svc wifi disable
  adb shell svc data disable
  adb shell settings get global airplane_mode_on
fi
failed=0
for test_case in ${MODE//_/ }; do
  echo "Begin Android check $test_case"
  adb shell am force-stop "$pkg"
  adb shell am start -W -n "$pkg/win.cheems.independent.CheemsActivity"
  test_script=host/independent-test.py
  if [[ "$MODE" =~ ^(fresh|download|local|fabric|multiplayer|realms|repeat|keyboard|arm)$ ]]; then test_script=host/local-singleplayer.py; fi
  if MODE="$test_case" python3 "$test_script"; then
    echo "Passed Android check $test_case"
  else
    sleep 7
    adb exec-out screencap -p > "evidence/$test_case/after-failure.png" || true
    adb logcat -d -b crash | grep -E "Fatal signal|Abort message|libjvm.so" | cut -c1-180 | tail -15 || true
    echo "Failed Android check $test_case"
    failed=1
  fi
done
exit "$failed"
