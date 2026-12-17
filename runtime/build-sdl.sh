#!/usr/bin/env bash
set -euo pipefail
dir=$1 abi=$2 ndk=$3
curl --proto '=https' -fsSL --retry 3 https://codeload.github.com/libsdl-org/SDL/tar.gz/refs/tags/release-3.4.2 -o "$dir/sdl.tgz"
echo "515ee4ad6e910e0ad8d8bbccb24ac52dd16c419e23eea3fb83541d20130c7aaa  $dir/sdl.tgz" | sha256sum -c -
tar xf "$dir/sdl.tgz" -C "$dir"
source="$dir/SDL-release-3.4.2"
cp runtime/{cheems-sdl.c,glfw-surface.h} "$source/src/video/"
sed -i '/^static VideoBootStrap \*bootstrap\[\] = {/i extern VideoBootStrap Cheems_bootstrap;' "$source/src/video/SDL_video.c"
sed -i '/^static VideoBootStrap \*bootstrap\[\] = {/a\    \&Cheems_bootstrap,' "$source/src/video/SDL_video.c"
sed -i '/^  global:/a\    cheemsAttachSDL;' "$source/src/dynapi/SDL_dynapi.sym"
cmake -S "$source" -B "$dir/sdl-build" \
  -DCMAKE_TOOLCHAIN_FILE="$ndk/build/cmake/android.toolchain.cmake" \
  -DANDROID_ABI="$abi" -DANDROID_PLATFORM=26 -DCMAKE_BUILD_TYPE=Release \
  -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TEST_LIBRARY=OFF -DSDL_ANDROID_JAR=OFF \
  -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF -DSDL_VULKAN=OFF -DSDL_CAMERA=OFF -DSDL_HIDAPI=OFF
cmake --build "$dir/sdl-build" --target SDL3-shared --parallel 4
cp -L "$dir/sdl-build/libSDL3.so" "$dir/graphics/libSDL3.so"
readelf -Ws "$dir/graphics/libSDL3.so" > "$dir/symbols"
grep 'GLOBAL.*cheemsAttachSDL' "$dir/symbols"
curl --proto '=https' -fsSL --retry 3 "https://raw.githubusercontent.com/AngelAuraMC/Amethyst-Android/9423d6054115767b56de7ed0b83ed18fc1eba3c2/app_pojavlauncher/libs/spirv-cross-natives.aar" -o "$dir/spvc.aar"
echo "7d3614880b8ae3019a21706045743af692d05711394f9cdaea58437bf07eeaee  $dir/spvc.aar" | sha256sum -c -
unzip -p "$dir/spvc.aar" "jni/$abi/libspirv-cross-c-shared.so" > "$dir/graphics/libspirv-cross-c-shared.so"
