#!/bin/sh
# Cross-compile the game into libmain.so for Android arm64-v8a. SDLActivity loads it and calls SDL_main.
# Run tools/android/setup-fpc-cross.sh first. Options are passed to the compiler, f.e. -B for a full rebuild.
set -eu
. "$(dirname "$0")/env.sh"
cd "$(dirname "$0")/../.."

if [ ! -x "$fpc_cross" ]; then
  echo "No cross-compiler in $FPC_ANDROID_DIR, run tools/android/setup-fpc-cross.sh" >&2
  exit 1
fi

lazutils=$LAZARUS_DIR/components/lazutils
if [ ! -f "$lazutils/lazutf8.pas" ]; then
  echo "No Lazarus sources in $LAZARUS_DIR, set LAZARUS_DIR" >&2
  exit 1
fi

out=lib/aarch64-android
mkdir -p "$out/stubs" "$out/lazutils"

# The game links with these libraries, which are built and packaged separately (#16). The linker only needs to
# find files with the right name, it accepts unresolved symbols in a shared library.
# libopenal.so is missing here because the game loads it at runtime
"$toolchain/aarch64-linux-android-as" -o "$out/stubs/empty.o" /dev/null
for lib in SDL2 ogg vorbis vorbisfile; do
  "$toolchain/aarch64-linux-android-ld" -shared -soname "lib$lib.so" -o "$out/stubs/lib$lib.so" "$out/stubs/empty.o"
done

# The unit path is the one of the SDL2 build mode
units=$(tr -d '\r' <KaM_Remake.lpi | sed -n '/ Name="SDL2">/,/<\/CompilerOptions>/s/.*<OtherUnitFiles Value="\([^"]*\)".*/\1/p' | tr '\\' /)
[ -n "$units" ] || { echo "No unit path of the SDL2 build mode found in KaM_Remake.lpi" >&2; exit 1; }

# -n: don't read the fpc.cfg of the host
compile() {
  "$fpc_cross" -n -Tandroid -Paarch64 -O1 -g -gl "-Fu$fpc_units/*" "-FD$toolchain" -XPaarch64-linux-android- "$@"
}

# The few LazUtils units the game uses, with the options of their own package
for unit in fileutil lconvencoding laz2_xmlread laz2_xmlwrite; do
  compile -MObjFPC -Scghi "-Fu$lazutils" "-Fi$lazutils" "-FU$out/lazutils" "$lazutils/$unit.pas"
done

# Pascal Script calls
pascalscript=src/ext/pascalscript_arm64
"$ndk_bin/clang" "--target=aarch64-linux-android$ANDROID_API" -c "$pascalscript/arm64sysv.S" -o "$out/arm64sysv-linux.o"

compile -MDelphi -Sa -Cirot -dBorland -dVer150 -dDelphi7 -dCompiler6_Up -dPUREPASCAL -dUSE_SDL2 \
  "-Fu$out/lazutils" "-Fu$units" "-Fi$units;$pascalscript" "-FU$out" \
  "-Fo$out" "-Fl$ndk_sysroot/$ANDROID_API" "-Fl$out/stubs" -k-zmax-page-size=16384 \
  "-o$out/libmain.so" "$@" src/platform/android/main.lpr
echo "Built: $out/libmain.so"
