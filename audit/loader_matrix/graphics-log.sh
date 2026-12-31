#!/usr/bin/env bash
# Only disposable Lab installations on the isolated CI emulator.
set -eu
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
base=/data/user/0/win.cheems.launcher.lab/files
adb logcat -d -s CheemsRenderer:I | tail -32
adb logcat -d -b crash | grep -E 'Fatal signal|Abort message|#[0-9]+ pc ' | head -40 || true
adb shell "cat $base/cheems-runtime-*/mg*/latest.log $base/cheems-runtime-*/mobileglues/latest.log" 2>/dev/null |
  grep -iE 'multidraw|gl_version|renderer|glsl|unsupported|failed|error' | cut -c1-220 | tail -40 || true
adb shell "tail -350 $base/instances/*/logs/latest.log" |
  grep -Ei 'sodium|iris|rubidium|oculus|shader|gl_max|renderer|Cheems Lab supplied|joined the game|stopping server' | cut -c1-240 | tail -42 || true
if [[ "${STAGE:-}" == seed ]]; then
  mkdir -p fixture
  adb exec-out "cd $base/instances/1.21.1/saves && tar cf - 'New World'" > fixture/world.tar
  tar tf fixture/world.tar | grep -x 'New World/level.dat'
  sha256sum fixture/world.tar | tee fixture/checksum
fi
# Only inspect the disposable offline test device.
if [[ "${STAGE:-}" == reopen ]]; then
  adb shell "tail -2000 $base/instances/*/logs/latest.log" |
    grep -Ei 'Caused by:|ClassCastException|ConcurrentModificationException|ClassMetadataNotFoundException|Unsupported class file major|ShaderCompileException|Program link log|GL_INVALID_|Unable to compile|OutOfMemoryError|\[Render thread/FATAL\]' |
    cut -c1-260 | sort -u | head -30 || true
fi
