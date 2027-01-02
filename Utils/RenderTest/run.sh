#!/bin/sh
# Build RenderTest and run it with desktop OpenGL, OpenGL ES 3 and OpenGL ES 2. Exits non-zero on any failure.
# It needs no original game data. By default no display either (SDL's offscreen driver, picks the GPU through EGL).
# Mesa's software renderer in any X server: SDL_VIDEODRIVER=x11 LIBGL_ALWAYS_SOFTWARE=1 Utils/RenderTest/run.sh
set -e
cd "$(dirname "$0")/../.."
lazbuild Utils/RenderTest/RenderTest.lpi >/dev/null || lazbuild -B Utils/RenderTest/RenderTest.lpi
export KAM_DATA_DIR="$PWD" # For the fonts
export SDL_VIDEODRIVER="${SDL_VIDEODRIVER:-offscreen}"
for mode in "" --gles --gles=2; do
  lib/rendertest/RenderTest $mode
done
