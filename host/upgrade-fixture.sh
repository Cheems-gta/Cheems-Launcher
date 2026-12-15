#!/usr/bin/env bash
# Two builds of Cheems on a disposable emulator. Use an ephemeral signing key,
# never any production credentials. Test artifacts only contain screenshots.
set -euo pipefail
dir="$RUNNER_TEMP/previous"
gh run download 49506838159 -n Cheems-Launcher-cheems.37 -D "$dir"
(cd "$dir" && sha256sum -c SHA256SUMS)
tools=$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)
key="$RUNNER_TEMP/fixture.p12"
keytool -genkeypair -storetype PKCS12 -alias fixture -keystore "$key" -storepass disposable -keyalg RSA -keysize 2048 -validity 2 -dname 'CN=Cheems Integration Test'
apk=Cheems-Launcher-cheems.37.apk
sign_fixture() {
  "$tools/apksigner" sign --ks "$key" --ks-pass pass:disposable --v4-signing-enabled false --alignment-preserved true --out "$2" "$1"
  "$tools/apksigner" verify "$2"
}
sign_fixture "$dir/$apk" previous.apk
sign_fixture "$apk" next.apk
"$tools/aapt" dump badging previous.apk | head -1 || true
"$tools/aapt" dump badging next.apk | head -1 || true
