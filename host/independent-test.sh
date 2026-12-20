#!/usr/bin/env bash
set -euo pipefail
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
mkdir evidence
adb shell getprop ro.opengles.version
adb shell dumpsys SurfaceFlinger | grep -E 'GLES:|GL_VERSION' | head -3 || true
# On this disposable emulator only, copy the verified client into private storage.
for i in {1..6}; do
  adb root || true
  sleep 3
  adb wait-for-device
  if [[ "$(adb shell id -u | tr -d '\r')" == 0 ]]; then break; fi
done
test "$(adb shell id -u | tr -d '\r')" = 0
if [[ -n "${DRIVER:-}" ]]; then
  adb shell setprop debug.cheems.lab "$DRIVER"
  test "$(adb shell getprop debug.cheems.lab | tr -d '\r')" = "$DRIVER"
fi
adb shell wm size 1280x720
adb shell wm density 160
if [[ "$MODE" == layout ]]; then
  adb shell wm size 1280x582
  adb shell wm density 250
fi
adb shell getconf PAGE_SIZE
abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r')
echo "Device ABI $abi"
if [[ "$MODE" == arm ]]; then test "$abi" = arm64-v8a; fi
pkg=win.cheems.launcher.autonomous.stable
if [[ "$MODE" == upgrade ]]; then
  export pkg
  bash host/check-upgrade.sh
  exit 0
fi
adb install Cheems-Launcher-cheems.*.apk
if [[ "$MODE" == sprint ]]; then bash host/prepare-touch-probe.sh; fi
base=/data/user/0/$pkg
uid=$(adb shell stat -c %u "$base" | tr -d '\r')
adb shell mkdir -p "$base/files"
version=1.21.1
if [[ "$MODE" == picklite.* ]]; then version=${MODE#picklite.}; fi
if [[ "$MODE" == pickforge12 || "$MODE" == picklite12 ]]; then version=1.12.2; fi
if [[ "$MODE" == picklite8 ]]; then version=1.8.9; fi
if [[ "$MODE" == picklite10 ]]; then version=1.10.2; fi
if [[ "$MODE" == picklite11 ]]; then version=1.11.2; fi
if [[ "$MODE" == pickiris170 ]]; then version=1.17; fi
if [[ "$MODE" == pickiris171 ]]; then version=1.17.1; fi
if [[ "$MODE" == pickiris180 ]]; then version=1.18; fi
if [[ "$MODE" == pickiris181 ]]; then version=1.18.1; fi
if [[ "$MODE" == pickiris260 ]]; then version=26.1; fi
if [[ "$MODE" == pickiris261 ]]; then version=26.1.1; fi
if [[ "$MODE" == pickrender ]]; then version=1.21.1; fi
if [[ "$MODE" == pickrenderforge ]]; then version=1.20.1; fi
if [[ "$MODE" == picklegacy7 ]]; then version=1.7.10; fi
if [[ "$MODE" == picklegacy8 ]]; then version=1.8.9; fi
if [[ "$MODE" == picklegacy12 ]]; then version=1.12.2; fi
if [[ "$MODE" == picklegacy13 ]]; then version=1.13.2; fi
if [[ "$MODE" == pickoldiris ]]; then version=1.16.5; fi
if [[ "$MODE" == pickiris18 ]]; then version=1.18.2; fi
if [[ "$MODE" == picknew ]]; then version=26.1.2; fi
if [[ "$MODE" == picknewiris ]]; then version=26.1.2; fi
if [[ "$MODE" == pickopti ]]; then version=1.21.1; fi
if [[ "$MODE" == forge || "$MODE" == oculus || "$MODE" == pickoculus ]]; then version=1.20.1; fi
if [[ "$MODE" == forge19 || "$MODE" == pickold ]]; then version=1.19.2; fi

if [[ "$MODE" == [12]* || "$MODE" == [ab][01].* ]]; then version=$MODE; fi
if [[ "$MODE" == cross ]]; then version="1.21_1.21.1"; fi
for release in ${version//_/ }; do
  mkdir -p "$RUNNER_TEMP/data/instances/$release"
  if [[ "$MODE" == fresh ]]; then continue; fi
  printf "onboardAccessibility:false\n" > "$RUNNER_TEMP/data/instances/$release/options.txt"
done
if [[ "$MODE" == sprint ]]; then
  printf "autoJump:false\ntoggleSprint:true\n" >> "$RUNNER_TEMP/data/instances/1.21.1/options.txt"
fi
if [[ "$MODE" == pick* && "$MODE" != pickvanilla ]]; then
  loader=${MODE#pick}
  if [[ "$MODE" == pickforge12 ]]; then loader=forge; fi
  if [[ "$MODE" == picklite* ]]; then loader=liteloader; fi
  if [[ "$MODE" == pickiris* || "$MODE" == pickrender ]]; then loader=fabric; fi
  if [[ "$MODE" == pickrenderforge ]]; then loader=forge; fi
  if [[ "$MODE" == picklegacy7 ]]; then loader=legacyfabric; fi
  if [[ "$MODE" == picklegacy8 ]]; then loader=legacyfabric; fi
  if [[ "$MODE" == picklegacy12 ]]; then loader=legacyfabric; fi
  if [[ "$MODE" == picklegacy13 ]]; then loader=legacyfabric; fi
  if [[ "$MODE" == pickoldiris ]]; then loader=fabric; fi
  if [[ "$MODE" == pickiris18 ]]; then loader=fabric; fi
  if [[ "$MODE" == picknew ]]; then loader=fabric; fi
  if [[ "$MODE" == picknewiris ]]; then loader=fabric; fi
  if [[ "$MODE" == pickopti ]]; then loader=forge; fi

  if [[ "$MODE" == pickshader || "$MODE" == pickpause ]]; then loader=fabric; fi
  if [[ "$MODE" == pickold || "$MODE" == pickbareforge || "$MODE" == pickdefaultforge || "$MODE" == pickoculus ]]; then loader=forge; fi
  if [[ "$MODE" == pickbarefabric ]]; then loader=fabric; fi
  if [[ "$MODE" == pickdefaultneo || "$MODE" == pickremove || "$MODE" == pickmodneo ]]; then loader=neoforge; fi
  dest="$RUNNER_TEMP/data/instances/$version-$loader"
  mkdir -p "$dest"
  if [[ "${IC2_TEST:-}" == true ]]; then
    mkdir -p "$dest/mods"
    name=industrialcraft-2-2.8.222-ex112.jar
    curl -fsSL --proto '=https' --retry 3 "https://maven.ic2.player.to/net/industrial-craft/industrialcraft-2/2.8.222-ex112/$name" -o "$dest/mods/$name" ||
      curl -fsSL --proto '=https' --retry 3 "https://mediafilez.forgecdn.net/files/3838/713/$name" -o "$dest/mods/$name"
    echo "f96b1886b6d060b308fb811029d5c5cc76deb17b835aa368dcb6071f2de290d4  $dest/mods/$name" | sha256sum -c -
  fi
  if [[ "$MODE" == pickrender* ]]; then
    engine=iris
    if [[ "$loader" == forge ]]; then engine=oculus; fi
    mkdir -p "$dest/config" "$dest/shaderpacks"
    python3 host/test-shader.py "$dest/shaderpacks/CheemsTest.zip"
    printf 'enableShaders=true\nshaderPack=CheemsTest.zip\n' > "$dest/config/$engine.properties"
  fi
  cp "$RUNNER_TEMP/data/instances/$version/options.txt" "$dest/"
fi
if [[ "$MODE" == forge || "$MODE" == forge19 || "$MODE" == neo ]]; then
  loader=forge
  case "$MODE" in
    neo) id=6611/984; loader=neoforge; ver=1.1.0; digest=fec9389d8b70fcf87331a0bcc41b78ada79c1e6326ef02a7bb6db9a1d5a4c48b ;;
    forge) id=4901/949; ver=1.0.1; digest=f51f387e56307e7cda26915ca0c789760d85e97a8b40b8bfa0988be66371d018 ;;
    forge19) id=4860/858; ver=1.1.0; digest=8dcbb2f30e6350e31a5b14b902a9c4b0e5d47f0e82eb99e374b333ce1a2ccec5 ;;
  esac
  dest="$RUNNER_TEMP/data/instances/$version-$loader"
  mkdir -p "$dest/mods"
  cp "$RUNNER_TEMP/data/instances/$version/options.txt" "$dest/"
  name=ProjectE-$version-PE$ver.jar
  curl -fsSL --retry 3 "https://mediafilez.forgecdn.net/files/$id/$name" -o "$dest/mods/$name"
  echo "$digest  $dest/mods/$name" | sha256sum -c -
fi
if [[ "$MODE" == forge21 || "$MODE" == oculus ]]; then
  dest="$RUNNER_TEMP/data/instances/$version-forge"
  mkdir -p "$dest/shaderpacks"
  cp "$RUNNER_TEMP/data/instances/$version/options.txt" "$dest/"
  if [[ "$MODE" == oculus ]]; then python3 host/test-shader.py "$dest/shaderpacks/CheemsTest.zip";fi
fi
if [[ "$MODE" == iris || "$MODE" == clean ]]; then
  dest="$RUNNER_TEMP/data/instances/1.21.1-fabric"
  mkdir -p "$dest/shaderpacks"
  cp "$RUNNER_TEMP/data/instances/$version/options.txt" "$dest/"
  python3 host/test-shader.py "$dest/shaderpacks/CheemsTest.zip"
fi
if [[ "$MODE" == quilt ]]; then
  mkdir -p "$RUNNER_TEMP/data/instances/1.21.1-quilt"
  cp "$RUNNER_TEMP/data/instances/$version/options.txt" "$RUNNER_TEMP/data/instances/1.21.1-quilt/"
fi
if [[ "$MODE" == fabric || "$MODE" == tree || "$MODE" == import ]]; then
  dest="$RUNNER_TEMP/data/instances/1.21.1-fabric"
  mkdir -p "$dest/mods"
  cp "$RUNNER_TEMP/data/instances/$version/options.txt" "$dest/"
  # Use the published distribution. Only the Android document picker can install it.
  jar="$RUNNER_TEMP/fabric-api.jar"
  curl -fsSL --retry 3 'https://maven.fabricmc.net/net/fabricmc/fabric-api/fabric-api/0.116.5+1.21.1/fabric-api-0.116.5+1.21.1.jar' -o "$jar"
  echo "0e66918a77abbfac7b564e7002e608fe7d3213c773f05844166032e7eae9569c  $jar" | sha256sum -c -
  if [[ "$MODE" == import ]]; then
    if [[ "${COLLISION_TEST:-}" == true ]]; then
      other="$RUNNER_TEMP/new.jar"
      curl --proto '=https' -fsSL --retry 3 'https://cdn.modrinth.com/data/P7dR8mSH/versions/xAFIszFy/fabric-api-0.116.19%2B1.21.1.jar' -o "$other"
      echo "45eaea339da225d036151f1781566fd57359679f565e4677e040e448617db86d  $other" | sha256sum -c -
      adb push "$other" /sdcard/Download/new.jar
      adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Download/new.jar
    fi
    adb push "$jar" /sdcard/Download/copy.jar
    adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Download/copy.jar
  fi
  adb push "$jar" /sdcard/Download/fabric-api.jar
  adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Download/fabric-api.jar
fi
if [[ "$MODE" == storage || "$MODE" == modsettings ]]; then
  (
    cd "$RUNNER_TEMP/data"
    for id in 1.21.1 1.21; do
      mkdir -p "versions/$id" "instances/$id/shaderpacks"
      touch "versions/$id/$id.jar" "versions/$id/$id.json" "instances/$id/shaderpacks/other.zip"
    done
    mkdir -p instances/1.21.1-fabric/{mods,saves/TestWorld}
    mkdir -p instances/1.21-fabric/mods
    touch instances/1.21-fabric/mods/test.jar
    touch instances/1.21.1-fabric/mods/test.jar instances/1.21.1-fabric/saves/TestWorld/session.lock
    echo fixture > instances/1.21.1-fabric/saves/TestWorld/level.dat
  )
fi
tar cf - -C "$RUNNER_TEMP/data" . | adb shell -T "tar xf - -C '$base/files' && chown -R $uid:$uid '$base/files' && restorecon -RF '$base/files'"
if [[ "$MODE" == local || "$MODE" == world || "$MODE" == import ]]; then
  adb shell cmd connectivity airplane-mode enable
  adb shell svc wifi disable
  adb shell svc data disable
  adb shell settings get global airplane_mode_on
fi
failed=0
for test_case in ${MODE//_/ }; do
  echo "Begin Android check $test_case"
  adb shell am force-stop "$pkg"
  adb shell am start -W -n "$pkg/win.cheems.independent.CheemsActivity"
  test_script=host/independent-test.py
  if [[ "$MODE" == tree || "$MODE" == content ]]; then test_script=host/content-check.py; fi
  if [[ "$MODE" == row* || "$MODE" == modsettings || "$MODE" == newcatalog ]]; then test_script=host/catalog-settings.py; fi
  if [[ "$MODE" == layout ]]; then test_script=host/install-layout.py; fi
  if [[ "$MODE" == historicdownload ]]; then test_script=host/old-download.py; fi
  if [[ "$MODE" == storage ]]; then test_script=host/storage-test.py; fi
  if [[ "$MODE" == archive ]]; then test_script=host/archive-test.py; fi
  if [[ "$MODE" == [12]* || "$MODE" == [ab][01].* || "$MODE" == pick* || "$MODE" =~ ^(clean|iris|oculus|forge21|forge|forge19|neo|quilt|fresh|download|local|fabric|multiplayer|realms|repeat|cross|keyboard|sprint|arm)$ ]]; then test_script=host/local-singleplayer.py; fi
  wait_limit=675
  if [[ "$MODE" == sprint ]]; then wait_limit=1480; fi
  if [[ "$MODE" == cross || "$MODE" == repeat ]]; then wait_limit=1900; fi
  if [[ "$MODE" == pick* || "$MODE" == archive ]]; then wait_limit=1420; fi
  if [[ "$test_case" == 1.21.11 ]]; then wait_limit=220; fi
  if MODE="$test_case" timeout -k 8s "$wait_limit" python3 "$test_script"; then
    echo "Passed Android check $test_case"
  else
    sleep 7
    mkdir -p "evidence/$test_case"
    timeout 15s adb shell "tail -100 $base/files/instances/*/logs/latest.log" | grep -Ei 'mod resolution|shader|sodium|oculus|embeddium|OpenGL|renderer|vulkan|Caused by:|shaderpack' | cut -c1-175 | tail -35 || true
    timeout -k 2s 8s adb shell "getprop sys.boot_completed; pidof '$pkg:game'" || true
    timeout 15s adb shell "tail -50 $base/files/instances/*/cheems-install.log" || true
    timeout 15s adb shell "tail -160 $base/files/instances/*/logs/latest.log" | grep -Ei 'error|exception|caused by|fail|projecte|OpenGL' | cut -c1-220 | tail -35 || true
    timeout 18s adb exec-out screencap -p > "evidence/$test_case/after-failure.png" || true
    timeout 18s adb logcat -d -b crash | grep -E "Fatal signal|Abort message|libjvm.so" | cut -c1-180 | tail -15 || true
    if [[ "$test_case" == historicdownload || "$test_case" == b1.7.3 || "$test_case" == 1.0 || "$test_case" == a1.2.6 ]]; then
      adb shell "tail -200 $base/files/instances/*/cheems-legacy.log" | grep -E 'Exception|Error|Caused by:|at (net.minecraft|org.lwjgl|java[.])' | head -35 || true
    fi
    if [[ "$test_case" == pick* ]]; then
      timeout 15s adb shell "head -60 $base/files/instances/*/crash-reports/crash*.txt" | grep -Ei 'description:|Error|Exception|caused by|^\s+at ' | cut -c1-220 | head -42 || true
      timeout 15s adb shell "tail -150 $base/files/instances/*/cheems-legacy.log" | grep -E 'Exception|Error|Caused by:' | cut -c1-210 | tail -12 || true
    fi
    if [[ "$test_case" == tree || "$test_case" == content || "$test_case" == import ]]; then
      timeout 15s adb logcat -d -s AndroidRuntime:E flutter:E DocumentsProvider:E | tail -40 | cut -c1-230 || true
    fi
    echo "Failed Android check $test_case"
    failed=1
  fi
  timeout 18s adb logcat -d -s CheemsRenderer:I | tail -14 || true
  if [[ -n "${DRIVER:-}" ]]; then
    timeout 10s adb shell "cat $base/files/cheems-runtime-*/mg201/latest.log" | grep -iE "error|gl_version|vendor|gl_renderer|multidraw|unsupported|config\." | cut -c1-220 | tail -30 || true
    timeout 10s adb logcat -d | grep -iE "zink:|mesa:|libegl.*warn|EGL_BAD_MATCH|gles.*(error|invalid)" | cut -c1-220 | tail -24 || true
    mv "evidence/$test_case" "evidence/$DRIVER-$test_case"
  fi
  export RESUME_CHEEMS=1
done
exit "$failed"
