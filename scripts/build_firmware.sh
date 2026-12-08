#!/usr/bin/env bash
# Headless build of the xiao-mg24-iohc-24ghz firmware (no Simplicity Studio GUI).
#
# Needs (all under ./tools, see README):
#   tools/simplicity_sdk/                                     Simplicity SDK 2025.6.3
#   tools/arm-gnu-toolchain-12.2.rel1-x86_64-arm-none-eabi/   Arm GNU toolchain
#   slc (slc-cli)  on PATH, or SLC=/path/to/slc, or installed by SLT under ~/.silabs
#
# Output: build/velux/build/debug/velux.{hex,s37,bin,out}
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
TOOLS=$ROOT/tools
SDK=$TOOLS/simplicity_sdk
GCC=$TOOLS/arm-gnu-toolchain-12.2.rel1-x86_64-arm-none-eabi
SRC=$ROOT/xiao-mg24-iohc-24ghz/firmware
BUILD=$ROOT/build/velux

SLC=${SLC:-$(command -v slc || command -v slc-cli || true)}
if [ -z "$SLC" ]; then
  SLC=$(find "$HOME/.silabs/slt/installs" -type f \( -name slc -o -name slc-cli \) -perm -u+x 2>/dev/null | head -1 || true)
fi
[ -n "$SLC" ] || { echo "slc-cli not found (set SLC=/path/to/slc)"; exit 1; }
echo "Using slc: $SLC"

rm -rf "$BUILD"
mkdir -p "$BUILD"
cp -r "$SRC/." "$BUILD/"

"$SLC" configuration --sdk "$SDK"
"$SLC" signature trust --sdk "$SDK"
"$SLC" configuration --gcc-toolchain "$GCC"

"$SLC" generate -p "$BUILD/velux.slcp" -d "$BUILD" -o makefile \
  --with EFR32MG24B220F1536IM48

# The Radio Configurator output must carry the Z2xZ8 DSSS inversion + FCD0 CRC
# overrides from the repo, whatever slc generated (or did not generate).
cp "$SRC/autogen_patches/rail_config.c" "$BUILD/autogen/rail_config.c"

# VCOM: XIAO MG24 USART0 TX=PA08, RX=PA09 (to the on-board USB bridge).
# slc-cli does not apply velux.pintool, so pin the values here.
python3 -I - "$BUILD/config/sl_iostream_usart_vcom_config.h" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
block = """// $[USART_SL_IOSTREAM_USART_VCOM]
#define SL_IOSTREAM_USART_VCOM_PERIPHERAL      USART0
#define SL_IOSTREAM_USART_VCOM_PERIPHERAL_NO   0

#define SL_IOSTREAM_USART_VCOM_TX_PORT         SL_GPIO_PORT_A
#define SL_IOSTREAM_USART_VCOM_TX_PIN          8

#define SL_IOSTREAM_USART_VCOM_RX_PORT         SL_GPIO_PORT_A
#define SL_IOSTREAM_USART_VCOM_RX_PIN          9
// [USART_SL_IOSTREAM_USART_VCOM]$"""
new, n = re.subn(r"// \$\[USART_SL_IOSTREAM_USART_VCOM\].*?// \[USART_SL_IOSTREAM_USART_VCOM\]\$",
                 lambda m: block, s, flags=re.S)
if n != 1:
    sys.exit("could not find VCOM pin block in " + p)
open(p, "w").write(new)
print("VCOM pins set to PA08/PA09")
PY

grep -q cli_velux "$BUILD/autogen/sl_cli_command_table.c" \
  || { echo "ERROR: 'velux' CLI command missing from autogen/sl_cli_command_table.c"; exit 1; }

export PATH="$GCC/bin:$PATH"
make -C "$BUILD" -f velux.Makefile -j"$(nproc)"

ls -l "$BUILD"/build/debug/velux.* 2>/dev/null || find "$BUILD/build" -name 'velux.*' -maxdepth 3
