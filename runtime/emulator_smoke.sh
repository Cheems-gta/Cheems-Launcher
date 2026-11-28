#!/usr/bin/env bash
# Run only on a fresh CI emulator. No Microsoft account, game files or arbitrary JARs.
set -euo pipefail
pkg=win.cheems.runtimepreview.debug
apk=runtime-host/app_pojavlauncher/build/outputs/apk/debug/app_pojavlauncher-debug.apk
diagnose() {
  code=$?
  if [[ $code != 0 ]]; then
    echo "::group::Android JVM smoke test diagnostics"
    adb shell dumpsys activity activities | tail -100 || true
    adb logcat -d -t 1600 || true
    echo "::endgroup::"
  fi
  exit "$code"
}
trap diagnose EXIT
test -s "$apk"
adb wait-for-device
adb shell input keyevent 82
adb logcat -c
adb install -r "$apk"
adb shell pm clear "$pkg"
adb shell am start -W -n "$pkg/net.kdt.pojavlaunch.CheemsActivity" --ez cheems.ci.probe true
# Result must be written by ProbeMain inside the embedded Android JVM, not the host JVM.
# A successful build, process start or Flutter UI alone cannot satisfy this test.
for attempt in $(seq 1 240); do
  marker="$(adb shell run-as "$pkg" cat cache/cheems-jvm-result.txt 2>/dev/null | tr -d '\r' || true)"
  if printf '%s\n' "$marker" | grep -Fxq CHEEMS_JVM_OK &&
     printf '%s\n' "$marker" | grep -Eq '^Java (1\.8\.|8[.[:space:]])' &&
     printf '%s\n' "$marker" | grep -Eq '^(amd64|x86_64)$'; then
    printf '%s\n' "$marker"
    {
      echo '### Android x86_64 emulator Java 8 smoke test: PASS'
      echo 'The bundled fixed Java program wrote its result inside the app sandbox.'
      echo 'This does not establish Minecraft, OpenGL gameplay, ARM64 or authentication compatibility.'
    } >> "$GITHUB_STEP_SUMMARY"
    exit 0
  fi
  sleep 3
done
echo "::error::The embedded Android Java probe did not produce a verified Java 8 x86_64 result."
exit 1
