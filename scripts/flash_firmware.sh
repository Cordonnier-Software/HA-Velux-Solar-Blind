#!/usr/bin/env bash
# Flash the built firmware to the XIAO MG24 over its on-board CMSIS-DAP probe.
# Needs udev/99-xiao-mg24-cmsis-dap.rules installed (see README).
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
PYOCD=$ROOT/tools/venv/bin/pyocd
TARGET=efr32mg24b220f1536im48
HEX=${1:-$ROOT/build/velux/build/debug/velux.hex}

[ -f "$HEX" ] || { echo "No firmware at $HEX (run scripts/build_firmware.sh)"; exit 1; }

# The EFR32MG24 flash algorithm comes from Silicon Labs' CMSIS pack (one-time download).
"$PYOCD" list --targets | grep -qi "^ *$TARGET " || "$PYOCD" pack install "$TARGET"

"$PYOCD" list
"$PYOCD" flash -t "$TARGET" --erase sector "$HEX"
"$PYOCD" reset -t "$TARGET"
echo "Flashed $HEX"
