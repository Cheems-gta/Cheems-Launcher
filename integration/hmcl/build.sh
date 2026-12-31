#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$1" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
test "$(git -C "$repo" rev-parse HEAD)" = 6285800929141c1bdb559804e832ab5467e6d3f8
# Only use a disposable checkout. Leave all upstream projects, asset generators and dependencies intact.
for tree in main test; do
  dest="$repo/HMCLCore/src/$tree/java/win/cheems/core"
  mkdir -p "$dest"
  name=CheemsCore
  if [[ $tree == test ]]; then name=CheemsCoreTest; fi
  cp "$here/$name.java" "$dest/"
done
cd "$repo"
bash gradlew --no-daemon --max-workers=2 --init-script "$here/distribution.gradle" :HMCLCore:cheemsRuntime :HMCLCore:test \
  --tests 'win.cheems.core.*' --tests 'org.jackhuang.hmcl.game.*'
