# Pascal Script calls on AArch64

`arm64.inc` and `arm64sysv.S` let Pascal Script call the game's functions on AArch64. They come from
https://github.com/remobjects/pascalscript (`Source/`, commit `cd0271a6046477aecddca260ed91dcafad8d1109`, same license as
`../pascalscript_submodule/LICENSE.md`). The version in our submodule is older and only has `InvokeCall.inc` for ARM,
which needs `Rtti.Invoke` of a newer FPC than 3.2.2.

`arm64.inc` is altered to match the calling convention of FPC 3.2.2:
- Unmanaged results of more than 16 bytes are returned through `x8` only. The original also passed them in the first free
  register, which shifted all the parameters (f.e. `AIDefencePositionGetByIndex`).
- Records of 9..16 bytes are passed in two registers, not on the stack.
- Dynamic arrays passed by value are passed as the array pointer, not as the address of the variable (f.e. `ArrayRemoveIndexI`).
- Results of 3 and 5..7 bytes are written back with their exact size, the original overwrote the bytes after them.
- `Single` parameters on the stack are not converted to `Double`.
- `btU64` is removed, the submodule does not have it.

Not handled, the scripting API has nothing like this yet:
- Sets of 9..16 bytes passed by value.
- Static arrays of up to 16 bytes passed by value.
- Records with only floating point fields (up to 4 of the same type), as parameters or results. The calling convention has
  them in floating point registers.

`tools/patch-pascalscript.sh` makes `uPSRuntime.pas` include `arm64.inc`, `tools/android/build-lib.sh` assembles `arm64sysv.S`.
