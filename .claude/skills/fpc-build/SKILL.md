---
name: fpc-build
description: Build and run KaM Remake with FPC/Lazarus on Linux or for Android (aarch64), and read FPC compiler errors. Use for any compile, link or "does it build" step.
---
# FPC build
- Prereqs: `fpc` (>=3.2.2), `lazbuild`, `libsdl2-dev`, `libopenal-dev`. Android: an FPC cross-compiler for aarch64-android plus the NDK (`$ANDROID_NDK_HOME`).
- Submodule: `git submodule update --init src/ext/pascalscript_submodule`.
- Linux: `lazbuild KaM_Remake.lpi` (add `--build-mode=<mode>` once the SDL2 modes exist). Logs go to `$PANE_SCRATCH_DIR` or the scratchpad.
- Run: the binary needs the original game data next to it or in the configured data dir. Without data, just check that it launches up to the "missing data" message.
- Reading errors: `file.pas(line,col) Error: ...`. Fix the **first** error only, then rebuild, because later errors cascade. "Can't find unit X" means a search path (`-Fu` in the `.lpi`) or a Windows-only unit that needs an `{$IFDEF}`.
- Update this file with the real commands and build modes as they get established.
