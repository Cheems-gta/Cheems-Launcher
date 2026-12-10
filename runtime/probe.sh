#!/usr/bin/env bash
set -euo pipefail

adb install app/build/outputs/apk/debug/app-debug.apk
adb install app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk
# The pinned JRE and bridge are staged only in this disposable emulator.
adb shell run-as win.cheems.independent mkdir -p files/java-probe
tar -cf - -C "$RUNNER_TEMP/cheems-probe" jre classes graphics libraries libcheemsprobe.so |
  adb shell -T run-as win.cheems.independent tar -xf - -C files/java-probe
timeout 120 adb shell am instrument -w -e java-probe true   win.cheems.independent.test/win.cheems.independent.PadCheck | tee "$RUNNER_TEMP/cheems-java-result"
if ! grep -Fx 'INSTRUMENTATION_RESULT: result=CHEEMS_LWJGL_MOBILEGLUES_OK' "$RUNNER_TEMP/cheems-java-result"; then
  adb shell run-as win.cheems.independent cat files/java-probe/graphics/failure.txt || true
  adb shell run-as win.cheems.independent cat files/java-probe/graphics/native-failure.txt || true
  exit 1
fi

adb shell am force-stop win.cheems.independent
timeout 120 adb shell am instrument -w -e client-check true \
  win.cheems.independent.test/win.cheems.independent.PadCheck | tee "$RUNNER_TEMP/cheems-client-result"
grep -Fx 'INSTRUMENTATION_RESULT: result=CHEEMS_CLIENT_MAIN_REACHED' "$RUNNER_TEMP/cheems-client-result"
