#!/bin/sh
# Headless startup check: without the original game data the game must get as far as
# loading data/defines/unit.dat. It then shows an "Error" dialog; after OK it prints the
# error to stderr and exits. Needs a finished build, xvfb and xdotool.
cd "$(dirname "$0")/../.."
[ -n "${SMOKE_IN_XVFB:-}" ] || exec env SMOKE_IN_XVFB=1 xvfb-run -a tools/ci/smoke.sh

log=$(mktemp)
trap 'rm -f "$log"' EXIT
timeout 60 ./KaM_Remake >"$log" 2>&1 &
game=$!

# Press Return on the error dialog as soon as it shows up
while kill -0 "$game" 2>/dev/null; do
  dialog=$(xdotool search --onlyvisible --name '^Error$' 2>/dev/null | head -n1)
  if [ -n "$dialog" ]; then
    sleep 1
    xdotool windowfocus --sync "$dialog" key Return
  fi
  sleep 1
done
wait "$game"
code=$?

cat "$log"
if ! grep -q 'unit.dat can not be found' "$log"; then
  echo "smoke: expected the missing unit.dat error (exit code was $code)" >&2
  exit 1
fi
echo "smoke: OK"
