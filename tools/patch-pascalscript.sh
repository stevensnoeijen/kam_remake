#!/bin/sh
# Fix the pascalscript submodule (third party, we can't push to it) for FPC 3.2.2 in the working copy.
# Safe to run repeatedly.
# TODO: fork the submodule and commit the changes there, then delete this script
set -e
source="$(dirname "$0")/../src/ext/pascalscript_submodule/Source"

# FPC can't compile the Delphi inline "var"
file="$source/uPSCompiler.pas"
expr='GetTypeNo(BlockInfo, tmp).BaseType'

sed -i \
  -e '/var bType := GetTypeNo(BlockInfo, tmp)\.BaseType;/d' \
  -e "s/if not IsIntType(bType) and not (bType = btEnum) then/if not IsIntType($expr) and not ($expr = btEnum) then/" \
  "$file"

if grep -q 'var bType' "$file" || ! grep -qF "IsIntType($expr)" "$file"; then
  echo "patch-pascalscript: uPSCompiler.pas changed upstream, update this script" >&2
  exit 1
fi

# AArch64: call functions with arm64.inc of a newer Pascal Script (src/ext/pascalscript_arm64) instead of InvokeCall.inc,
# which does not compile with FPC 3.2.2
file="$source/PascalScriptFPC.inc"
sed -i 's/{\$IF (defined(cpuaarch64) or defined(cpuarm))}/{$IF defined(cpuarm)}/' "$file"
if grep -q 'cpuaarch64' "$file"; then
  echo "patch-pascalscript: PascalScriptFPC.inc changed upstream, update this script" >&2
  exit 1
fi

file="$source/uPSRuntime.pas"
if ! grep -q 'arm64\.inc' "$file"; then
  sed -i 's/^\( *\){\$elseif defined(cpuarm)}\(\r\{0,1\}\)$/\1{$elseif defined(cpuaarch64)}\2\n\1  {$include arm64.inc}\2\n&/' "$file"
fi
if [ "$(grep -c '{\$include arm64\.inc}' "$file")" != 1 ]; then
  echo "patch-pascalscript: uPSRuntime.pas changed upstream, update this script" >&2
  exit 1
fi
