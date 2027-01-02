# Pascal Script calls on 64-bit FPC

Pascal Script has to follow the calling convention of the compiler for calls between scripts and the game. For FPC on
64-bit systems other than Windows the submodule does that wrong or not at all, and so do newer versions of
https://github.com/remobjects/pascalscript (checked at `cd0271a6046477aecddca260ed91dcafad8d1109`). These files follow FPC 3.2.2
(`compiler/x86_64/cpupara.pas` and `compiler/aarch64/cpupara.pas`):

- `methods.inc`: calls from the game to a script through a method pointer, f.e. all script events and console commands
  (`KM_ScriptingEvents`). The submodule has an empty handler there, so scripts did nothing. For x86_64 and AArch64.
- `x64sysv.inc`: calls from a script to the game on x86_64, instead of `x64.inc`. For AArch64 see `../pascalscript_arm64`.
  Fixed compared to `x64.inc`:
  - Dynamic arrays by value are passed as the array pointer, not as the address of the variable (f.e. `ArrayRemoveIndexI`).
  - Sets of more than 4 bytes are passed and returned by reference (f.e. `ClosestUnitMultipleTypesEx`).
  - `Extended` is passed on the stack and returned in the x87 (f.e. `Power`), `Currency` is returned in the x87.
  - Records of 9..16 bytes and records with floating point fields are passed and returned in registers, bigger ones are
    passed on the stack.
  - `Single` parameters on the stack are not converted to `Double`.
- `stackvalues.inc`: used for calls from a script to the game on both. The game can run an event during such a call. When the
  script stack has to grow for that, Pascal Script moves it and the addresses of variables and results on it are not valid
  anymore. So the game gets the address of a buffer, which is copied back after the call.

An error in an event which was triggered by a call from a script does not affect that script, when the game handles the error.

`tools/patch-pascalscript.sh` makes `uPSRuntime.pas` include these files. Delphi and Windows builds don't use them.
`Utils/UnitTests/TestKM_PascalScript.pas` tests all kinds of parameters in both directions.

Not handled:
- `const` records of more than 16 bytes in functions registered for scripts on x86_64. FPC passes those by reference, but
  scripts don't know about the `const`. Use `var` or pass them by value.
- Method pointers as parameters of a script procedure which is called by the game (raises an exception).
- On AArch64, the types in the list of `../pascalscript_arm64/README.md` (raises an exception).
