# Pascal Script calls on AArch64

`arm64.inc` and `arm64sysv.S` let Pascal Script call the game's functions on AArch64. They come from
https://github.com/remobjects/pascalscript (`Source/`, commit `cd0271a6046477aecddca260ed91dcafad8d1109`, same license as
`../pascalscript_submodule/LICENSE.md`). The version in our submodule is older and only has `InvokeCall.inc` for ARM,
which needs `Rtti.Invoke` of a newer FPC than 3.2.2.

`arm64.inc` is altered to match the calling convention of FPC 3.2.2:
- Unmanaged results of more than 16 bytes are returned through `x8` only. The original also passed them in the first free
  register, which shifted all the parameters (f.e. `AIDefencePositionGetByIndex`).
- Records of 9..16 bytes are passed in two registers, not on the stack.
- `Single` parameters on the stack are not converted to `Double`.
- `btU64` is removed, the submodule does not have it.

`tools/patch-pascalscript.sh` makes `uPSRuntime.pas` include `arm64.inc`, `tools/android/build-lib.sh` assembles `arm64sysv.S`.
