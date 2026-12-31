---
name: android-package
description: Build the Android APK: FPC aarch64-android libmain.so (built by tools/android/build-lib.sh) loaded by SDL2's Android activity, packaged with Gradle, installed via adb. Use for phase 3+ Android build/run/debug.
---
# Android packaging
- SDK: `~/Android/Sdk` (adb, build-tools, platforms). NDK: `$ANDROID_NDK_HOME`. JDK: `~/.local/jdk-21`.
- Layout (to be created): `android/` Gradle project based on SDL2's `android-project`. `app/src/main/jniLibs/arm64-v8a/` holds `libSDL2.so`, `libogg.so`, `libvorbis.so`, `libvorbisfile.so`, `libopenal.so` and the game as `libmain.so` (the name `SDLActivity` loads by default).
- Game library: `tools/android/build-lib.sh` (setup: fpc-build skill), then copy `lib/aarch64-android/libmain.so` to `jniLibs/arm64-v8a/`. It is for API 24+ and 16 KB pages, exports `SDL_main` and has debug info, which Gradle strips.
- `NEEDED`: `libSDL2.so`, `libogg.so`, `libvorbis.so`, `libvorbisfile.so` and system libraries. `libopenal.so` is loaded at runtime with `dlopen`.
- The game's units are initialized when the library is loaded, not in `SDL_main`. So `KAM_DATA_DIR` and `KAM_USER_DIR` must be set in the environment before `System.loadLibrary`.
- Build: `cd android && ./gradlew assembleDebug`. Install: `adb install -r app/build/outputs/apk/debug/app-debug.apk`. Logs: `adb logcat -s SDL KaM`.
- Fill in the real commands once the packaging ticket lands.
