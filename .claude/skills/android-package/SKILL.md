---
name: android-package
description: Build the Android APK: FPC aarch64-android libkam.so loaded by SDL2's Android activity, packaged with Gradle, installed via adb. Use for phase 3+ Android build/run/debug.
---
# Android packaging
- SDK: `~/Android/Sdk` (adb, build-tools, platforms). NDK: `$ANDROID_NDK_HOME`. JDK: `~/.local/jdk-21`.
- Layout (to be created): `android/` Gradle project based on SDL2's `android-project`. `app/src/main/jniLibs/arm64-v8a/` holds `libSDL2.so`, `libopenal.so` and `libkam.so` (renamed or loaded as `libmain.so`).
- Music (`src/media/KM_MusicStream.pas`) loads `libvorbisfile.so` (needs `libvorbis.so`, `libogg.so`) and `libmpg123.so` at runtime, bundle them too.
- The FPC library exports `SDL_main`. Build it with the aarch64-android cross FPC and link against the NDK sysroot.
- Build: `cd android && ./gradlew assembleDebug`. Install: `adb install -r app/build/outputs/apk/debug/app-debug.apk`. Logs: `adb logcat -s SDL KaM`.
- Fill in the real commands once the packaging ticket lands.
