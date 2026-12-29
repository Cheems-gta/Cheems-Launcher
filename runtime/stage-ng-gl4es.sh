#!/usr/bin/env bash
set -euo pipefail
staging="$1"
abi="$2"
# Lab 119 failed before the menu on both 1.16.5 shader routes. Keep this
# standalone MIT library only for an explicitly requested diagnostic build.
if [[ "${LAB:-false}" == true && "${NG_GL4ES_TEST:-false}" == true && "${3:-probe}" == device ]]; then
  curl -fsSL --retry 3 --max-time 100 \
    https://raw.githubusercontent.com/FCL-Team/FoldCraftLauncher/07e0ebffcbf06a9c59e70a775ef411c75b5f8ecd/FCL/libs/NG-GL4ES-release.aar \
    -o "$staging/ng.aar"
  echo "b2ce8c0e3a45ce89370a49b8b071e151e319152d84b1c68ca2ac4258360cbf7b  $staging/ng.aar" | sha256sum -c -
  unzip -p "$staging/ng.aar" "jni/$abi/libng_gl4es.so" > "$staging/graphics/libng_gl4es.so"
elif [[ -e "$staging/graphics/libng_gl4es.so" ]]; then
  echo "Unexpected NG-GL4ES in staging. Rebuild in a clean directory." >&2
  exit 1
fi
