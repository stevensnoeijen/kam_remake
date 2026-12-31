# KaM Remake — Android port

Fork of reyandme/kam_remake (`upstream`). Work happens on `origin` (stevensnoeijen/kam_remake). The integration branch is **`android`** (the default branch): base branches on `origin/android` and target PRs at `android` (stacked PRs target their parent branch). `master` stays an untouched mirror of upstream. **Never push to upstream.** License: AGPL-3.0, and the port stays AGPL. No original game assets are committed. The game starts only once the user supplies their own Knights and Merchants files.

## Layout
- `KaM_Remake.lpr` / `.lpi`: Lazarus/FPC project (`.dpr`/`.dproj` are Delphi, keep them building where it's cheap). `KaM_Remake.inc`: global defines.
- `src/KM_Main.pas`, `src/forms/KM_FormMain.pas`: LCL window and main loop (to be replaced by SDL2).
- `src/render/`: OpenGL via `dglOpenGL`. Fixed-function calls live in RenderUI, RenderAux, RenderPool and RenderTerrain (terrain already uses VBOs), and are being replaced with `KM_RenderBatch`, `KM_RenderMatrix` and `KM_RenderShaders` (see the `gles-port` skill). New drawing code uses those only.
- `src/media/KM_Music.pas` (BASS/libZPlay behind `USEBASS`/`USELIBZPLAY`), `KM_Sound*.pas` (OpenAL).
- `src/net/KM_Net*LNet.pas`: cross-platform networking. Overbyte (ICS) is Windows-only.
- `src/ext/pascalscript_submodule`: required submodule (`git submodule update --init src/ext/pascalscript_submodule`).
- Game data is read relative to `ExeDir` (`data/`, `Sounds/`, `Music/`). This will move to a configurable data dir.
- Skip for mobile v1: `src/maped`, video (VLC), the crash reporter (madExcept).

## Build
See `.claude/skills/fpc-build`. Linux: run `tools/patch-pascalscript.sh` once per checkout (after the submodule init), then `lazbuild KaM_Remake.lpi`.

## PR gate
Every PR must pass the `Build`, `Tests` and `Lint` checks (`.github/workflows/pr.yml`, scripts in `tools/ci/`) before merging: build with no new compiler warnings, smoke check, unit tests (`tools/ci/run-tests.sh`), `{$IFDEF}` balance and no original game assets. Details in `.claude/skills/ticket-workflow`.

## Conventions
- Platform code goes behind `{$IFDEF ...}`. Don't break the Windows/Delphi paths; keep `{$IFDEF MSWINDOWS}` branches intact.
- Units are named `KM_*.pas` with 2-space indentation. Match the surrounding style.
- Keep each PR small and tied to one issue (`Closes #n`).

## Port plan (phases = `phase:*` labels)
1. Linux SDL2 build (SDL2 window/GL context replaces the LCL form).
2. Renderer to GLES2/3 (VBO + shaders), tested on Linux with a GLES context.
3. Android packaging: FPC aarch64-android `libkam.so` + SDL2 activity + Gradle APK.
4. Touch, UI scaling, audio/music, storage paths on Android.
5. First-run screen (Kotlin): import the original files (folder/ZIP) or download them via GOG login + innoextract.
6. Later: map editor, gamepad, Play Store.

## Ticket workflow
Issues on stevensnoeijen/kam_remake carry `phase:`, `area:`, `model:`, `effort:` and `size:` labels. The Roadmap issue lists the dependency order. Each ticket gets its own worktree, branch and PR. See `.claude/skills/ticket-workflow`.
Rules: max 2 tickets in progress; every ticket is labelled `verify:auto` (auto-merge after build + reviewer) or `verify:user` (PR stays open with "How to verify" and the user is notified); dependent work stacks on unmerged `verify:user` PRs; keep going until no tickets are left.
