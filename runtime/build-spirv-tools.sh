#!/usr/bin/env bash
# SPV$Functions in the 3.4.3 shaderc binding requires the complete SPIRV-Tools
# C API. Android's bundled shaderc exports only the symbols it uses internally.
set -euo pipefail
dir=$1 abi=$2 ndk=$3
src="$dir/spirv-tools"
headers=ad9184e76a66b1001c29db9b0a3e87f646c64de0
curl --proto '=https' -fsSL --retry 3 https://codeload.github.com/KhronosGroup/SPIRV-Tools/tar.gz/refs/tags/v2026.2 -o "$dir/spirv-tools.tgz"
echo "b4390652e64ab188eede9d556cf183b3c1c4be44d4fcd104b0d4af3bea2712d1  $dir/spirv-tools.tgz" | sha256sum -c -
mkdir -p "$src/external/spirv-headers"
tar xf "$dir/spirv-tools.tgz" --strip-components=1 -C "$src"
grep -q "'spirv_headers_revision': '$headers'" "$src/DEPS"
curl --proto '=https' -fsSL --retry 3 "https://codeload.github.com/KhronosGroup/SPIRV-Headers/tar.gz/$headers" -o "$dir/spirv-headers.tgz"
echo "b5b7eba62453eb8c6f6a5fbf7155b71cde693bafe9cd5f03b79ed8c714816afe  $dir/spirv-headers.tgz" | sha256sum -c -
tar xf "$dir/spirv-headers.tgz" --strip-components=1 -C "$src/external/spirv-headers"
cmake -S "$src" -B "$dir/spirv-build" \
    -DCMAKE_TOOLCHAIN_FILE="$ndk/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI="$abi" -DANDROID_PLATFORM=26 -DANDROID_STL=c++_shared \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS_RELEASE="-O1 -DNDEBUG" \
    -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-z,max-page-size=16384" \
    -DSPIRV_SKIP_EXECUTABLES=ON -DSPIRV_SKIP_TESTS=ON -DSPIRV_WERROR=OFF
cmake --build "$dir/spirv-build" --target SPIRV-Tools-shared --parallel 4
so=libSPIRV-Tools-shared.so
cp -L "$dir/spirv-build/source/$so" "$dir/graphics/$so"
# Verify dynamic exports, not debug symbols or strings from the static table.
nm -D --defined-only "$dir/graphics/$so" | awk '{print $NF}' > "$dir/spirv-symbols"
while read -r symbol; do
    grep -Fxq "$symbol" "$dir/spirv-symbols" || { echo "Missing SPIRV-Tools export: $symbol" >&2; exit 1; }
done < runtime/lwjgl-spv-3.4.3.txt
echo "Verified SPIRV-Tools C exports for $abi"
