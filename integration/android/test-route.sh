#!/usr/bin/env bash
set -euo pipefail
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
json="$out/android-json.jar"
for domain in maven-central.storage-download.googleapis.com repo.maven.apache.org repo1.maven.org; do
  if curl -fsSL --retry 1 --max-time 60 "https://$domain/maven2/com/vaadin/external/google/android-json/0.0.20131108.vaadin1/android-json-0.0.20131108.vaadin1.jar" -o "$json"; then break; fi
done
echo "dfb7bae2f404cfe0b72b4d23944698cb716b7665171812a0a4d0f5926c0fac79  $json" | sha256sum -c -
javac --release 17 -d "$out" -cp "$json" host/java/{GameProfiles,QuiltProfiles25,VerifiedLegacy,OrnithePins,SnapshotFabric,ShaderPacks,ModLibrary,FabricImportCheck,ModIdentityCheck,DocumentArchive}.java integration/android/{InstanceRoute,RouteTest,MiniatureCompat}.java
java -ea -Djava.io.tmpdir="$out" -cp "$out:$json" win.cheems.independent.RouteTest
