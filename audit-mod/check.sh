#!/usr/bin/env bash
# Arguments are the source checkout and a new scratch directory.
set -euo pipefail
src=$(realpath "$1")
out=$(realpath -m "$2")
mkdir -p "$out"
python3 audit-mod/catalog.py "$src" "$out"
curl -fsSL --retry 2 https://repo.maven.apache.org/maven2/com/vaadin/external/google/android-json/0.0.20131108.vaadin1/android-json-0.0.20131108.vaadin1.jar -o "$out/json.jar"
echo "dfb7bae2f404cfe0b72b4d23944698cb716b7665171812a0a4d0f5926c0fac79  $out/json.jar" |sha256sum -c -
extra=()
if [[ -f "$src/host/java/ModIdentityCheck.java" ]]; then extra+=("$src/host/java/ModIdentityCheck.java");fi
java -m jdk.compiler/com.sun.tools.javac.Main -cp "$out/json.jar" -d "$out/classes" "$src"/host/java/{ModLibrary,GameProfiles,FabricImportCheck,ShaderPacks,DocumentArchive}.java "${extra[@]}" audit-mod/VerifyFiles.java audit-mod/VerifyCollisions.java
java -ea -cp "$out/classes:$out/json.jar" win.cheems.independent.VerifyFiles "$out"
cut -f7 "$out/imports.tsv" |sort|uniq -c
java -ea -cp "$out/classes:$out/json.jar" win.cheems.independent.VerifyCollisions "$out"
