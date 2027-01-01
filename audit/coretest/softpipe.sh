#!/usr/bin/env bash
# Standalone, data-only FCL v1 renderer plugin. No launcher classes or account access.
set -euo pipefail
abi=x86_64
out="$RUNNER_TEMP/cheems-softpipe"
tools=$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)
platform=$(find "$ANDROID_HOME/platforms" -name android.jar | sort -V | tail -1)
mkdir -p "$out/lib/$abi" "$out/assets"
cp runtime/licenses/mesa-23.0.4.rst "$out/assets/"
cd "$out"
source_url=https://raw.githubusercontent.com/ZalithLauncher/ZalithLauncher2/38c3e644389bd7f6659ec62c0234910e9d63f768/ZalithLauncher/src/main/jniLibs/$abi/libOSMesa_8.so
lib=lib/$abi/libOSMesa_8.so
curl -fsSL --proto '=https' --retry 3 --max-time 160 "$source_url" -o "$lib"
echo "140540eb2dffafb01697c21beadeddffeed956fccf99ca9ebc28e12fd9879a91  $lib" |sha256sum -c -
printf 'Mesa 23.0.4, unmodified Android library\n%s\n%s\n' "$source_url" https://gitlab.freedesktop.org/mesa/mesa/-/tree/mesa-23.0.4 > assets/source.txt
cat >AndroidManifest.xml <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
 package="win.cheems.corelab.softpipe" android:versionCode="1" android:versionName="1">
 <uses-sdk android:minSdkVersion="26" android:targetSdkVersion="35"/>
 <application android:hasCode="false" android:extractNativeLibs="true" android:label="Cheems Lab Softpipe">
  <meta-data android:name="fclPlugin" android:value="true"/>
  <meta-data android:name="renderer" android:value="Cheems Softpipe:libOSMesa_8.so:libEGL.so"/>
  <meta-data android:name="des" android:value="Mesa 23.0.4 software rasterizer, x86_64 lab"/>
  <meta-data android:name="boatEnv" android:value="GALLIUM_DRIVER=softpipe"/>
  <meta-data android:name="pojavEnv" android:value="POJAV_RENDERER=custom_gallium:GALLIUM_DRIVER=softpipe:LIBGL_ALWAYS_SOFTWARE=1:LIB_MESA_NAME=libOSMesa_8.so"/>
  <activity android:name="android.app.Activity" android:exported="true">
   <intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.DEFAULT"/></intent-filter>
  </activity>
 </application>
</manifest>
XML
"$tools/aapt2" link --manifest AndroidManifest.xml -I "$platform" -A assets -o plugin.apk
zip -q plugin.apk "$lib"
"$tools/zipalign" -f 4 plugin.apk aligned.apk
keytool -genkeypair -keystore test.jks -storepass android -keypass android -alias lab -keyalg RSA -keysize 2048 -validity 30 -dname "CN=Cheems Emulator Only"
"$tools/apksigner" sign --ks test.jks --ks-pass pass:android --out renderer.apk aligned.apk
"$tools/apksigner" verify renderer.apk
