#!/usr/bin/env bash
# Compare the standalone APK to the bytes the selected Android device installed.
set -euo pipefail
apk="${1:?Usage: bash runtime/verify_installed_apk.sh path/to/candidate.apk}"
package=win.cheems.runtimepreview.debug

test -s "$apk"
installed="$(adb shell pm path --user current "$package" | tr -d '\r')"
if [[ "$installed" != package:/*/base.apk || "$installed" == *$'\n'* ]]; then
    echo "Expected one installed base APK for $package" >&2
    exit 1
fi
local_sum="$(sha256sum < "$apk")"
installed_sum="$(adb exec-out cat "${installed#package:}" | sha256sum)"
if [[ "$installed_sum" != "$local_sum" ]]; then
    echo "Installed APK differs from the candidate APK" >&2
    exit 1
fi
printf 'Installed APK SHA-256: %s\n' "${installed_sum%% *}"
