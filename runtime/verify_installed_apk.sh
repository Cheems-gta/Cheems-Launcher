#!/usr/bin/env bash
# Compare the standalone APK to the bytes the selected Android device installed.
set -euo pipefail
apk="${1:?Usage: bash runtime/verify_installed_apk.sh path/to/candidate.apk}"
package=win.cheems.runtimepreview.debug
test -s "$apk"
local_sum="$(sha256sum < "$apk")"
local_size="$(wc -c < "$apk")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# Never treat a partial ADB stream as a successfully read APK.
# Retry transport failures only; a complete transfer with a different hash fails.
for attempt in 1 2 3; do
    rm -f "$tmp/base.apk"
    if timeout 30 adb wait-for-device &&
       [[ "$(timeout 10 adb get-state 2>/dev/null || true)" == device ]] &&
       installed="$(timeout 20 adb shell pm path --user current "$package" | tr -d '\r')"; then
        if [[ "$installed" != package:/*/base.apk || "$installed" == *$'\n'* ]]; then
            echo "Expected one installed base APK for $package" >&2
            exit 1
        fi
        if timeout 180 adb pull "${installed#package:}" "$tmp/base.apk" && [[ -f "$tmp/base.apk" ]]; then
            remote_size="$(wc -c < "$tmp/base.apk")"
            installed_sum="$(sha256sum < "$tmp/base.apk")"
            if [[ "$installed_sum" == "$local_sum" && "$remote_size" == "$local_size" ]]; then
                printf 'Installed APK SHA-256: %s\n' "${installed_sum%% *}"
                exit 0
            fi
            if [[ "$(timeout 10 adb get-state 2>/dev/null || true)" == device ]]; then
                echo "Installed APK differs from the candidate APK (local size $local_size, read size $remote_size)" >&2
                exit 1
            fi
        fi
    fi
    echo "ADB transport unavailable or interrupted (attempt $attempt/3); APK bytes not verified" >&2
    if [[ "$attempt" != 3 ]]; then sleep 5; fi
done
echo "Unable to verify the installed APK: ADB transport failed" >&2
exit 1
