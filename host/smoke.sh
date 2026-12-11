#!/usr/bin/env bash
set -eu
adb install Cheems-Launcher-cheems.21.1.apk
adb shell wm size 1280x720
adb shell wm density 160
adb shell am start -W -n win.cheems.standalone.compatibility/win.cheems.independent.CheemsActivity
for i in {1..30}; do
  adb shell uiautomator dump /sdcard/cheems.xml >/dev/null 2>&1 || continue
  adb shell cat /sdcard/cheems.xml > "$RUNNER_TEMP/cheems-ui.xml"
  if grep -q 'Cheems 兼容测试版' "$RUNNER_TEMP/cheems-ui.xml" &&
     grep -q '开启你的世界' "$RUNNER_TEMP/cheems-ui.xml" && grep -q '开始游戏' "$RUNNER_TEMP/cheems-ui.xml"; then
    adb exec-out screencap -p > cheems-home.png
    adb shell uiautomator dump /sdcard/cheems.xml >/dev/null
    python3 - "$RUNNER_TEMP/cheems-ui.xml" <<'PY_SMOKE'
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

for node in ET.parse(sys.argv[1]).iter("node"):
    if "设置" in node.get("content-desc", "") or node.get("text") == "设置":
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds")))
        subprocess.run(["adb", "shell", "input", "tap", str((x1+x2)//2), str((y1+y2)//2)], check=True)
        break
else:
    raise SystemExit("Settings tab was not found")
PY_SMOKE
    adb shell input swipe 950 560 950 310 350
    adb shell uiautomator dump /sdcard/cheems-settings.xml >/dev/null
    adb shell cat /sdcard/cheems-settings.xml > "$RUNNER_TEMP/cheems-settings.xml"
    grep -Fq 'cheems.21.1' "$RUNNER_TEMP/cheems-settings.xml"
    adb exec-out screencap -p > cheems-settings.png
    exit 0
  fi
  sleep 1
done
adb shell dumpsys activity activities | grep mResumedActivity || true
cat "$RUNNER_TEMP/cheems-ui.xml"
exit 1
