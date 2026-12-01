#!/usr/bin/env bash
# Candidate-only acceptance on a fresh disposable Android 12+ CI emulator.
# No manual domain approval, permission override, real account or OAuth code.
set -euo pipefail
pkg=win.cheems.runtimepreview.debug
host="${CHEEMS_AUTH_HOST:?Missing registered callback hostname}"
[[ "$host" =~ ^[a-z0-9.-]+$ ]] || exit 2
apk=runtime-host/app_pojavlauncher/build/outputs/apk/debug/app_pojavlauncher-debug.apk
adb wait-for-device
adb install -r "$apk"
bash runtime/verify_installed_apk.sh "$apk"
verified=0
for attempt in $(seq 1 36); do
  state="$(adb shell pm get-app-links "$pkg" | tr -d '\r')"
  if printf '%s\n' "$state" | awk -v domain="$host" '$1 == domain ":" && $2 == "verified" && NF == 2 {found=1} END {exit !found}'; then
    verified=1
    break
  fi
  sleep 5
done
if [[ "$verified" != 1 ]]; then
  printf '%s\n' "$state"
  echo "::error::Android did not automatically verify the registered callback on a fresh install"
  exit 1
fi
# No package/component override: the Android resolver must independently pick
# the callback rather than the browser. This URL has no login parameters.
resolved="$(adb shell cmd package resolve-activity --brief --user 0 -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d "https://$host/oauth/callback" | tr -d '\r')"
printf '%s\n' "$resolved"
if ! printf '%s\n' "$resolved" | grep -Fxq "$pkg/com.linusu.flutter_web_auth_2.CallbackActivity"; then
  echo "::error::Verified domain did not resolve to the expected callback Activity"
  exit 1
fi
echo "CHEEMS_AUTOMATIC_APP_LINK_VERIFIED"
