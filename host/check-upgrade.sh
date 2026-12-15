#!/usr/bin/env bash
set -euo pipefail
adb install previous.apk
adb shell dumpsys package "$pkg" | grep -F 'versionCode=1398'
base=/data/user/0/$pkg
uid=$(adb shell stat -c %u "$base" | tr -d '\r')
for item in saves/Example/level.dat mods/example.jar shaderpacks/example.zip options.txt; do
  out="$base/files/instances/1.21.1-fabric/$item"
  adb shell "mkdir -p \"$(dirname "$out")\"; echo fixture > '$out'"
done
adb shell "chown -R $uid:$uid '$base/files' && restorecon -RF '$base/files'"
if adb install -r Cheems-Launcher-cheems.37.apk > "$RUNNER_TEMP/reject.txt" 2>&1; then
  echo 'Wrong signing certificate unexpectedly accepted'
  exit 1
fi
grep -F 'INSTALL_FAILED_UPDATE_INCOMPATIBLE' "$RUNNER_TEMP/reject.txt"
adb install -r next.apk
adb shell dumpsys package "$pkg" | grep -F 'versionCode=1399'
for item in saves/Example/level.dat mods/example.jar shaderpacks/example.zip options.txt; do
  adb shell "cat '$base/files/instances/1.21.1-fabric/$item'" |grep fixture
done
test "$uid" = "$(adb shell stat -c %u "$base" | tr -d '\r')"
echo "Android rejected a different signer. Upgrade preserved app UID and four private file fixtures."
