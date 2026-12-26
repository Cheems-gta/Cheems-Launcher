#!/usr/bin/env bash
# Fetch unmodified Maven Central binaries and their corresponding LGPL sources.
set -euo pipefail
lib="$1/libs"
notices="$1/src/main/assets/notices"
mkdir -p "$lib" "$notices"
artifact() {
  local id="$1" ext="$2" digest="$3" dst="$4" file
  file="$id-0.0.9$ext"
  for host in maven-central.storage-download.googleapis.com repo.maven.apache.org; do
    if curl --proto '=https' -fsSL --max-time 60 --retry 1 "https://$host/maven2/top/fifthlight/touchcontroller/$id/0.0.9/$file" -o "$dst"; then break; fi
  done
  echo "$digest  $dst" | sha256sum -c -
}
artifact proxy-client .jar 7c1e070211e5786e8755be278b6e3597191c1e416e43bb1727f6aa3bff24ba86 "$lib/client.jar"
artifact proxy-client-android .aar afefe4fe5dfee837219eebf16dc35f9c9b84d7bd6565b68418f17a9c4d8b94c0 "$lib/client.aar"
# Only the layout classes. No vibration permission or native libraries.
unzip -p "$lib/client.aar" classes.jar > "$lib/client-android.jar"
artifact proxy-client -sources.jar 77c23284d848678deef80de7431d635d25334921bbdf6a0287a6edf705345512 "$notices/proxy-client-sources.zip"
artifact proxy-client-android -sources.jar be3bff5ce48774ea916ef71e375ca9b539c04d3c54b7c8019525fd0fe658c79d "$notices/proxy-client-android-sources.zip"
