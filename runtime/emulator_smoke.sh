#!/usr/bin/env bash
# Fresh CI emulator only; never authenticates or downloads Minecraft.
set -euo pipefail
major="${1:-8}"
mode="${2:-jvm}"
marker_file=cheems-jvm-result.txt
expected=CHEEMS_JVM_OK
extra=()
if [[ "$mode" == graphics ]]; then
  [[ "$major" == 21 ]]
  marker_file=cheems-graphics-result.txt
  expected=CHEEMS_GL_OK
  extra=(--ez cheems.ci.graphics true)
elif [[ "$mode" != jvm ]]; then exit 2; fi
case "$major" in 8) version_regex='^Java (1\.8\.|8[.[:space:]])' ;; 17) version_regex='^Java 17[.[:space:]]' ;; 21) version_regex='^Java 21[.[:space:]]' ;; *) exit 2 ;; esac
pkg=win.cheems.runtimepreview.debug
apk=runtime-host/app_pojavlauncher/build/outputs/apk/debug/app_pojavlauncher-debug.apk
log="$RUNNER_TEMP/cheems-probe-logcat-$major-$mode.txt"
logpid=""
diagnose() {
  code=$?
  trap - EXIT
  if [[ -n "$logpid" ]]; then kill "$logpid" 2>/dev/null || true; wait "$logpid" 2>/dev/null || true; fi
  if [[ $code != 0 ]]; then
    echo "::group::Targeted JVM diagnostics"
    echo "App-private access and result:"
    adb shell run-as "$pkg" id || true
    adb shell run-as "$pkg" ls -l cache || true
    adb shell run-as "$pkg" cat "cache/$marker_file" || true
    if [[ "$mode" == graphics ]]; then
      echo "Graphics JVM log:"
      adb shell run-as "$pkg" cat cache/cheems-graphics-latestlog.txt 2>&1 | tail -250 || true
    fi
    echo "Upstream JVM log:"
    adb shell run-as "$pkg" cat "/sdcard/Android/data/$pkg/files/latestlog.txt" 2>&1 | tail -200 || true
    echo "Upstream crash logs:"
    adb shell run-as "$pkg" cat "/sdcard/Android/data/$pkg/files/latestcrash.txt" 2>&1 | tail -100 || true
    adb shell run-as "$pkg" cat latestcrash.txt 2>&1 | tail -100 || true
    echo "Captured app and JVM startup logs:"
    if [[ -f "$log" ]]; then tail -350 "$log"; fi
    adb shell dumpsys window | grep -E 'mCurrentFocus|mFocusedApp|ImmersiveModeConfirmation' | head -30 || true
    adb logcat -b crash -d -t 100 || true
    adb shell dumpsys activity activities | grep -E 'CheemsActivity|JavaGUILauncherActivity|mResumedActivity' | tail -30 || true
    echo "::endgroup::"
  fi
  exit "$code"
}
trap diagnose EXIT
test -s "$apk"
adb wait-for-device
adb shell input keyevent 82
adb install -r "$apk"
bash "$(dirname "${BASH_SOURCE[0]}")/verify_installed_apk.sh" "$apk"
adb shell am force-stop "$pkg"
adb shell pm clear "$pkg"
adb shell run-as "$pkg" id
# Fresh disposable CI emulator only. A first-use Android immersive-mode
# education window stole touch focus in run 46204147330. Confirm the
# emulator's tutorial before opening the game; do not alter app behavior.
if [[ "$mode" == graphics ]]; then
  adb shell settings --user current put secure immersive_mode_confirmations confirmed
  confirmation="$(adb shell settings --user current get secure immersive_mode_confirmations | tr -d '\r')"
  [[ "$confirmation" == confirmed ]] || { echo "::error::Could not initialize emulator immersive tutorial state"; exit 1; }
fi

home_recovery_attempts=0
focus_wait_since=0
game_has_focus() {
  local focus qemu
  focus="$(adb shell dumpsys window | tr -d '\r' | grep 'mCurrentFocus=' | tail -1 || true)"
  if [[ "$focus" == *"$pkg/net.kdt.pojavlaunch.CheemsGraphicsActivity"* ]]; then
    focus_wait_since=0
    return 0
  fi
  if (( focus_wait_since == 0 )); then focus_wait_since=$SECONDS; fi
  # Only recover the exact unrelated HOME ANR observed on disposable CI
  # emulators. Never dismiss an ANR from the application under test.
  if [[ "$focus" == *"Application Not Responding: com.google.android.apps.nexuslauncher"* ]] &&
     (( home_recovery_attempts < 2 )); then
    qemu="$(adb shell getprop ro.kernel.qemu | tr -d '\r')"
    if [[ "$qemu" != 1 ]]; then
      qemu="$(adb shell getprop ro.boot.qemu | tr -d '\r')"
    fi
    if [[ "$qemu" == 1 && "${CI:-}" == true ]]; then
      home_recovery_attempts=$((home_recovery_attempts+1))
      echo "::warning::Unrelated emulator HOME ANR blocked game focus; recovering HOME (attempt $home_recovery_attempts)"
      adb shell am force-stop --user current com.google.android.apps.nexuslauncher || true
    fi
  fi
  echo "Waiting for game window focus: $focus"
  if (( SECONDS-focus_wait_since >= 45 )); then
    echo "::error::Emulator game-window focus unavailable; input test not executed"
    exit 1
  fi
  return 1
}

if [[ "$mode" == graphics ]]; then
  directory="$RUNNER_TEMP/cheems-classpath"
  test -s "$directory/client.jar"
  adb shell run-as "$pkg" mkdir -p cache/cheems-classpath
  tar -C "$directory" -cf - . | adb exec-in run-as "$pkg" tar -C cache/cheems-classpath -xf -
fi
adb logcat -c
adb logcat -b main -b system -b crash -v threadtime CheemsProbe:V AndroidRuntime:E libc:F DEBUG:V JREAuto:V UnpackPrep:V UnpackLwjgl:V DynamicLoader:V JREUtils:V jrelog:V jrelog-logcat:V JavaVersion:V JavaGUILauncher:V PojavCrashReport:V RENDER_LIBRARY:V LIBGL:V '*:S' > "$log" 2>&1 &
logpid=$!
adb shell am start -W -n "$pkg/net.kdt.pojavlaunch.CheemsActivity" --ez cheems.ci.probe true --ei cheems.ci.major "$major" "${extra[@]}"
touch_sent=0
menu_attempts=0
menu_retry_at=0
for attempt in $(seq 1 240); do
  if [[ "$mode" == graphics && "$touch_sent" == 0 ]]; then
    ready="$(adb shell run-as "$pkg" cat cache/cheems-touch-ready.txt 2>/dev/null | tr -d '\r' || true)"
    if [[ "$ready" == READY ]] && game_has_focus; then
      bounds="$(adb exec-out run-as "$pkg" cat cache/cheems-touch-bounds.txt | tr -d '\r')"
      read -r ox oy w h <<< "$bounds"
      if ! [[ "$bounds" =~ ^[0-9]+\ [0-9]+\ [0-9]+\ [0-9]+$ ]] || (( w <= 64 || h <= 64 )); then
        echo "::error::Invalid touch overlay bounds: $bounds"
        exit 1
      fi
      echo "Injecting upward virtual joystick gesture into overlay ($bounds)"
      adb shell input touchscreen swipe "$((ox+w*15/100))" "$((oy+h*75/100))" "$((ox+w*15/100))" "$((oy+h*63/100))" 300
      touch_sent=1
      touch_deadline=$((SECONDS+190))
    fi
  fi
  if [[ "$mode" == graphics && "$touch_sent" == 1 ]] && (( menu_attempts < 3 && SECONDS >= menu_retry_at )); then
    key_ack="$(adb exec-out run-as "$pkg" cat cache/cheems-touch-key.txt 2>/dev/null | tr -d '\r' || true)"
    multi_request="$(adb exec-out run-as "$pkg" cat cache/cheems-multitouch-request.txt 2>/dev/null | tr -d '\r' || true)"
    if [[ "$key_ack" == KEY_OK && "$multi_request" != REQUEST ]] && game_has_focus; then
      menu_attempts=$((menu_attempts+1))
      echo "W acknowledged by embedded GLFW; injecting menu gesture $menu_attempts"
      # Use a clear central area and allow separate Android input dispatch cycles.
      adb shell input touchscreen tap "$((ox+w*45/100))" "$((oy+h*35/100))"
      menu_retry_at=$((SECONDS+8))
      adb shell dumpsys window | grep -E 'mCurrentFocus|mFocusedApp' | head -4 || true
    fi
  fi
  marker="$(adb shell run-as "$pkg" cat "cache/$marker_file" 2>/dev/null | tr -d '\r' || true)"
  if printf '%s\n' "$marker" | grep -Fxq "$expected" &&
     printf '%s\n' "$marker" | grep -Eq "$version_regex" &&
     printf '%s\n' "$marker" | grep -Eq '^(amd64|x86_64)$'; then
    if [[ "$mode" == graphics ]]; then
      grep -Fxq 'Official 1.21.1 client main resolved' <<< "$marker" || { echo "::error::Client entry missing"; exit 1; }
      grep -Fxq 'Custom layout key callback verified' <<< "$marker" || { echo "::error::Custom layout verification missing"; exit 1; }
      grep -Fxq 'Hotbar scroll callbacks verified' <<< "$marker" || { echo "::error::Hotbar scroll verification missing"; exit 1; }
      grep -Fxq 'Virtual joystick diagonal cardinal neutral verified' <<< "$marker" || { echo "::error::Joystick verification missing"; exit 1; }
      grep -Fxq 'Synthetic Android multi-touch movement look jump cancel verified' <<< "$marker" || { echo "::error::Multi-touch callback verification missing"; exit 1; }
      grep -Fxq 'Direct touch hidden cursor mode verified' <<< "$marker" || { echo "::error::Direct touch mode missing"; exit 1; }
      grep -Fxq 'Android touch key mouse cursor verified' <<< "$marker" || { echo "::error::Touch callback verification missing"; exit 1; }
      grep -Fxq 'Mobile LWJGL modules resolved' <<< "$marker" || { echo "::error::Mobile modules missing"; exit 1; }
      printf '%s\n' "$marker" | grep -Fxq "Pixel red and green verified" || { echo "::error::Basic graphics readback not verified"; exit 1; }
      printf '%s\n' "$marker" | grep -Fxq "Shader texture VBO VAO FBO depth verified" || { echo "::error::Textured graphics pipeline not verified"; exit 1; }
    fi
    printf '%s\n' "$marker"
    {
      echo "### Android x86_64 emulator Java $major $mode smoke test: PASS"
      echo 'The bundled fixed Java program wrote its result inside the app sandbox.'
      echo 'This does not establish Minecraft gameplay, ARM64 or authentication compatibility.'
    } >> "$GITHUB_STEP_SUMMARY"
    exit 0
  fi
  if (( touch_sent && SECONDS >= ${touch_deadline:-0} )); then
    echo "::error::Android gestures sent but GLFW callback verification timed out"
    exit 1
  fi
  if grep -Eq 'Java runtime invocation failed|Java (17|21) installation failed|Fixed Java probe preparation failed|Graphics probe failed|CHEEMS_GL_FAILED' "$log"; then
    echo "::error::The Android JVM invocation failed."
    exit 1
  fi
  if (( attempt % 20 == 0 )); then
    echo "Probe poll $attempt; marker bytes: ${#marker}"
    tail -12 "$log" || true
  fi
  sleep 3
done
echo "::error::The embedded Android Java probe did not produce a verified Java $major x86_64 result."
exit 1
