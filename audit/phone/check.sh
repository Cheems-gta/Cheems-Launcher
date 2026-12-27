set -euo pipefail
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
adb install route/build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -W -n win.cheems.routecheck/.MainActivity
for i in $(seq 1 245); do
  adb logcat -d -s flutter:I |grep 'CHEEMS_ROUTE' > transfer.log || true
  if grep -q 'CHEEMS_ROUTE FAIL' transfer.log; then cat transfer.log; exit 1; fi
  if grep -q "CHEEMS_ROUTE PASS $EXPECTED_CODE .* $EXPECTED_SHA" transfer.log; then
    cat transfer.log
    adb exec-out screencap -p > route.png
    exit 0
  fi
  sleep 4
done
cat transfer.log
exit 1
