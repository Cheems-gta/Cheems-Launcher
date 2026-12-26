#!/usr/bin/env bash
set -euo pipefail
: "${CHEEMS_MICROSOFT_CLIENT_ID:?Cheems public application ID required}"
project="$1"
flutter create --platforms=android --org win.cheems --project-name standalone --no-pub "$project"
cp -r cheems_ui/{lib,assets} "$project/"
cp cheems_ui/pubspec.{yaml,lock} "$project/"
main="$project/android/app/src/main"
mkdir -p "$main/res/xml"
cp host/update_paths.xml "$main/res/xml/"
cp host/AndroidManifest.xml "$main/AndroidManifest.xml"
mkdir -p "$main/java/win/cheems/independent" "$main/assets/runtime"
cp host/java/*.java "$main/java/win/cheems/independent/"
mkdir -p "$main/java/org/jackhuang/hmcl/game" "$main/assets/notices"
cp host/hmcl/*.java "$main/java/org/jackhuang/hmcl/game/"
cp host/hmcl/LICENSE "$main/assets/notices/HMCL-LICENSE"
cp host/hmcl/README.md "$main/assets/notices/HMCL.md"
cp LICENSE "$main/assets/notices/Cheems-LICENSE"
bash host/touch-libs.sh "$project/android/app"
cp host/notices/* "$main/assets/notices/"
cp host/cheems_mark.xml "$main/res/drawable/cheems_mark.xml"
python3 - "$project" <<'PY'
import sys
from pathlib import Path
app = Path(sys.argv[1]) / "android/app/build.gradle.kts"
s = app.read_text().replace("minSdk = flutter.minSdkVersion", "minSdk = 26").replace(
    'applicationId = "win.cheems.standalone"', 'applicationId = "win.cheems.launcher.autonomous.stable"')
assert 'applicationId = "win.cheems.launcher.autonomous.stable"' in s
assert 'minSdk = 26' in s
s += '\ndependencies { implementation("com.google.protobuf:protobuf-javalite:4.33.5"); implementation(files("libs/client.jar","libs/client-android.jar")); implementation("org.jetbrains.kotlin:kotlin-stdlib:2.4.20") }\n'
s += """
android {
    buildTypes.getByName("release") {
        proguardFiles("cheems.pro")
    }
}
"""
(app.parent/"cheems.pro").write_text("-keep class top.fifthlight.touchcontroller.proxy.** { *; }\n-keep class org.jackhuang.hmcl.game.** { *; }\n-keep class win.cheems.independent.** { *; }\n")
app.write_text(s)
PY
ndk="${ANDROID_NDK_LATEST_HOME:-$ANDROID_NDK_HOME}"
bash runtime/build-lwjglx.sh "$RUNNER_TEMP/legacy"
for abi in arm64-v8a x86_64; do
  dir="$RUNNER_TEMP/runtime-$abi"
  bash runtime/build-device-runtime.sh "$dir" "$ndk" "$abi"
  cp "$RUNNER_TEMP/legacy/"{lwjglx,legacy-pack}.jar "$dir/"
  python3 runtime/package-runtime.py "$dir" "$main/assets/runtime/$abi.zip"
  bash runtime/java25.sh "$dir" "$abi" "$ndk"
  cp "$ndk/NOTICE" "$main/assets/notices/NDK-NOTICE"
  python3 runtime/package-runtime.py "$dir" "$main/assets/runtime/$abi-25.zip"
  sha256sum "$main/assets/runtime/$abi-25.zip" | cut -d' ' -f1 > "$main/assets/runtime/$abi-25.zip.sha256"
  sha256sum "$main/assets/runtime/$abi.zip" | cut -d' ' -f1 > "$main/assets/runtime/$abi.zip.sha256"
done
cd "$project"
flutter pub get
flutter build apk --release --target-platform android-arm64,android-x64 \
  --build-name 1.3.9.22-cheems.39.22 --build-number 1426 \
  --dart-define=BUILD_SHA="${GITHUB_SHA:-local}" --dart-define=CHEEMS_EMBEDDED_RUNTIME=true \
  --dart-define=CHEEMS_MICROSOFT_CLIENT_ID="$CHEEMS_MICROSOFT_CLIENT_ID"
