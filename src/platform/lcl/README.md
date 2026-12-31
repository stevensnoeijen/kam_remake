# LCL stand-ins for the SDL2 build

Shared code (UI controls, settings, map editor) uses a handful of LCL types and functions: `TMouseButton`, `TWindowState`,
`MessageDlg`, `Clipboard`, `GetKeyState` and so on. The units here have the same names as the LCL ones and offer just that
part on top of SDL2, so the shared code compiles unchanged and no widgetset gets linked.

Only the `SDL2` build mode and the Android build have this folder in their unit path. The LCL and Delphi builds must not see it.
