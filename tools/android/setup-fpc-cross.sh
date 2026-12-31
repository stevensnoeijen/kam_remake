#!/bin/sh
# Build the FPC cross-compiler for aarch64-android with its RTL and packages, and install it into
# $FPC_ANDROID_DIR (default ~/.local/fpc-android). No root needed.
# Needs: an installed FPC 3.2.2 (bootstrap compiler), make, curl and an Android NDK.
set -eu
. "$(dirname "$0")/env.sh"

if [ "$(fpc -iV)" != "$FPC_VERSION" ]; then
  echo "FPC $FPC_VERSION is needed to build FPC $FPC_VERSION" >&2
  exit 1
fi

src_dir=$FPC_ANDROID_DIR/src
archive=$src_dir/fpc-$FPC_VERSION.source.tar.gz
sha256=d542e349de246843d4f164829953d1f5b864126c5b62fd17c9b45b33e23d2f44
mkdir -p "$src_dir"

check_archive() { echo "$sha256  $archive" | sha256sum -c --status 2>/dev/null; }
if ! check_archive; then
  curl -fL --retry 3 -o "$archive" \
    "https://downloads.freepascal.org/fpc/dist/$FPC_VERSION/source/fpc-$FPC_VERSION.source.tar.gz"
  check_archive || { echo "Checksum mismatch: $archive" >&2; exit 1; }
fi

rm -rf "$src_dir/fpc-$FPC_VERSION"
tar xzf "$archive" -C "$src_dir"
cd "$src_dir/fpc-$FPC_VERSION"

jobs=$(nproc)
log=$FPC_ANDROID_DIR/build.log
echo "Building, log: $log"
run_make() {
  make "$@" PP="$(command -v "$(fpc -PB)")" OS_TARGET=android CPU_TARGET=aarch64 \
    CROSSBINDIR="$toolchain" BINUTILSPREFIX=aarch64-linux-android- \
    CROSSOPT="-Fl$ndk_sysroot/$ANDROID_API" \
    INSTALL_PREFIX="$FPC_ANDROID_DIR" FPMAKEOPT="-T $jobs" >>"$log" 2>&1 ||
    { tail -n 30 "$log" >&2; exit 1; }
}
: >"$log"
run_make crossall
run_make crossinstall

test -x "$fpc_cross"
test -f "$fpc_units/rtl/system.ppu"
cd "$src_dir"
rm -rf "fpc-$FPC_VERSION"
echo "Installed: $fpc_cross"
