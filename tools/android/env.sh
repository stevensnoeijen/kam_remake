# Shared settings of the tools/android scripts, to be sourced. Every value can be overridden from the environment
FPC_VERSION=3.2.2
: "${FPC_ANDROID_DIR:=$HOME/.local/fpc-android}"  # The cross-compiler is installed here
: "${ANDROID_API:=24}"                            # Minimal Android version (24 = 7.0)

if [ -z "${ANDROID_NDK_HOME:-}" ]; then
  # The newest NDK of the SDK
  ANDROID_NDK_HOME=$(ls -d "${ANDROID_HOME:-$HOME/Android/Sdk}"/ndk/* 2>/dev/null | sort -V | tail -n1)
fi
ndk_bin=$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin
if [ ! -x "$ndk_bin/clang" ]; then
  echo "No Android NDK found, set ANDROID_NDK_HOME" >&2
  exit 1
fi
ndk_sysroot=$ndk_bin/../sysroot/usr/lib/aarch64-linux-android
if [ ! -f "$ndk_sysroot/$ANDROID_API/crtbegin_so.o" ]; then
  echo "The NDK in $ANDROID_NDK_HOME does not support API level $ANDROID_API" >&2
  exit 1
fi

# Used by the wrappers in toolchain/
export ANDROID_NDK_HOME ANDROID_API

toolchain=$(cd "$(dirname "$0")" && pwd)/toolchain
fpc_cross=$FPC_ANDROID_DIR/lib/fpc/$FPC_VERSION/ppcrossa64
fpc_units=$FPC_ANDROID_DIR/lib/fpc/$FPC_VERSION/units/aarch64-android

# LazUtils is the only part of Lazarus the game needs on Android. It gets compiled from source together with the game
if [ -z "${LAZARUS_DIR:-}" ]; then
  LAZARUS_DIR=$(dirname "$(readlink -f "$(command -v lazbuild)")")
fi
