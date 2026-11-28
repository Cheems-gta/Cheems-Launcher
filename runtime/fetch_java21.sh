#!/usr/bin/env bash
set -euo pipefail
dir=runtime-host/app_pojavlauncher/src/main/assets/cheems-jre21
mkdir -p "$dir"
base=https://github.com/AngelAuraMC/angelauramc-openjdk-build/releases/download/download_jre21
fetch() {
  local abi="$1" arch="$2" hash="$3"
  curl --fail --location --retry 3 --connect-timeout 20 --max-time 300 "$base/jre21-android-$arch.tar.xz" -o "$dir/$abi.tar.xz"
  printf '%s  %s\n' "$hash" "$dir/$abi.tar.xz" | sha256sum --check
  printf '%s' "$hash" > "$dir/$abi.sha256"
}
fetch arm64-v8a arm64 8d41ec401ee59f7722df60ed991f81ad146e130452804bfdd8a05d3436f7bbfe
fetch x86_64 x86_64 cb88723961f5f9ad63afa1f212eb199816c27cabfd7dc66567bde1d8fb69713b
