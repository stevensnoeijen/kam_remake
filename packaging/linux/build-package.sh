#!/usr/bin/env bash
# Build KaM Remake for Linux x86_64 and package it.
# Output in dist/: KaM_Remake-<ver>-x86_64.AppImage and KaM_Remake-<ver>-linux-x86_64.tar.gz
#
#   packaging/linux/build-package.sh [--no-build] [--no-appimage]
#
# Needs fpc, lazbuild, libopenal1 (and libgtk2.0-dev, libvorbis-dev to build).
# appimagetool is used from PATH or downloaded into ~/.cache/kam_remake.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
BUILD=1 APPIMAGE=1
for a in "$@"; do
  case "$a" in
    --no-build) BUILD=0 ;;
    --no-appimage) APPIMAGE=0 ;;
    *) echo "unknown option $a" >&2; exit 2 ;;
  esac
done

VERSION="$(git describe --tags --always --dirty 2>/dev/null || echo dev)"
ARCH=x86_64
DIST="$ROOT/dist"
APPDIR="$DIST/AppDir"

if [ "$BUILD" = 1 ]; then
  git submodule update --init src/ext/pascalscript_submodule
  tools/patch-pascalscript.sh
  lazbuild KaM_Remake.lpi
fi
[ -x KaM_Remake ] || { echo "KaM_Remake binary missing, build first" >&2; exit 1; }

rm -rf "$APPDIR"; mkdir -p "$APPDIR/usr/bin" "$APPDIR/usr/lib" "$APPDIR/usr/share/kam_remake" \
  "$APPDIR/usr/share/applications" "$APPDIR/usr/share/icons/hicolor/256x256/apps"

# Binary (stripped: 65 MB -> a fraction) and launcher
install -m755 KaM_Remake "$APPDIR/usr/bin/KaM_Remake"
strip "$APPDIR/usr/bin/KaM_Remake"
install -m755 packaging/linux/kam-remake.sh "$APPDIR/usr/bin/kam-remake"

# The remake's own data files (tracked in git, never the original game assets)
git ls-files -z data Sounds | xargs -0 -I{} cp --parents {} "$APPDIR/usr/share/kam_remake/"
echo "$VERSION" > "$APPDIR/usr/share/kam_remake/VERSION"
cp LICENSE.txt "$APPDIR/usr/share/kam_remake/"

# OpenAL is loaded with dlopen, so ldd doesn't list it; bundle it.
OAL="$(ldconfig -p | sed -n 's/.*libopenal\.so\.1 (libc6,x86-64) => //p' | head -n1)"
if [ -n "$OAL" ]; then
  cp -L "$OAL" "$APPDIR/usr/lib/libopenal.so.1"
else
  echo "warning: libopenal.so.1 not found, the package will rely on the system one" >&2
fi

# Desktop integration
install -m644 packaging/linux/kam-remake.desktop "$APPDIR/usr/share/applications/"
install -m644 KaM_Remake_Icon.png "$APPDIR/usr/share/icons/hicolor/256x256/apps/kam-remake.png"
cp packaging/linux/kam-remake.desktop "$APPDIR/"
cp KaM_Remake_Icon.png "$APPDIR/kam-remake.png"
ln -sf usr/bin/kam-remake "$APPDIR/AppRun"

# tar.gz (always)
TARNAME="KaM_Remake-$VERSION-linux-$ARCH"
rm -rf "$DIST/$TARNAME"; cp -a "$APPDIR/usr" "$DIST/$TARNAME"
cp packaging/linux/README-linux.txt "$DIST/$TARNAME/README.txt"
tar -C "$DIST" -czf "$DIST/$TARNAME.tar.gz" "$TARNAME"
rm -rf "$DIST/$TARNAME"
echo "built $DIST/$TARNAME.tar.gz"

# AppImage
if [ "$APPIMAGE" = 1 ]; then
  TOOL="$(command -v appimagetool || true)"
  if [ -z "$TOOL" ]; then
    TOOL="${XDG_CACHE_HOME:-$HOME/.cache}/kam_remake/appimagetool-$ARCH.AppImage"
    if [ ! -x "$TOOL" ]; then
      mkdir -p "$(dirname "$TOOL")"
      curl -fsSL -o "$TOOL.part" \
        "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-$ARCH.AppImage"
      chmod +x "$TOOL.part"; mv "$TOOL.part" "$TOOL"
    fi
  fi
  OUT="$DIST/KaM_Remake-$VERSION-$ARCH.AppImage"
  # --appimage-extract-and-run: works without FUSE (CI containers)
  ARCH=$ARCH "$TOOL" --appimage-extract-and-run "$APPDIR" "$OUT" >/dev/null 2>&1 \
    || ARCH=$ARCH "$TOOL" "$APPDIR" "$OUT"
  echo "built $OUT"
fi
