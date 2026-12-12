#!/usr/bin/env bash
set -euo pipefail
# Run at repository root with the pinned archive from android-fcl-preview-download.
archive=${1:?Expected the Cheems .17 source archive}
dest=${2:?Expected a new working directory}
echo "ebea9fd13aef81231be360608ce4c9b5b298be5f10fb47a603891b8f8a548892  $archive" | sha256sum -c -
mkdir "$dest"
tar xzf "$archive" -C "$dest"
for patch in stability/cheems18.patch stability/runtime.patch; do
    (cd "$dest" && git apply -) < "$patch"
done
java="$dest/FCL/src/main/java"
mkdir -p "$java/win/cheems/independent"
cp host/java/{GameExitReport,GameCrashAnalysis,NativeCrashTrace}.java "$java/win/cheems/independent/"
cp stability/java/*.kt "$java/com/tungsten/fcl/activity/"
# Share the current sidebar assets and common code. The excluded modules have
# backend-specific logic in the pinned host (setup, catalog, layout and launch).
for file in cheems_ui/lib/*.dart; do
    case "${file##*/}" in
        main.dart|build_info.dart|catalog.dart|control_layout.dart|fcl_backend.dart|game_launch_plan.dart|mod_center.dart|start_game_button.dart) continue ;;
    esac
    cp "$file" "$dest/cheems_ui/lib/"
done
cp -R cheems_ui/assets/. "$dest/cheems_ui/assets/"
