#!/usr/bin/env bash
# Reuse this ABI's Cheems bridge after the Java 21 archive is sealed.
set -euo pipefail
dir="$1"
abi="$2"
ndk="$3"
case "$abi" in
  arm64-v8a) triple=aarch64-linux-android; arch=arm64; sha=d3eb7afe2240c26728a1bb440502c5f18ac3883e932d202dd7f0c9bcbbce4c37 ;;
  x86_64) triple=x86_64-linux-android; arch=x86_64; sha=7fca862ee1b2d5fe23cd9c9c3d9b7ad3c241947ad1a6cc9464ef2e674867105d ;;
  *) exit 2 ;;
esac
curl -fsSL --retry 3 --max-time 180 "https://github.com/AngelAuraMC/angelauramc-openjdk-build/releases/download/download_jre25/jre25-android-$arch.tar.xz" -o "$dir/java25.tar.xz"
echo "$sha  $dir/java25.tar.xz" | sha256sum -c -
# HotSpot 25 links against the Android NDK C++ runtime, unlike 21.
cp "$ndk/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/$triple/libc++_shared.so" "$dir/graphics/"
mv "$dir/jre" "$dir/jre21"
mkdir "$dir/jre"
tar -xJf "$dir/java25.tar.xz" -C "$dir/jre"
curl -fsSL --retry 3 --max-time 120 'https://raw.githubusercontent.com/AngelAuraMC/Amethyst-Android/9423d6054115767b56de7ed0b83ed18fc1eba3c2/app_pojavlauncher/libs/lwjgl-3.4.1-natives-release.aar' -o "$dir/lwjgl.aar"
echo "ccb9c7abe942cd40a0490637ca70756a259a40ec1257a515d3343c2f536503c0  $dir/lwjgl.aar" | sha256sum -c -
for component in liblwjgl.so liblwjgl_opengl.so liblwjgl_stb.so liblwjgl_tinyfd.so libfreetype.so libshaderc.so; do
  unzip -p "$dir/lwjgl.aar" "assets/components/lwjgl-3.4.1-natives/$abi/$component" > "$dir/graphics/$component"
done

bash runtime/build-sdl.sh "$dir" "$abi" "$ndk"
