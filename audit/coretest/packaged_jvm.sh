#!/usr/bin/env bash
# Host-only checks for a trusted lab build. Never load the game's classes.
# Usage: packaged_jvm.sh signed.apk arm64|x86_64 vanilla-1.21.1.json fabric-1.21.1.json
set -euo pipefail
test "$#" -eq 4
case "$2" in arm64|x86_64) ;; *) exit 2;; esac
src="$(cd "$(dirname "$0")/../../integration/android/jvm" && pwd)"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
echo "Host JVM. No Android native components executed."
sha256sum "$1" | cut -d' ' -f1
unzip -q "$1" 'assets/cheems-hmcl/*' -d "$temp"
base="$temp/assets/cheems-hmcl"
(cd "$base" && sha256sum --quiet -c SHA256SUMS)
(cd "$base/runtime" && sha256sum --quiet -c "$src/HMCLCore-jars.sha256")
modules=$(python3 - "$1" "$2" <<'PYTHON'
import sys, tarfile, zipfile, re
found=[]
with zipfile.ZipFile(sys.argv[1]) as apk:
    for target in ("bin-"+sys.argv[2], "universal"):
        with apk.open("assets/app_runtime/java/jre21/"+target+".tar.xz") as binary:
            with tarfile.open(fileobj=binary,mode="r|xz") as jre:
                for member in jre:
                    if member.isfile() and member.name in ("release","./release"):
                        found.extend(re.findall('^MODULES="([^"]+)"$',jre.extractfile(member).read().decode(), re.M))
if len(found)!=1 or "java.base" not in found[0].split():
    raise ValueError("Expected one JRE 21 module list")
print(",".join(found[0].split()))
PYTHON
)
(cd "$base" && jdeps -verbose:class --multi-release 21 -cp 'runtime/*' runtime/HMCLCore.jar) >"$temp/deps"
python3 - "$temp/deps" "$modules" "$base/runtime" <<'PY'
import sys, pathlib, zipfile
lines=pathlib.Path(sys.argv[1]).read_text().splitlines()
used={s.split(" -> ")[1] for s in lines if s.startswith("HMCLCore.jar -> ")}
if "not found" in used:
    raise ValueError("Missing desktop dependency")
for m in sorted(used-set(sys.argv[2].split(","))):
    if m.startswith("runtime/"):
        continue
    print("Unavailable JRE module:", m)
    for s in lines:
        if s.startswith(" ") and s.endswith((m,m+")")):
            print(s.strip())
for jar in sorted(pathlib.Path(sys.argv[3]).glob("*.jar")):
    with zipfile.ZipFile(jar) as z:
        libs=[n for n in z.namelist() if n.endswith(".so")]
        if libs:
            print("Nested .so resources (not verified as Android libraries):",jar.name,len(libs))
PY
javac --release 21 -cp "$base/bootstrap.jar" -d "$temp/classes" "$src/ResolverTest.java"
for game in vanilla fabric; do
    manifest=$3
    entry=net.minecraft.client.main.Main
    if [[ $game == fabric ]]; then
        manifest=$4
        entry=net.fabricmc.loader.impl.launch.knot.KnotClient
    fi
    echo "$game"
    java --limit-modules "$modules" -Djava.awt.headless=true -cp "$base/bootstrap.jar:$temp/classes" \
        win.cheems.bootstrap.ResolverTest "$base/runtime" "$manifest" "$entry"
done
