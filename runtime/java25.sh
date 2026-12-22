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
bash runtime/build-spirv-tools.sh "$dir" "$abi" "$ndk"
# Keep the 3.4.1 GLFW library intact. New SDL clients use the matching JNI
# call signatures, with the base library supplying the unchanged entrypoints.
src=https://raw.githubusercontent.com/LWJGL/lwjgl3/3.4.3
curl -fsSL --retry 3 "$src/modules/lwjgl/core/src/generated/c/org_lwjgl_system_JNI.c" -o "$dir/lwjgl-jni.c"
echo "c80e02db34404f4d4a9d38bbf34e6b3ffe59dce62b2a6f08e4fe10b1bf953199  $dir/lwjgl-jni.c" | sha256sum -c -
curl -fsSL --retry 3 "$src/LICENSE.md" -o "$dir/lwjgl-license.md"
echo "4c2f770897d0cfda4d9a65bb4d6d6983dccfd57d4c7eb74ea5ded0762cbc0e75  $dir/lwjgl-license.md" | sha256sum -c -
printf '%s\n' '#include <jni.h>' '#include <stdint.h>' '#define EXTERN_C_ENTER' '#define EXTERN_C_EXIT' '#define UNUSED_PARAMS(a,b) (void)(a); (void)(b);' > "$dir/common_tools.h"
compiler=$(find "$ndk/toolchains/llvm/prebuilt" -name "${triple}26-clang" -print -quit)
"$compiler" -std=gnu11 -shared -fPIC -O1 -Wl,-z,max-page-size=16384 \
    "$dir/lwjgl-jni.c" runtime/lwjgl-memory.c -L"$dir/graphics" \
    -Wl,--no-as-needed -l:liblwjgl.so -Wl,-rpath,'$ORIGIN' -o "$dir/graphics/libcheemslwjgl.so"
readelf -Ws "$dir/graphics/libcheemslwjgl.so" > "$dir/jni-symbols"
grep -q 'GLOBAL.*MemoryUtil_ngetPageSize' "$dir/jni-symbols"
