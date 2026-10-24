# Building VoiceClub on-device (Android, Termux + proot Ubuntu)

This device (aarch64 Android, no macOS/x86 machine) builds the **real APK**
natively. This document records the exact environment, because several pieces
of Google's toolchain are x86_64-only and had to be adapted.

## Why proot Ubuntu?

Flutter's Linux SDK ships an **arm64 Dart SDK**, but the Android build also
needs:

| Tool                 | Arch available        | Status on this device            |
|----------------------|-----------------------|----------------------------------|
| Dart / Flutter       | linux-arm64 ✓         | runs in Termux directly          |
| OpenJDK 17           | aarch64 ✓             | Ubuntu proot                     |
| Gradle / AGP / R8    | Java ✓                | Ubuntu proot                     |
| aapt2 (AGP override) | Termux bionic arm64 ✓ | `/data/data/com.termux/files/usr/bin/aapt2` |
| CMake / ninja        | native arm64 ✓        | Ubuntu proot                     |
| **NDK clang/ld.lld** | **x86_64 only** ✗     | qemu-user emulation (see below)  |
| gen_snapshot (AOT)   | linux-arm64 ✓         | Flutter cache                    |

The NDK has never shipped an arm64-host build, so its LLVM toolchain runs
under `qemu-x86_64` (user-mode emulation). The tools only *produce* aarch64
ELFs; correctness is unaffected.

## Environment (inside proot)

```sh
export ANDROID_SDK=/data/data/com.termux/files/home/android-sdk
export FLUTTER_ROOT=/data/data/com.termux/files/home/flutter-sdk
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-arm64
export FLUTTER_STORAGE_BASE_URL=https://storage.googleapis.com
export PATH=$FLUTTER_ROOT/bin:$ANDROID_SDK/cmdline-tools/latest/bin:$JAVA_HOME/bin:$PATH
```

All scripts in `~/` (`in_ubuntu.sh`, `stage*.sh`, `build_apk.sh`) set this up.

## NDK toolchain adaptation (the hard part)

NDK 26.3.11579264 at `$ANDROID_SDK/ndk/26.3.11579264`, prebuilt
`toolchains/llvm/prebuilt/linux-x86_64`:

1. **x86_64 runtime libs** are placed in `/usr/x86_64-linux-gnu/lib`
   (qemu's `-L` search path), curled as amd64 debs from
   `archive.ubuntu.com` (apt cannot be used: the carrier portal hijacks apt
   fetches, and ports.ubuntu.com publishes no amd64 indexes):
   - `libz.so.1` (clang/llvm tools)
   - `libxml2.so.2`, `liblzma.so.5` (ld.lld; resolute only has SONAME .so.16,
     so an older jammy build is used)
   - `libc++.so.1` + `libc++abi.so.1`: taken from the **NDK's own bundled**
     `lib/x86_64-unknown-linux-gnu/` (exact ABI match with clang 17)
   - `lib64/ld-linux-x86-64.so.2` symlink (PT_INTERP lookup)
2. **`bin/real/`**: the real x86_64 ELF binaries live here. Every invoked
   name (`clang`, `clang++`, `ld.lld`, `llvm-strip`, …) is a hardlink in
   `real/` (multi-call tools dispatch on argv[0]) plus a **wrapper script**
   in `bin/`:

   ```sh
   #!/bin/sh
   exec /usr/bin/qemu-x86_64 -0 "$0" -L /usr/x86_64-linux-gnu \
        ".../bin/real/clang++" "$@"
   ```

   `-0 "$0"` preserves argv[0] (clang++ vs clang, ld.lld vs lld).
3. `bin/lib -> ../lib` symlink so clang finds its resource dir even when its
   InstalledDir resolves to `bin/`.
4. **CMake**: the SDK's `cmake/3.22.1/bin/{cmake,ninja}` are symlinks to
   Ubuntu's native arm64 builds (no emulation needed); `source.properties`
   reports 3.22.1.

### Known limitation

A **combined compile+link** invocation (`clang++ foo.cc -o foo.so`) fails
with `unable to execute command` — the driver's re-exec of its cc1 child
does not survive the qemu/proot layer. **CMake/ninja invokes the compiler in
separate compile (`-c`) and link steps, both of which work**, so this does
not affect the build. Verified: Agora's `iris_rtc_rendering_android.cc`
compiles to a valid `ELF aarch64 ... for Android 24` shared object.

## Gradle overrides (`android/gradle.properties`)

```
org.gradle.jvmargs=-Xmx1024m -XX:MaxMetaspaceSize=512m ...
org.gradle.workers.max=2
kotlin.daemon.jvmargs=-Xmx512m
android.aapt2FromMavenOverride=/data/data/com.termux/files/usr/bin/aapt2
```

- aapt2: AGP 9.1.0 still honors this property (verified in the AGP jar);
  uses Termux's native bionic aapt2 instead of the x86_64 Maven one.
- zipalign: AGP 9 does not invoke an external zipalign at all (internal
  zipflinger); build-tools copies are symlinked anyway.
- minSdk = 24 (Agora requirement), release is debug-keystore signed.

## Building

From Termux:

```sh
./in_ubuntu.sh ~/build_apk.sh ~/build.log
```

Pipeline: `flutter pub get` → `flutter analyze` (errors fatal) →
`flutter build apk --release --verbose`. Output:
`voice_club/mobile/build/app/outputs/flutter-apk/app-release.apk`.

## iOS

Not buildable here (needs macOS + Xcode). See `IOS_BUILD.md` for the full
procedure on a Mac.
