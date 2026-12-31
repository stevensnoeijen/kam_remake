#!/bin/sh
# Builds and runs the localhost LNet multiplayer test (no game data needed).
# LAN discovery needs UDP broadcast to reach this machine. If a firewall (ufw) drops it, run
# the built test in a private network namespace:
#   unshare -rn sh -c 'ip link set lo up && ip route add default dev lo && <outdir>/LNetTest'
# Needs FPC and Lazarus (LCL units come from the install). Overrides: LAZARUS_DIR, LCL_PLATFORM.
set -e
cd "$(dirname "$0")/../.."
OUT="${1:-$(mktemp -d)}"
LAZ="${LAZARUS_DIR:-$(ls -d /usr/lib/lazarus/[0-9]* | sort -V | tail -n 1)}"
TARGET="$(fpc -iTP)-$(fpc -iTO)"
WS="${LCL_PLATFORM:-gtk2}"
DIRS=$(sed -n 's/.*<OtherUnitFiles Value="\([^"]*\)".*/\1/p' KaM_Remake.lpi | head -1 | tr ';' '\n' | grep -v '\$(' | tr '\\' '/')
ARGS=""
for d in $DIRS; do ARGS="$ARGS -Fu$d -Fi$d"; done
for d in "$LAZ/components/lazutils/lib/$TARGET" "$LAZ/lcl/units/$TARGET" "$LAZ/lcl/units/$TARGET/$WS" \
         "$LAZ/packager/units/$TARGET"; do ARGS="$ARGS -Fu$d"; done
fpc -MDelphi -dBorland -dVer150 -dDelphi7 -dCompiler6_Up -dPUREPASCAL -dLCL "-dLCL$WS" -gl $ARGS -FU"$OUT" -FE"$OUT" Utils/LNetTest/LNetTest.lpr
"$OUT/LNetTest"
