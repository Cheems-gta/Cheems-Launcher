#!/usr/bin/env bash
set -eu
adb root
adb wait-for-device
adb shell getconf PAGE_SIZE | tr -d '\r' | grep -Fx "$CHEEMS_TEST_PAGES"
adb install Cheems-Launcher-cheems.21.1.apk

base=/data/user/0/win.cheems.standalone.compatibility
adb shell mkdir -p "$base/files" "$base/shared_prefs"
printf '<map><string name="flutter.selected_game_version">%s</string><boolean name="flutter.game_compatibility_graphics.%s" value="true" /></map>' "$CHEEMS_TEST_VERSION" "$CHEEMS_TEST_VERSION" |
  adb shell -T "cat > '$base/shared_prefs/FlutterSharedPreferences.xml'"
uid=$(adb shell stat -c %u "$base" | tr -d '\r')
tar -cf - -C "$RUNNER_TEMP/demo-data" . | adb shell -T "tar -xf - -C '$base/files' && chown -R $uid:$uid '$base/files' '$base/shared_prefs' && restorecon -RF '$base/files' '$base/shared_prefs'"
adb shell am start -W -n win.cheems.standalone.compatibility/win.cheems.independent.CheemsActivity
python3 host/game-smoke.py
