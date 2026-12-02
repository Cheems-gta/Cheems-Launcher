"""Prepare a separately identified FCL-derived developer build from a pinned checkout."""
from pathlib import Path
import re
import sys
import subprocess

root = Path(sys.argv[1])
expected = "0f94228eb3167dfe179c9ac8dbb094666a548f72"
actual = subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], text=True).strip()
if actual != expected:
    raise SystemExit("Unexpected FCL upstream revision")

def replace_once(path, old, new):
    p = root / path
    data = p.read_text(encoding="utf-8")
    if data.count(old) != 1:
        raise SystemExit(f"Unexpected upstream layout: {path}")
    p.write_text(data.replace(old, new, 1), encoding="utf-8")

# Keep namespace and all upstream core implementations, isolate app data and signer.
gradle = "FCL/build.gradle.kts"
replace_once(gradle, 'applicationId = "com.tungsten.fcl"', 'applicationId = "win.cheems.fclbase"')
replace_once(gradle, 'signingConfig = signingConfigs.getByName("FCLDebugKey")', 'signingConfig = signingConfigs.getByName("debug")')
replace_once(gradle, '"com.tungsten.fcl.debug.provider"', '"win.cheems.fclbase.debug.provider"')
manifest = "FCL/src/main/AndroidManifest.xml"
replace_once(manifest, 'android:label="@string/app_name"', 'android:label="Cheems FCL Base (Test)"')
replace_once(manifest, 'android:allowBackup="true"', 'android:allowBackup="false"')
# First integration milestone is real Microsoft sign-in, not alternate accounts or
# skipping an explicit authorization rejection. Preserve upstream logIn and progress.
helper = "FCL/src/main/java/com/tungsten/fcl/game/LauncherHelper.kt"
replace_once(helper, '    private suspend fun launch0() {', '    private suspend fun launch0() {\n        check(account is MicrosoftAccount) { "This developer test requires a verified Microsoft account" }')
p = root / helper
data = p.read_text(encoding="utf-8")
if data.count("return account.playOffline()") != 2:
    raise SystemExit("Unexpected upstream offline fallback layout")
data = data.replace("return account.playOffline()", "throw e")
p.write_text(data, encoding="utf-8")
print("FCL base prepared; official Microsoft authentication core unchanged.")
