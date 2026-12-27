#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tools="$ANDROID_HOME/build-tools/36.0.0"
platform="$ANDROID_HOME/platforms/android-36/android.jar"
mkdir -p out/{classes,dex}
"$tools/aapt2" compile --dir res -o out/resources.zip
"$tools/aapt2" link -I "$platform" --manifest AndroidManifest.xml -o out/base.apk out/resources.zip
javac -encoding UTF-8 --release 8 -classpath "$platform" -d out/classes src/*.java
"$tools/d8" --release --min-api 26 --lib "$platform" --output out/dex out/classes/win/cheems/updater/*.class
(cd out/dex; zip -q -X ../base.apk classes.dex)
"$tools/zipalign" -f 4 out/base.apk out/helper.apk
"$tools/aapt2" dump badging out/helper.apk |head -n 18
(cd out; sha256sum helper.apk >SHA256SUMS)
