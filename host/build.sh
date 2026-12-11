#!/usr/bin/env bash
set -euo pipefail
: "${CHEEMS_MICROSOFT_CLIENT_ID:?Cheems public application ID required}"
project="$1"
flutter create --platforms=android --org win.cheems --project-name standalone --no-pub "$project"
cp -r cheems_ui/{lib,assets} "$project/"
cp cheems_ui/pubspec.{yaml,lock} "$project/"
main="$project/android/app/src/main"
cp host/AndroidManifest.xml "$main/AndroidManifest.xml"
mkdir -p "$main/java/win/cheems/independent" "$main/assets/runtime"
cp host/java/*.java "$main/java/win/cheems/independent/"
cp host/launcher.webp "$main/res/drawable/cheems_launcher.webp"
python3 - "$project" <<'PY'
import sys
from pathlib import Path
app = Path(sys.argv[1]) / "android/app/build.gradle.kts"
s = app.read_text().replace("minSdk = flutter.minSdkVersion", "minSdk = 26").replace(
    'applicationId = "win.cheems.standalone"', 'applicationId = "win.cheems.standalone.compatibility"')
assert 'applicationId = "win.cheems.standalone.compatibility"' in s
assert 'minSdk = 26' in s
app.write_text(s)
PY
ndk="${ANDROID_NDK_LATEST_HOME:-$ANDROID_NDK_HOME}"
for abi in arm64-v8a x86_64; do
  dir="$RUNNER_TEMP/runtime-$abi"
  bash runtime/build-device-runtime.sh "$dir" "$ndk" "$abi"
  python3 runtime/package-runtime.py "$dir" "$main/assets/runtime/$abi.zip"
done
cd "$project"
flutter pub get
flutter build apk --release --target-platform android-arm64,android-x64 \
  --build-name 1.3.5.0-cheems.21.1 --build-number 1372 \
  --dart-define=BUILD_SHA=cheems211 --dart-define=CHEEMS_EMBEDDED_RUNTIME=true \
  --dart-define=CHEEMS_MICROSOFT_CLIENT_ID="$CHEEMS_MICROSOFT_CLIENT_ID"
