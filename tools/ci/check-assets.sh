#!/bin/sh
# Fail if the commits in <base>..<head> add original Knights and Merchants game assets.
# Usage: check-assets.sh <base> [head]
# Only added files are checked: the Remake's own .wav/.dat files are already tracked.
set -eu
base=${1:?usage: check-assets.sh <base> [head]}
head=${2:-HEAD}

assets='\.(rxx?|bbm|lbm)$|^data/sfx/|^data/.*\.(dat|wav)$|^Sounds/.*\.wav$|^Music/'
# The Remake's own files under data/ which match the patterns above
own='^data/defines/(interp|mapelem)\.dat$'

list=$(mktemp)
trap 'rm -f "$list"' EXIT
# NUL separated, so that no file name gets quoted. Every commit counts (a file removed again
# later stays in history), -c shows files added by a merge commit itself, plus the net diff
git log -c --no-renames --diff-filter=A --name-only -z --format= "$base..$head" >"$list"
git diff --no-renames --diff-filter=A --name-only -z "$base...$head" >>"$list"
bad=$(grep -ziE "$assets" "$list" | grep -zivE "$own" | tr '\0' '\n' | sort -u)

if [ -n "$bad" ]; then
  echo "Original game assets must not be committed (rewrite the history of the branch):"
  printf '%s\n' "$bad"
  exit 1
fi
echo "No game assets added"
