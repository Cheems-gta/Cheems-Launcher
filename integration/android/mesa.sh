#!/usr/bin/env bash
set -euo pipefail
root=$1/FCL/src/main
abi=$2
case "$abi" in
 arm64-v8a) expected=4038d4c8d04a0aa41fb8683286010eeddd2fd0b892926c4e09806e0f971373c1 ;;
 x86_64) expected=140540eb2dffafb01697c21beadeddffeed956fccf99ca9ebc28e12fd9879a91 ;;
 *) exit 2;;
esac
url="https://raw.githubusercontent.com/ZalithLauncher/ZalithLauncher2/38c3e644389bd7f6659ec62c0234910e9d63f768/ZalithLauncher/src/main/jniLibs/$abi/libOSMesa_8.so"
lib="$root/jniLibs/$abi/libOSMesa_8.so"
curl -fsSL --retry 3 --proto '=https' --max-time 180 "$url" -o "$lib"
echo "$expected  $lib" |sha256sum -c -
mkdir -p "$root/assets/licenses/cheems-mesa"
cp runtime/licenses/mesa-23.0.4.rst "$root/assets/licenses/cheems-mesa/"
printf 'Mesa 23.0.4 git-37c5c769a7\nhttps://gitlab.freedesktop.org/mesa/mesa/-/tree/mesa-23.0.4\n%s\n%s\n' "$url" "$expected" >"$root/assets/licenses/cheems-mesa/source.txt"
