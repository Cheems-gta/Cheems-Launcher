set -euo pipefail
test "$(adb shell getprop ro.kernel.qemu|tr -d '\r')" = 1
adb install route/build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -W -n win.cheems.routecheck/.MainActivity
for i in $(seq 1 155);do
 sleep 4
 if ((i==8 || i%20==0));then adb exec-out screencap -p > "route-$i.png";fi
 adb logcat -d -s CheemsAuto:I flutter:E AndroidRuntime:E >transfer.log
 if grep -q 'CheemsAuto: verified 1429 350346618' transfer.log;then
    cat transfer.log
    sleep 3
    adb exec-out screencap -p >route-complete.png
    adb shell uiautomator dump /sdcard/result.xml
    adb shell cat /sdcard/result.xml |grep -o '安装更新'
    echo 'Verified automatic download and installation prompt without any taps'
    exit 0
 fi
 if grep -q 'FATAL EXCEPTION' transfer.log;then break;fi
done
cat transfer.log
adb exec-out screencap -p >route-failed.png
exit 1
