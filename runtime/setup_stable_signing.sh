#!/usr/bin/env bash
# Run locally as the repository maintainer, never on a public CI runner.
# No private material is printed, committed, or placed in the repository.
set -euo pipefail
umask 077
repo=Cheems-gta/Cheems-Launcher
dir="$HOME/.cheems-signing"
for cmd in gh keytool openssl base64; do command -v "$cmd" >/dev/null || { echo "Missing required command: $cmd"; exit 1; }; done
gh auth status
names="$(gh secret list --repo "$repo" --json name --jq '.[].name')"
if printf '%s\n' "$names" | grep -Eq '^CHEEMS_SIGNING_(P12_B64|PASSWORD)$'; then
  echo "At least one signing secret already exists. Refusing automatic replacement; recover the original backup or inspect configuration privately."
  exit 1
fi
if [[ -e "$dir" ]]; then
  echo "Existing local signing backup found. Refusing to overwrite."
  exit 1
fi
read -r -p "Create the dedicated test signer and save it to this repository's Actions secrets? Type YES: " answer
[[ "$answer" == YES ]] || exit 1
mkdir -m 700 "$dir"
openssl rand -hex 32 > "$dir/password"
export CHEEMS_LOCAL_STORE_PASSWORD="$(cat "$dir/password")"
keytool -genkeypair -keystore "$dir/cheems-device.p12" -storetype PKCS12 -alias cheems-device -keyalg RSA -keysize 3072 -validity 9125 -dname "CN=Cheems Launcher Device Test" -storepass:env CHEEMS_LOCAL_STORE_PASSWORD
unset CHEEMS_LOCAL_STORE_PASSWORD
# GitHub CLI encrypts secrets for the specified repository; no shell arguments contain their values.
base64 < "$dir/cheems-device.p12" | tr -d '\n' | gh secret set CHEEMS_SIGNING_P12_B64 --repo "$repo"
gh secret set CHEEMS_SIGNING_PASSWORD --repo "$repo" < "$dir/password"
echo "Signing secrets configured. Securely back up $dir outside the repository, using encrypted storage."
