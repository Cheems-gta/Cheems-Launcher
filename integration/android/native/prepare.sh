#!/bin/bash
# Isolated lab build only. Keep the downloaded files outside the project tree.
set -euo pipefail
src=$1
abi=$2
case "$abi" in
  arm64-v8a) cpu=aarch64; lwjgl=arm64;;
  x86_64) cpu=x86_64; lwjgl=x64;;
  *) exit 2;;
esac
dst=$(mktemp -d)
trap 'rm -rf "$dst"' EXIT
for v in 3.3.3 3.4.1; do
  gh run download 53143349722 -n "core-lwjgl-$v-$lwjgl" -D "$dst/$v"
done
gh run download 53143637506 -n "core-mesa-$cpu" -D "$dst/mesa"
gh run download 53143841616 -n "core-jre-ft-$cpu" -D "$dst/ft"
gh run download 53143022446 -n "core-jre21-$cpu" -D "$dst/jdk"
python3 integration/android/native/stage.py "$src" "$abi" "$dst"
