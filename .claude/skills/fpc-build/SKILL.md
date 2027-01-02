---
name: fpc-build
description: Build and run KaM Remake with FPC/Lazarus on Linux or for Android (aarch64), and read FPC compiler errors. Use for any compile, link or "does it build" step.
---
# FPC build
## Linux x86_64 (LCL/GTK2)
Verified with FPC 3.2.2 and Lazarus 3.0 (prereqs: `fpc`, `lazbuild`, `libsdl2-dev`, `libopenal-dev`, `libvorbis-dev`):

```sh
git submodule update --init src/ext/pascalscript_submodule
tools/patch-pascalscript.sh      # once per checkout, see below
lazbuild KaM_Remake.lpi          # binary: ./KaM_Remake, units: lib/x86_64-linux/
```

- `lazbuild -B KaM_Remake.lpi` forces a full rebuild. Use it after odd internal errors (`EListError`, "Internal error ..."), which come from stale `.ppu` files.
- Never `rm -rf lib`: `lib/vlc/` is tracked. Build output is only `lib/x86_64-linux/` and `KaM_Remake`.
- `tools/patch-pascalscript.sh` rewrites one Delphi inline `var` in the submodule and makes it use our code for calls between scripts and the game (`src/ext/pascalscript_fpc64`, `src/ext/pascalscript_arm64`). Run it again when it changes. It leaves the submodule dirty: don't commit that.
- New kind of parameter in the scripting API or a script event (record, set, ...): add it to `Utils/UnitTests/TestKM_PascalScript.pas`. The calling convention code fails silently or crashes when it gets a type wrong.
- Run: `./KaM_Remake`. Without the original game data it shows an error dialog, and after OK prints `Exception: unit.dat can not be found, Knights and Merchants game data is missing in "<dir>"` to stderr and exits with code 1. Logs are written to `Logs/`, settings to `$HOME/My Games/`.
- Data and writable files default to the binary's folder. Override with `--data-dir=` / `KAM_DATA_DIR` and `--user-dir=` / `KAM_USER_DIR`. In code use `GameDataDir`, `UserDataDir` or `GameAbsPath` (`KM_Defaults`), not `ExeDir`.

## Linux x86_64 (SDL2, no LCL)
```sh
lazbuild --build-mode=SDL2 KaM_Remake.lpi   # binary: ./KaM_Remake_SDL2, units: lib/x86_64-linux-SDL2/
```

- Defines `USE_SDL2`. Entry point and main loop: `src/platform/KM_SDLMain.pas`, window and GL context: `KM_SDLWindow.pas`. The LCL mode stays the default, build both after touching shared code.
- LCL widgets are not available. `src/platform/lcl/` has small stand-ins for `Forms`, `Controls`, `Dialogs`, `LCLIntf` etc. and is only on the search path of this mode. If shared code misses an identifier there, add it to the stand-in or put the code under `{$IFNDEF USE_SDL2}`.
- Errors (e.g. missing game data) go to stderr and an SDL message box, exit code 1.
- Test runs without windows on the desktop: `Xephyr :7 -screen 1280x900 &`, then `DISPLAY=:7 ./KaM_Remake_SDL2`. Fullscreen needs a window manager in there (e.g. `metacity`).

## Android arm64-v8a
Prereqs: the Linux ones (FPC 3.2.2 as bootstrap compiler, Lazarus for the LazUtils sources, patched pascalscript submodule), `curl`, `make` and an NDK (tested with 27.2). No root needed.

```sh
tools/android/setup-fpc-cross.sh   # once per machine, ~1 min: cross-compiler, RTL and packages into ~/.local/fpc-android
tools/patch-pascalscript.sh        # once per checkout, also adds the AArch64 calls
tools/android/build-lib.sh         # lib/aarch64-android/libmain.so, add -B for a full rebuild
```

- Override with `ANDROID_NDK_HOME` (default: newest in `~/Android/Sdk/ndk`), `ANDROID_API` (24), `FPC_ANDROID_DIR`, `LAZARUS_DIR`. The API level must be the same for both scripts.
- The library project is `src/platform/android/main.lpr`, with the defines and unit path of the `SDL2` mode (the path is read from the `.lpi`). It is not a lazbuild mode, since lazbuild would cross-compile the LCL as well.
- FPC defines `ANDROID` and `UNIX`, but not `LINUX`. Use `{$IFDEF ANDROID}` for Android-only code.
- The NDK has no GNU binutils: `tools/android/toolchain/` has wrappers which FPC runs as `as` and `ld`, on top of clang and lld.
- "Can't find unit X" only in this build: the case of the name in `uses` differs from the file name.
- Check the result: `llvm-readelf -hd` (AArch64, `NEEDED`) and `llvm-nm -D --defined-only` (just `SDL_main`), both in the NDK's `toolchains/llvm/prebuilt/linux-x86_64/bin`.

## Gotchas when porting Delphi code to FPC 3.2.2
- No inline `var`, no anonymous methods: declare in the `var` section, use methods or nested routines.
- No dotted unit names (`System.SysUtils`), `IOUtils`, `TStreamWriter` (see `KM_StreamWriter`), `TProc<T>` in SysUtils.
- Generics come from `Generics.Collections`: comparers take `constref`, no `TList.IndexOfItem`, sort arrays with `TArrayHelper<T>`.
- Delphi and FPC declare some RTL callbacks differently (`AssertErrorProc` takes `ShortString`): a wrong signature compiles with `@` and corrupts memory.
- `KM_FormMain.lfm` is generated: after changing the `.dfm` run `python3 tools/dfm2lfm.py`. A property LCL lacks fails only at runtime ("Unknown property"), add it to the script.
- Keep sources CRLF, and don't re-encode non-UTF-8 files.

## Debugging
- Errors: `file.pas(line,col) Error: ...`. Fix the **first** error only, then rebuild, because later errors cascade. "Can't find unit X" means a search path (`-Fu` in the `.lpi`) or a Windows-only unit that needs an `{$IFDEF}`.
- Exception text in gdb: `break fpc_raiseexception`, then `set language c` and `x/s *(char**)($rdi+8)`.
- Segfaults inside `SysGetMem` are heap corruption from earlier. To find the write, temporarily add `cmem` before `cthreads` in the `.lpr` and preload a guard-page allocator (or use valgrind).
