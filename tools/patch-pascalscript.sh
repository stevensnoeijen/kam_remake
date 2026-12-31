#!/bin/sh
# The pascalscript submodule (third party, we can't push to it) has one Delphi inline "var"
# which FPC 3.2.2 can't compile. Rewrite it in the working copy. Safe to run repeatedly.
# TODO: fork the submodule and commit the change there, then delete this script
set -e
file="$(dirname "$0")/../src/ext/pascalscript_submodule/Source/uPSCompiler.pas"
expr='GetTypeNo(BlockInfo, tmp).BaseType'

sed -i \
  -e '/var bType := GetTypeNo(BlockInfo, tmp)\.BaseType;/d' \
  -e "s/if not IsIntType(bType) and not (bType = btEnum) then/if not IsIntType($expr) and not ($expr = btEnum) then/" \
  "$file"

if grep -q 'var bType' "$file" || ! grep -qF "IsIntType($expr)" "$file"; then
  echo "patch-pascalscript: uPSCompiler.pas changed upstream, update this script" >&2
  exit 1
fi
