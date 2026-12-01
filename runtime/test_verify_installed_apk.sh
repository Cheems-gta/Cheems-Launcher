#!/usr/bin/env bash
set -euo pipefail
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
printf 'candidate APK fixture' > "$tmp/candidate.apk"
printf 'different APK fixture' > "$tmp/different.apk"
export TEST_FIXTURE="$tmp/candidate.apk" TEST_OTHER="$tmp/different.apk" TEST_COUNTER="$tmp/counter"
mkdir "$tmp/bin"
cat > "$tmp/bin/adb" <<'ADB'
#!/usr/bin/env bash
set -eu
case "$1" in
    wait-for-device) exit 0 ;;
    get-state) echo device ;;
    shell) echo 'package:/data/app/test/base.apk' ;;
    pull)
        if [[ "$TEST_MODE" == retry && ! -f "$TEST_COUNTER" ]]; then
            touch "$TEST_COUNTER"
            printf partial > "$3"
            exit 1
        fi
        if [[ "$TEST_MODE" == mismatch ]]; then
            cp "$TEST_OTHER" "$3"
        else
            cp "$TEST_FIXTURE" "$3"
        fi ;;
    *) exit 2 ;;
esac
ADB
cat > "$tmp/bin/sleep" <<'SLEEP'
#!/usr/bin/env bash
exit 0
SLEEP
chmod +x "$tmp/bin/adb" "$tmp/bin/sleep"
export PATH="$tmp/bin:$PATH"
export TEST_MODE=match
bash runtime/verify_installed_apk.sh "$TEST_FIXTURE"
export TEST_MODE=retry
bash runtime/verify_installed_apk.sh "$TEST_FIXTURE"
test -f "$TEST_COUNTER"
export TEST_MODE=mismatch
if bash runtime/verify_installed_apk.sh "$TEST_FIXTURE"; then
    echo "Different APK was incorrectly accepted" >&2
    exit 1
fi
echo 'Installed APK verification regression tests passed'
