#!/usr/bin/env bash
# Build runtime files locally for the developer APK. Run from the repository root.
set -euo pipefail

directory="$1"
ndk="$2"
abi="${3:-arm64-v8a}"
case "$abi" in
  arm64-v8a)
    target=aarch64
    archive=arm64
    sha=8d41ec401ee59f7722df60ed991f81ad146e130452804bfdd8a05d3436f7bbfe
    ;;
  x86_64)
    target=x86_64
    archive=x86_64
    sha=cb88723961f5f9ad63afa1f212eb199816c27cabfd7dc66567bde1d8fb69713b
    ;;
  *) echo "Unsupported device ABI: $abi" >&2; exit 2 ;;
esac
compiler=$(find "$ndk/toolchains/llvm/prebuilt" -name "$target-linux-android26-clang" -print -quit)
test -x "$compiler"
mkdir -p "$directory/jre"
url=https://github.com/AngelAuraMC/angelauramc-openjdk-build/releases/download/download_jre21
curl -fLsS --retry 2 --max-time 180 "$url/jre21-android-$archive.tar.xz" -o "$directory/jre.tar.xz"
printf '%s  %s\n' "$sha" "$directory/jre.tar.xz" | sha256sum -c
tar -xJf "$directory/jre.tar.xz" -C "$directory/jre"
bash runtime/stage-graphics.sh "$directory" "$abi" device
bash runtime/build-glfw.sh "$directory" "$ndk" "$abi"
"$compiler" -std=c11 -Wall -Wextra -Werror -shared -fPIC runtime/mesa-properties.c -landroid -Wl,-soname,libcutils.so -o "$directory/graphics/libcutils.so"
python3 runtime/build-forge.py "$directory"
# Keep experimental renderer routing out of regular builds until device sign-off.
terrain=()
if [[ "${LAB:-false}" == true ]]; then
  terrain=(-DCHEEMS_TERRAIN_LAB=1)
  bash runtime/lab-passes/build.sh "$directory/cheems-passes.jar"
fi
"$compiler" "${terrain[@]}" -I"$directory" -std=c11 -Wall -Wextra -Werror -shared -fPIC runtime/bridge.c runtime/window.c   -landroid -llog -ldl -o "$directory/libcheemsprobe.so"
