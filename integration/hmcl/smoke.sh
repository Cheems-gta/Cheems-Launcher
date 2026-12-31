#!/usr/bin/env bash
# Use only a fresh lab instance and the official game demo. No credentials.
set -euo pipefail
runtime=$(cd "${1:?HMCLCore/build/cheems-runtime}" && pwd)
repo=${2:?New test repository}
mode=${3:?vanilla or fabric}
here=$(cd "$(dirname "$0")" && pwd)
classes=$(mktemp -d)
trap 'rm -rf "$classes"' EXIT
javac -cp "$runtime/*" -d "$classes" "$here/InstallSmoke.java" "$here/DemoSmoke.java"
java -cp "$classes:$runtime/*" win.cheems.core.InstallSmoke "$repo" "$mode"
if [[ "$mode" = fabric ]]; then
  fixture=$(mktemp -d "$classes/fixture.XXXXXXXX")
  (cd "$here/../.."; RUNNER_TEMP="$fixture" python3 audit/coretest/iris.py)
  cp -r "$fixture/data/instances/1.21.1-fabric/." "$repo/versions/1.21.1-fabric/"
fi
java -cp "$classes:$runtime/*" win.cheems.core.DemoSmoke "$repo" "1.21.1-$mode"
