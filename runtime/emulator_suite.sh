#!/usr/bin/env bash
set -euo pipefail
case "${1:-}" in
  true) bash runtime/emulator_app_links.sh ;;
  false) ;;
  *) echo "Expected candidate mode true or false"; exit 2 ;;
esac
bash runtime/emulator_smoke.sh 8
bash runtime/emulator_smoke.sh 17
bash runtime/emulator_smoke.sh 21
bash runtime/emulator_smoke.sh 21 graphics
