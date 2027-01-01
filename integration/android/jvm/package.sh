#!/usr/bin/env bash
# Run on JDK 21. The app loads these into its embedded JRE, never into DEX.
set -eu
out="$2"
mkdir -p "$out/runtime"
cp "$1"/*.jar "$out/runtime/"
cp "$1/LICENSE" "$out/LICENSE"
classes=$(mktemp -d)
trap 'rm -rf "$classes"' EXIT
src=$(dirname "$0")
javac --release 21 -cp "$1/*" -d "$classes" "$src/AndroidResolver.java" "$src/AndroidEntry.java" "$src/ResolverTest.java"
jar cf "$out/runtime/CheemsAndroid.jar" -C "$classes" win/cheems/core
jar cf "$out/bootstrap.jar" -C "$classes" win/cheems/bootstrap/AndroidEntry.class
(cd "$out" && sha256sum bootstrap.jar runtime/*.jar > SHA256SUMS)
if [[ $# -eq 4 ]]; then
    java -cp "$classes" win.cheems.bootstrap.ResolverTest "$out/runtime" "$3" net.minecraft.client.main.Main
    java -cp "$classes" win.cheems.bootstrap.ResolverTest "$out/runtime" "$4" net.fabricmc.loader.impl.launch.knot.KnotClient
fi
