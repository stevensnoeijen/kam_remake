#!/bin/sh
# Builds and runs the localhost LNet multiplayer test (no game data needed).
# LAN discovery needs UDP broadcast to reach this machine. If a firewall (ufw) drops it, run
# the built test in a private network namespace:
#   unshare -rn sh -c 'ip link set lo up && ip route add default dev lo && <outdir>/LNetTest'
# Run `lazbuild KaM_Remake.lpi` once first: LCL units are taken from the Lazarus install.
set -e
cd "$(dirname "$0")/../.."
OUT="${1:-$(mktemp -d)}"
LAZ="${LAZARUS_DIR:-/usr/lib/lazarus/3.0}"
DIRS=$(sed -n 's/.*<OtherUnitFiles Value="\([^"]*\)".*/\1/p' KaM_Remake.lpi | head -1 | tr ';' '\n' | grep -v '\$(' | tr '\\' '/')
ARGS=""
for d in $DIRS; do ARGS="$ARGS -Fu$d -Fi$d"; done
for d in "$LAZ"/components/lazutils/lib/x86_64-linux "$LAZ"/lcl/units/x86_64-linux "$LAZ"/lcl/units/x86_64-linux/gtk2 \
         "$LAZ"/packager/units/x86_64-linux; do ARGS="$ARGS -Fu$d"; done
fpc -MDelphi -dBorland -dVer150 -dDelphi7 -dCompiler6_Up -dPUREPASCAL -dLCL -dLCLgtk2 -gl $ARGS -FU"$OUT" -FE"$OUT" Utils/LNetTest/LNetTest.lpr
"$OUT/LNetTest"
