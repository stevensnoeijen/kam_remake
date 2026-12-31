#!/bin/sh
# Fail if the commits in <base>..<head> add original Knights and Merchants game assets.
# Usage: check-assets.sh <base> [head]
# Only added files are checked: the Remake's own .wav/.dat files are already tracked.
set -eu
base=${1:?usage: check-assets.sh <base> [head]}
head=${2:-HEAD}

# Every commit counts (a file removed again later stays in history), plus the net diff for merges
added=$(
  git -c core.quotePath=false log --no-renames --diff-filter=A --name-only --format= "$base..$head"
  git -c core.quotePath=false diff --no-renames --diff-filter=A --name-only "$base...$head"
)
bad=$(printf '%s\n' "$added" | grep -iE '\.rxx?$|^data/defines/.*\.dat$|^Sounds/.*\.wav$|^Music/' | sort -u || true)

if [ -n "$bad" ]; then
  echo "Original game assets must not be committed (rewrite the history of the branch):"
  printf '%s\n' "$bad"
  exit 1
fi
echo "No game assets added"
