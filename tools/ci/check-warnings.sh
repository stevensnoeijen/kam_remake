#!/bin/sh
# Fail if a full build emits more compiler warnings than tools/ci/warnings-baseline.txt.
# Usage: lazbuild -B KaM_Remake.lpi > build.log 2>&1; tools/ci/check-warnings.sh build.log
# The log must come from a full (-B) build: an incremental one only reports recompiled units.
# The baseline is for FPC 3.2.2 / Lazarus 3.0 (ubuntu-24.04). Lower it when you remove warnings.
set -eu
log=${1:?usage: check-warnings.sh <build.log>}
# Digits only: the file is checked out with CRLF line endings (.gitattributes)
baseline=$(tr -dc 0-9 <"$(dirname "$0")/warnings-baseline.txt")
[ -n "$baseline" ] || { echo "check-warnings: warnings-baseline.txt has no number" >&2; exit 1; }

# Only compiler messages "file(line,col) Warning: (id) text", not lazbuild's own warnings.
# Lazarus' own sources are skipped: whether lazbuild rebuilds its packages depends on the machine.
warnings=$(grep -E '\([0-9]+(,[0-9]+)?\) Warning: ' "$log" | grep -vE '^/usr/(lib|share)/lazarus/' || true)
if ! grep -q 'lines compiled' "$log"; then
  echo "check-warnings: $log has no finished compilation" >&2
  exit 1
fi
count=$(printf '%s' "$warnings" | grep -c . || true)

echo "Compiler warnings: $count (baseline $baseline)"
if [ "$count" -gt "$baseline" ]; then
  echo "New compiler warnings. All warnings of this build (compare with the base branch's log):"
  printf '%s\n' "$warnings" | sed "s#$PWD/##"
  exit 1
fi
if [ "$count" -lt "$baseline" ]; then
  echo "Below the baseline: lower tools/ci/warnings-baseline.txt to $count"
fi
