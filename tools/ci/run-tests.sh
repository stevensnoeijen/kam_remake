#!/bin/sh
# Build and run the FPC console unit tests (Utils/UnitTests). Exits non-zero on any failure or error.
# Needs the pascalscript submodule, patched with tools/patch-pascalscript.sh
set -e
cd "$(dirname "$0")/../.."
lazbuild -B Utils/UnitTests/UnitTestsFPC.lpi
lib/unittests/UnitTestsFPC --all --format=plain
