#!/bin/sh
# Build and run the FPC console unit tests (Utils/UnitTests). Exits non-zero on any failure or error.
set -e
cd "$(dirname "$0")/../.."
lazbuild -B Utils/UnitTests/UnitTestsFPC.lpi
lib/unittests/UnitTestsFPC --all --format=plain
