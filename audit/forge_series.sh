#!/usr/bin/env bash
# Only runs in a freshly provisioned CI emulator. Isolate each vanilla install.
set -euo pipefail
test "${GITHUB_ACTIONS:-}" = true
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
case "$1" in
  seriesjar) games=(1.16.3 1.16.4);;
  series14418) games=(1.18 1.14.4);;
  series144) games=(1.14.4);;
  series161) games=(1.16.1 1.16.2 1.16.3);;
  series14) games=(1.14.2 1.14.3 1.14.4);;
  series15) games=(1.15.2 1.15.1 1.15);;
  series16) games=(1.16.4 1.16.1 1.16.2 1.16.3);;
  series17) games=(1.18.1 1.18);;
  *) exit 2;;
esac
mv device original
failed=0
mkdir -p evidence
for game in "${games[@]}"; do
  echo "Checking Forge client $game"
  adb shell cmd connectivity airplane-mode disable
  adb shell svc wifi enable
  adb shell svc data enable
  if adb shell pm path win.cheems.launcher.autonomous.stable | grep -q package:; then
    adb uninstall win.cheems.launcher.autonomous.stable
  fi
  mkdir device
  cp -r original/host device/
  ln output/*.apk device/
  python3 audit/forge_modern_emulator.py "$game"
  dir="$RUNNER_TEMP/$game"
  mkdir -p "$dir"
  staged=false
  for attempt in 1 2 3; do
    if (cd cheems_ui && dart run tool/stage_demo.dart "$dir/data" "$game"); then staged=true; break; fi
  done
  if ! "$staged" || ! (cd device && RUNNER_TEMP="$dir" MODE=pickforge12 IC2_TEST=false bash host/independent-test.sh); then
    echo "Failed release $game"
    failed=1
  fi
  if test -d device/evidence; then mv device/evidence "evidence/$game"; fi
  mv device "$dir/fixture"
done
exit "$failed"
