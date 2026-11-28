#!/usr/bin/env bash
set -euo pipefail
dir=runtime-host/app_pojavlauncher/src/main/assets/cheems-jre17
mkdir -p "$dir"
base=https://github.com/AngelAuraMC/angelauramc-openjdk-build/releases/download/download_jre17
fetch() {
  local abi="$1" arch="$2" hash="$3"
  curl --fail --location --retry 3 --connect-timeout 20 --max-time 300 "$base/jre17-android-$arch.tar.xz" -o "$dir/$abi.tar.xz"
  printf '%s  %s\n' "$hash" "$dir/$abi.tar.xz" | sha256sum --check
  printf '%s' "$hash" > "$dir/$abi.sha256"
}
fetch arm64-v8a arm64 e162c860fe05ee4a4e4af7606437419879f6c748386a7b09fa77d10db6a64091
fetch x86_64 x86_64 893e27d2aed8b40407f29fe939e2a0f193e5d55f72892a303db634b0808a2b61
