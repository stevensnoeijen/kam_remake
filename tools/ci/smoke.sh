#!/bin/sh
# Headless startup check: without the original game data the game must get as far as
# loading data/defines/unit.dat and stop there. Needs a finished build and xvfb.
cd "$(dirname "$0")/../.."
out=$(timeout 60 xvfb-run -a ./KaM_Remake 2>&1)
code=$?
printf '%s\n' "$out"
if ! printf '%s' "$out" | grep -q 'unit.dat can not be found'; then
  echo "smoke: expected the missing unit.dat error (exit code was $code)" >&2
  exit 1
fi
echo "smoke: OK"
