# Flutter + Rust via cbindgen + ffigen: an app from scratch

> 🇷🇺 [Русская версия](flutter-rust-ffigen-start.md) · 🇬🇧 English

This is a step-by-step guide: from an empty folder to a Flutter app where a button calls a Rust function. You write the Rust, and the C header and the Dart bindings are generated automatically.

> **Verified on December 7, 2026** on macOS (Apple Silicon): Flutter 3.50.2, Dart 3.14.2, cargo 1.100, cbindgen 0.29.4, ffigen 23.0.0, hooks / code_assets 2.2.0.
> These passed: `cargo test`, `flutter test` (2 tests), `flutter analyze`, `flutter build macos --debug`, `flutter build ios --simulator --debug` (x86_64 + arm64) and `flutter build ios --debug --no-codesign`.
> **Android** was verified on an arm64 emulator (Android 13). `flutter build apk --debug` puts `libnative.so` for arm64-v8a, armeabi-v7a and x86_64 into the APK. With `flutter run`, button taps call Rust and the logs show no errors.
> **Not verified:** Windows, Linux and a real Android device. The code for them is there, but I did not run it.

---

## Installation: by hand or with mise

What the project needs:
- Flutter;
- Rust (through `rustup`) with targets for your platforms;
- cbindgen.

System pieces are installed separately, per the "Before you run" table below: Xcode (macOS/iOS), Android Studio with the NDK (Android), Visual Studio with C++ (Windows), libclang (Linux, for ffigen).

There are two ways:
- **by hand** — the commands are in step 1;
- **with [mise](https://mise.jdx.dev)**, described below. The versions live in `mise.toml` in the project root, and anyone who clones the project installs everything with one command, `mise install`.

### With mise

1. Install mise (once per computer):
   ```bash
   brew install mise
   ```
   Without Homebrew (Linux): `curl https://mise.run | sh`. Then hook mise into your shell so the tools from `mise.toml` are on `PATH`:
   ```bash
   echo 'eval "$(mise activate zsh)"' >> ~/.zshrc
   ```
2. Put `mise.toml` in the project root, next to `pubspec.yaml`:
   ```toml
   # Everything the project needs: mise trust && mise install
   # https://mise.jdx.dev

   [tools]
   flutter = "3.50.2"
   # Rust is installed through rustup; targets are the platforms we build for.
   rust = { version = "stable", targets = [
     "aarch64-apple-darwin", "x86_64-apple-darwin",                  # macOS
     "aarch64-apple-ios", "aarch64-apple-ios-sim", "x86_64-apple-ios", # iOS
     "aarch64-linux-android", "armv7-linux-androideabi", "x86_64-linux-android", # Android
   ] }
   "cargo:cbindgen" = "0.29.4"

   [tasks.gen]
   description = "cbindgen + ffigen: regenerate native.h and native_bindings.g.dart"
   run = "dart run tool/ffigen.dart"

   [tasks.test]
   description = "Rust and Flutter tests"
   run = ["cargo test --manifest-path native/Cargo.toml", "flutter test"]

   [tasks.check]
   description = "analyze + tests"
   depends = ["test"]
   run = "flutter analyze"
   ```
3. Let mise read this file and install everything:
   ```bash
   mise trust
   ```
   ```bash
   mise install
   ```
4. Work as usual. The tasks from `mise.toml`:
   ```bash
   mise run gen
   ```
   ```bash
   mise run check
   ```
   In a shell with mise hooked in, `flutter run -d macos` works as usual. Without the hook: `mise exec -- flutter run -d macos`.

**What each `[tools]` line does:**
- **`flutter = "3.50.2"`** downloads the Flutter SDK into `~/.local/share/mise/installs/flutter/3.50.2/`. During the check the download was 2.1 GB, and it takes 4 GB on disk.
- **`rust = { version = "stable", targets = [...] }`.** mise calls `rustup`, and installs it first if it is missing. rustup installs the `stable` toolchain and all listed targets into the usual `~/.rustup`. Keep only the platforms you need in `targets`. For Windows and Linux, add their targets from the "Before you run" table.
- **`"cargo:cbindgen" = "0.29.4"`** builds cbindgen with `cargo install` into mise's directory. During the check this took 18 s.

**Pitfalls (verified):**
- **The first install is slow.** Rust with 8 targets took about 11 minutes, almost all of it downloading. After that `mise install` is instant.
- **`mise exec` and `mise run` install whatever is missing.** During the check, `mise exec` downloaded the Flutter from `mise.toml` even though a global Flutter was already installed. If you already have Flutter and don't want a second one, remove the `flutter` line from `mise.toml`. To remove the extra one: `mise uninstall flutter@3.50.2`.
- **Why `stable` and not an exact Rust version.** mise sets `RUSTUP_TOOLCHAIN`, and the hook runs cargo in the environment Flutter was started in. Outside mise, for example from an IDE without mise, rustup uses the default toolchain (`rustup default`, usually `stable`). With `stable` that is the same toolchain, so the targets installed through mise are visible without mise too. Verified: `rustup target list --installed` outside mise shows all of them. If you pin, say, `"1.100.0"`, then outside mise the hook picks a different toolchain without the targets and fails with `can't find crate for std`.
- **Your IDE does not know about mise.** In Android Studio or VS Code, set the Flutter SDK path to the output of this command:
  ```bash
  mise where flutter
  ```
- **An old global cbindgen shadows the mise one.** If cbindgen was already installed with `cargo install`, it lives in `~/.cargo/bin`, which comes before mise's directory on `PATH`. Verified: `mise exec -- which cbindgen` printed `~/.cargo/bin/cbindgen`. To use the version from `mise.toml`, remove the old one:
  ```bash
  cargo uninstall cbindgen
  ```
- **mise does not install Xcode, Android Studio, the NDK or Visual Studio.** You still install those yourself.

> **Verified** on a copy of the project (mise 2026.11.16, macOS Apple Silicon):
> - `mise install` installed Flutter 3.50.2, Rust stable with 8 targets, and cbindgen 0.29.4;
> - `mise run gen` generated the bindings;
> - `mise run check`: `cargo test` (2 tests), `flutter test`, and `flutter analyze` with no issues;
> - `mise exec -- flutter build macos --release` built `native.framework` for x86_64 and arm64.
>
> **Not verified:** mise on Linux and Windows, launching from an IDE.

---

## Before you run: what each platform needs

**Rust is built separately for every platform you run the app on.** Each one needs its own Rust target: the Rust standard library (`std`), prebuilt for that platform. `rustup` installs it only for your own computer; you add the other targets yourself with `rustup target add`. If the target is missing, the build fails with `can't find crate for std ... target may not be installed` (see the walkthrough in section 9).

So before the first `flutter run` on a new platform, install what **that platform** needs:

| Where you run | Where you can build | Rust targets (`rustup target add ...`) | What else you need | Command |
| --- | --- | --- | --- | --- |
| macOS | on a Mac only | `aarch64-apple-darwin` (already installed on Apple Silicon); for release also `x86_64-apple-darwin` | Xcode | `flutter run -d macos` |
| iPhone | on a Mac only | `aarch64-apple-ios` | Xcode, signing (Apple ID) | `flutter run -d <iPhone>` |
| iOS simulator | on a Mac only | `aarch64-apple-ios-sim` **and** `x86_64-apple-ios` (both are needed) | Xcode | `flutter run -d <simulator>` |
| Android (device or emulator) | on any OS | `aarch64-linux-android armv7-linux-androideabi x86_64-linux-android` (install all three) | NDK: Android Studio → SDK Manager → SDK Tools → NDK | `flutter run -d <android>`, `flutter build apk` |
| Windows | on Windows only | `x86_64-pc-windows-msvc` (already installed on Windows x64); for ARM laptops `aarch64-pc-windows-msvc` | Visual Studio with "Desktop development with C++" | `flutter run -d windows` |
| Linux | on Linux only | `x86_64-unknown-linux-gnu` (already installed on Linux x64) | what Flutter needs for Linux (`clang cmake ninja-build pkg-config libgtk-3-dev`); for ffigen also `libclang-dev` | `flutter run -d linux` |
| Web | — | — | **does not work** through FFI (section 10) | — |

Verified for macOS, iOS and Android (emulator). I did not run Windows or Linux.

Which targets are already installed:

```bash
rustup target list --installed
```

Which devices Flutter sees (the name for `-d`):

```bash
flutter devices
```

### Android: how to run (verified)

Verified on `rusttest3`, built from this guide: arm64 emulator, Android 13.

1. Rust targets, once:
   ```bash
   rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
   ```
2. NDK. Check that it is installed (macOS):
   ```bash
   ls ~/Library/Android/sdk/ndk
   ```
   If the folder is missing, install the NDK in Android Studio → SDK Manager → SDK Tools → NDK (Side by side).
3. Emulator. List them and launch the one you need:
   ```bash
   flutter emulators
   ```
   ```bash
   flutter emulators --launch <id>
   ```
   If it says `The Android emulator exited with code 1`, check `adb devices` first. Often the emulator is already running, and a second instance of the same AVD does not start (that happened during the check; the error text is `Running multiple emulators with the same AVD`). Then just run the app on the one that is already up.
4. Run. The device name comes from `flutter devices`, for example `emulator-5554`:
   ```bash
   flutter run -d emulator-5554
   ```
   The first Android build is slow: Gradle plus cargo. `flutter build apk --debug` took about 1 min 45 s during the check.
5. Check that Rust made it into the APK:
   ```bash
   unzip -l build/app/outputs/flutter-apk/app-debug.apk | grep libnative
   ```
   You should see three lines: `lib/arm64-v8a/`, `lib/armeabi-v7a/` and `lib/x86_64/libnative.so`. During the check all six functions were exported, and the segment alignment was 16 KB (`0x4000`), as Google Play requires.

---

## 0. How it works

```
native/src/lib.rs                 ← you write Rust: #[unsafe(no_mangle)] pub extern "C" fn ...
      │ cbindgen                    (you run it: dart run tool/ffigen.dart)
      ▼
native/include/native.h           ← C header, generated
      │ ffigen                      (the same script)
      ▼
lib/src/native_bindings.g.dart    ← Dart @Native functions, generated
      │
lib/src/native.dart               ← your wrapper: int/String outside, pointers inside
      │
lib/main.dart                     ← the UI calls Native.add(...)

hook/build.dart                   ← runs BY ITSELF on flutter run/build/test:
                                     cargo build for the right platform → libnative.so/.dylib/.dll
```

Remember two rules:
1. **Changed a Rust function signature** (added, renamed, changed types)? Run `dart run tool/ffigen.dart`.
2. **Changed only a function body?** You do not need to run anything: the hook rebuilds Rust on `flutter run`. Hot reload does not rebuild Rust, so do a full restart.

---

## 1. Install the tools (once)

Everything in this step except Xcode and the NDK can be installed with one command through mise: see "Installation: by hand or with mise" at the top of the file.

Rust: https://rustup.rs

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
```

cbindgen (Rust → C header):

```bash
cargo install cbindgen
```

libclang for ffigen. On macOS you need Xcode and the Command Line Tools:

```bash
xcode-select --install
```

On Linux: `sudo apt-get install libclang-dev`. On Windows: Visual Studio with "Desktop development with C++" and `winget install -e --id LLVM.LLVM`.

Rust targets for mobile platforms. Install only the ones you build for:

```bash
rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios
```

```bash
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
```

For Android you also need the NDK: Android Studio → SDK Manager → SDK Tools → NDK (Side by side).

For a macOS release build. It builds for Apple Silicon and Intel at once, so you need both targets. One of them, for your Mac, is already installed:

```bash
rustup target add aarch64-apple-darwin x86_64-apple-darwin
```

Check:

```bash
cargo --version && cbindgen --version && flutter --version
```

---

## 2. Create the project

```bash
flutter create --org dev.example ffi_hello
```

```bash
cd ffi_hello
```

Dependencies. `ffi` is needed for strings and `calloc`, `hooks` and `code_assets` for building Rust, and `ffigen` goes in dev only, because only you need it for generation:

```bash
flutter pub add ffi hooks code_assets dev:ffigen
```

The Rust library in the `native/` folder. The `--vcs none` flag is required, otherwise cargo creates a nested `.git` inside the project:

```bash
cargo new --lib --vcs none native
```

Folders for the hook and the generator:

```bash
mkdir -p hook tool
```

To avoid committing the Rust build:

```bash
printf '\n# Rust\n/native/target/\n' >> .gitignore
```

The resulting structure (the Flutter folders `android/ ios/ macos/ ...` are not shown):

```
ffi_hello/
├── native/
│   ├── Cargo.toml
│   ├── build.rs
│   ├── cbindgen.toml
│   ├── include/native.h          (will be generated)
│   └── src/lib.rs
├── tool/ffigen.dart
├── hook/build.dart
├── lib/
│   ├── main.dart
│   └── src/
│       ├── native.dart
│       └── native_bindings.g.dart (will be generated)
└── test/widget_test.dart
```

---

## 3. Rust

### `native/Cargo.toml` (replace entirely)

```toml
[package]
name = "native"
version = "0.1.0"
edition = "2024"

[lib]
crate-type = ["cdylib"]

[profile.release]
strip = true
```

- `crate-type = ["cdylib"]`: build a dynamic library (`libnative.so`, `libnative.dylib`, `native.dll`), not a Rust library.
- The name `native` becomes the file name: `libnative.dylib`.

### `native/src/lib.rs` (replace entirely)

```rust
use std::ffi::{CStr, CString, c_char};

/// Adds two numbers.
#[unsafe(no_mangle)]
pub extern "C" fn native_add(a: i64, b: i64) -> i64 {
    a + b
}

/// Returns "Hello, <name>!". Free the string with `native_free_string`.
///
/// # Safety
/// `name` is a valid UTF-8 C string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn native_greet(name: *const c_char) -> *mut c_char {
    let name = unsafe { CStr::from_ptr(name) }.to_string_lossy();
    CString::new(format!("Hello, {name}!")).unwrap().into_raw()
}

/// Frees a string returned by `native_greet`.
///
/// # Safety
/// `s` was returned by `native_greet` and has not been freed yet.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn native_free_string(s: *mut c_char) {
    if !s.is_null() {
        drop(unsafe { CString::from_raw(s) });
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn add_works() {
        assert_eq!(super::native_add(2, 40), 42);
    }
}
```

- `#[unsafe(no_mangle)]` keeps the function name as is, so Dart can find it. In edition 2024 this is how you write it; in edition 2021 it was `#[no_mangle]`.
- `extern "C"` turns on the C calling convention, the only one FFI understands.
- Strings: Rust allocates the memory (`into_raw`), so Rust frees it (`native_free_string`). The rule **"whoever allocates, frees"** is the main one in FFI.
- `///` comments pass through the `.h` and end up in Dart as documentation.

### Alternative: functions in separate files (`pub mod`)

When you have many functions, keeping everything in `lib.rs` gets awkward. You split the code into files, and `lib.rs` only lists them. Each file is a Rust module, and you include it with the line `pub mod <file name without .rs>;`.

```
native/src/
├── lib.rs       ← only the list of modules
├── simple.rs    ← native_add, native_greet, native_free_string
└── counter.rs   ← counter_add, counter_reset, counter_value
```

#### `native/src/lib.rs` (replace entirely)

```rust
pub mod simple;
pub mod counter;
```

#### `native/src/simple.rs` (new file)

This is the whole `lib.rs` code from the block above, unchanged: `use std::ffi::...`, the three functions and `mod tests`.

#### `native/src/counter.rs` (new file)

```rust
use std::sync::atomic::{AtomicI64, Ordering};

/// The counter lives in Rust while the app is running.
static COUNTER: AtomicI64 = AtomicI64::new(0);

/// Adds `delta` and returns the new value.
#[unsafe(no_mangle)]
pub extern "C" fn counter_add(delta: i64) -> i64 {
    COUNTER.fetch_add(delta, Ordering::SeqCst) + delta
}

/// Resets the counter to 0 and returns 0.
#[unsafe(no_mangle)]
pub extern "C" fn counter_reset() -> i64 {
    COUNTER.store(0, Ordering::SeqCst);
    0
}

/// Current value.
#[unsafe(no_mangle)]
pub extern "C" fn counter_value() -> i64 {
    COUNTER.load(Ordering::SeqCst)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn add_and_reset() {
        counter_reset();
        assert_eq!(counter_add(5), 5);
        assert_eq!(counter_add(-2), 3);
        assert_eq!(counter_value(), 3);
        assert_eq!(counter_reset(), 0);
    }
}
```

`AtomicI64` instead of a plain variable: a mutable `static` in Rust requires `unsafe`, while an atomic is safe even when called from several isolates.

**`counter_add` takes a step, not the new value.** `counter_add(1)` adds 1 and returns the result. If you write `counter_add(_counter + 1)`, the counter grows as 1, 3, 7, 15… This is a real case: it happened in the test project until it was checked on the emulator.

#### Rules

- **No `pub mod` line, no functions.** A file without a `pub mod <name>;` line in `lib.rs` is not compiled at all, and cbindgen does not see it either. There is no error: the functions just do not appear in the `.h` or in `native_bindings.g.dart`.
- **`mod` or `pub mod` makes no difference for FFI.** With `mod counter;` the functions also end up in both the `.h` and the library (verified). People usually write `pub mod`.
- **Function names are shared across the whole crate.** `#[unsafe(no_mangle)]` removes the module name from the symbol name. Two `native_add` functions in different files give the error `error: symbol native_add is already defined` (verified). So prefix function names with the module name: `counter_add`, `audio_volume`.
- **Each file has its own `use`.** `simple.rs` imports `std::ffi::{CStr, CString, c_char}` itself; imports from `lib.rs` do not carry over into it.
- **Tests.** You can keep `mod tests` in every file, and `cargo test` runs them all.
- **The cbindgen warning `WARN: Skip native::COUNTER - (not no_mangle)` is normal.** It is a `static`, and it should not be exported.

A nested folder works too: cbindgen follows `mod` deep into the tree (verified).

```
native/src/
├── lib.rs        ← pub mod audio;
├── audio.rs      ← pub mod volume;
└── audio/
    └── volume.rs ← #[unsafe(no_mangle)] pub extern "C" fn audio_volume() -> i32
```

#### What else to change

**Nothing:**
- `cbindgen.toml`, `tool/ffigen.dart` and `hook/build.dart` stay as they are. The hook watches all `.rs` files in `native/src/`, including subfolders.
- After adding a file, run `dart run tool/ffigen.dart`. Functions from all modules end up in **one** `lib/src/native_bindings.g.dart`. How to split them into separate `.g.dart` files is described in section 11.1.

It is convenient to keep the wrapper for a new module in a separate Dart file, for example `lib/src/counter.dart`:

```dart
import 'native_bindings.g.dart' as raw;

/// A counter on the Rust side. Plain ints outside.
abstract final class Counter {
  static int get value => raw.counter_value();
  static int add(int delta) => raw.counter_add(delta);
  static int reset() => raw.counter_reset();
}
```

> **Verified** on a copy of the project:
> - `simple.rs` + `counter.rs` + `audio/volume.rs`, included via `pub mod`: `cargo test` passed (2 tests), all 7 functions are in the bindings, `flutter analyze` reports no issues, `flutter test` passed;
> - the variant with `mod` instead of `pub mod`: cbindgen sees all the functions, and `nm` finds all 6 exported functions in `libnative.dylib`;
> - identical names in two files give a build error.

### `native/build.rs` (new file)

```rust
fn main() {
    let os = std::env::var("CARGO_CFG_TARGET_OS").unwrap_or_default();
    match os.as_str() {
        // Android 15+: 16 KB memory pages.
        "android" => println!("cargo:rustc-cdylib-link-arg=-Wl,-z,max-page-size=16384"),
        // macOS/iOS: Flutter renames the library inside the .framework.
        "macos" | "ios" => {
            println!("cargo:rustc-cdylib-link-arg=-Wl,-headerpad_max_install_names");
            println!("cargo:rustc-cdylib-link-arg=-Wl,-install_name,@rpath/libnative.dylib");
        }
        _ => {}
    }
    println!("cargo:rerun-if-changed=build.rs");
}
```

### `native/cbindgen.toml` (new file)

```toml
language = "C"
include_guard = "NATIVE_H"
```

Without `language = "C"` cbindgen writes a C++ header, and ffigen reads only C.

Check Rust on its own:

```bash
cd native && cargo test && cd ..
```

---

## 4. Generator: `tool/ffigen.dart`

```dart
import 'dart:io';

import 'package:ffigen/ffigen.dart';

/// Run: dart run tool/ffigen.dart
/// 1) cbindgen: native/src/*.rs -> native/include/native.h
/// 2) ffigen:   native/include/native.h -> lib/src/native_bindings.g.dart
Future<void> main() async {
  final root = Platform.script.resolve('../');
  final nativeDir = root.resolve('native/');
  final header = nativeDir.resolve('include/native.h');

  final cbindgen = Process.runSync('cbindgen', [
    '--config', 'cbindgen.toml',
    '--output', 'include/native.h',
  ], workingDirectory: nativeDir.toFilePath());
  if (cbindgen.exitCode != 0) {
    stderr.write(cbindgen.stderr);
    exit(cbindgen.exitCode);
  }

  await FfiGenerator(
    input: Input(
      entryPoints: [header],
      // Only our header, without stdlib.h / stdint.h.
      include: (file) => file.path.endsWith('/native.h'),
    ),
    output: Output(
      dart: DartOutput(path: root.resolve('lib/src/native_bindings.g.dart')),
    ),
    visitors: [
      // In ffigen 23 nothing is included by default.
      Visitor(
        func: (node) => node.isIncluded = true,
        struct: (node) => node.isIncluded = true,
      ),
    ],
  ).generate();
}
```

Do not run the script yet. `dart run` first compiles the package's `hook/build.dart`, and if the hook has an error, generation will not start either. Write the hook first (step 5), and run the script at the end of step 5.

---

## 5. Building Rust: `hook/build.dart`

The hook is called automatically on `flutter run`, `flutter build` and `flutter test`. Flutter passes it the platform and architecture, and the hook runs `cargo build --target ...` and tells Flutter where the library is.

```dart
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

/// Runs by itself on flutter run / flutter build / flutter test.
/// Builds native/ with cargo for the right platform and hands the library to Flutter.
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;

    final code = input.config.code;
    final nativeDir = input.packageRoot.resolve('native/');
    final targetDir = input.outputDirectoryShared.resolve('cargo/');
    final rustTarget = _rustTarget(code);

    final result = await Process.run(
      'cargo',
      [
        'build',
        '--release',
        '--target', rustTarget,
        '--target-dir', targetDir.toFilePath(),
      ],
      workingDirectory: nativeDir.toFilePath(),
      environment: _cargoEnvironment(code, rustTarget),
    );
    if (result.exitCode != 0) {
      throw Exception('cargo build failed:\n${result.stdout}\n${result.stderr}');
    }

    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        // = the path of the bindings file inside lib/, so @DefaultAsset is not needed.
        name: 'src/native_bindings.g.dart',
        linkMode: DynamicLoadingBundled(),
        file: targetDir.resolve(
          '$rustTarget/release/${code.targetOS.dylibFileName('native')}',
        ),
      ),
    );

    // Rebuild when these files change.
    output.dependencies.addAll([
      nativeDir.resolve('Cargo.toml'),
      nativeDir.resolve('build.rs'),
      ...Directory.fromUri(nativeDir.resolve('src/'))
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.rs'))
          .map((f) => f.uri),
    ]);
  });
}

String _rustTarget(CodeConfig code) {
  final os = code.targetOS;
  final arch = code.targetArchitecture;
  if (os == OS.android) {
    if (arch == Architecture.arm64) return 'aarch64-linux-android';
    if (arch == Architecture.arm) return 'armv7-linux-androideabi';
    if (arch == Architecture.x64) return 'x86_64-linux-android';
  }
  if (os == OS.iOS) {
    final simulator = code.iOS.targetSdk == IOSSdk.iPhoneSimulator;
    if (arch == Architecture.arm64) {
      return simulator ? 'aarch64-apple-ios-sim' : 'aarch64-apple-ios';
    }
    if (arch == Architecture.x64) return 'x86_64-apple-ios';
  }
  if (os == OS.macOS) {
    if (arch == Architecture.arm64) return 'aarch64-apple-darwin';
    if (arch == Architecture.x64) return 'x86_64-apple-darwin';
  }
  if (os == OS.windows) {
    if (arch == Architecture.x64) return 'x86_64-pc-windows-msvc';
    if (arch == Architecture.arm64) return 'aarch64-pc-windows-msvc';
  }
  if (os == OS.linux) {
    if (arch == Architecture.x64) return 'x86_64-unknown-linux-gnu';
    if (arch == Architecture.arm64) return 'aarch64-unknown-linux-gnu';
  }
  throw UnsupportedError('Rust target for $os $arch is not configured');
}

Map<String, String> _cargoEnvironment(CodeConfig code, String rustTarget) {
  final env = <String, String>{};
  switch (code.targetOS) {
    case OS.android:
      // The linker from the NDK that Flutter has already found.
      final key = 'CARGO_TARGET_${rustTarget.toUpperCase().replaceAll('-', '_')}_LINKER';
      env[key] = _androidLinker(code, rustTarget);
    case OS.iOS:
      env['IPHONEOS_DEPLOYMENT_TARGET'] = _version(code.iOS.deploymentVersion);
    case OS.macOS:
      env['MACOSX_DEPLOYMENT_TARGET'] = _version(code.macOS.deploymentVersion);
    default:
  }
  return env;
}

String _androidLinker(CodeConfig code, String rustTarget) {
  final clang = code.cCompiler?.compiler;
  if (clang == null) throw StateError('Android NDK clang not found');
  final binDir = File.fromUri(clang).parent.path;
  final prefix = rustTarget == 'armv7-linux-androideabi'
      ? 'armv7a-linux-androideabi'
      : rustTarget;
  final api = code.android.targetNdkApi;
  final ext = Platform.isWindows ? '.cmd' : '';
  return '$binDir${Platform.pathSeparator}$prefix$api-clang$ext';
}

String _version(AppleVersion v) => '${v.major}.${v.minor}';
```

How the hook and Dart connect:
- The bindings file has no `@DefaultAsset`, so Dart looks for the library by **the URI of the file itself**: `package:ffi_hello/src/native_bindings.g.dart`.
- `CodeAsset(package: 'ffi_hello', name: 'src/native_bindings.g.dart')` gives exactly this id.
- If the names do not match, the first call fails with the error `Couldn't resolve native function ... No asset with id`.

Now generate the C header and the Dart bindings:

```bash
dart run tool/ffigen.dart
```

`native/include/native.h` and `lib/src/native_bindings.g.dart` appear. The bindings look like this:

```dart
/// Adds two numbers.
@ffi.Native<ffi.Int64 Function(ffi.Int64, ffi.Int64)>()
external int native_add(int a, int b);

@ffi.Native<ffi.Pointer<ffi.Char> Function(ffi.Pointer<ffi.Char>)>()
external ffi.Pointer<ffi.Char> native_greet(ffi.Pointer<ffi.Char> name);

@ffi.Native<ffi.Void Function(ffi.Pointer<ffi.Char>)>()
external void native_free_string(ffi.Pointer<ffi.Char> s);
```

---

## 6. Dart

### `lib/src/native.dart`: the wrapper

The generated functions work with pointers. The wrapper hides them, and the rest of the code sees plain `int` and `String`.

```dart
import 'package:ffi/ffi.dart';

import 'native_bindings.g.dart' as raw;

/// A convenient wrapper: plain int and String outside, pointers hidden here.
abstract final class Native {
  static int add(int a, int b) => raw.native_add(a, b);

  static String greet(String name) {
    final namePtr = name.toNativeUtf8();
    final resultPtr = raw.native_greet(namePtr.cast());
    try {
      return resultPtr.cast<Utf8>().toDartString();
    } finally {
      raw.native_free_string(resultPtr); // Rust allocated the string, so Rust frees it
      calloc.free(namePtr); // Dart allocated the string, so Dart frees it
    }
  }
}
```

### `lib/main.dart` (replace entirely)

In this Flutter 3.50 template the import is `package:material_ui/material_ui.dart`. If your template has `package:flutter/material.dart`, keep that one.

```dart
import 'package:material_ui/material_ui.dart';

import 'src/native.dart';

void main() => runApp(const MaterialApp(home: HomePage()));

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _sum = 0;
  String _greeting = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Flutter + Rust (ffigen)')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Text('Sum: $_sum', style: const TextStyle(fontSize: 24)),
            FilledButton(
              onPressed: () => setState(() => _sum = Native.add(_sum, 10)),
              child: const Text('+10 in Rust'),
            ),
            FilledButton.tonal(
              onPressed: () => setState(() => _greeting = Native.greet('Flutter')),
              child: const Text('Say hello'),
            ),
            Text(_greeting),
          ],
        ),
      ),
    );
  }
}
```

### `test/widget_test.dart` (replace entirely)

`flutter test` also runs the hook, so the tests call real Rust.

```dart
import 'package:ffi_hello/main.dart';
import 'package:ffi_hello/src/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Rust adds and greets', () {
    expect(Native.add(2, 40), 42);
    expect(Native.greet('Dart'), 'Hello, Dart!');
  });

  testWidgets('buttons call Rust', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.tap(find.text('+10 in Rust'));
    await tester.tap(find.text('Say hello'));
    await tester.pump();
    expect(find.text('Sum: 10'), findsOneWidget);
    expect(find.text('Hello, Flutter!'), findsOneWidget);
  });
}
```

---

## 7. Run and check

```bash
flutter analyze
```

```bash
flutter test
```

Expected: `All tests passed!`

```bash
flutter run -d macos
```

Other platforms:

```bash
flutter run -d ios
```

```bash
flutter run -d android
```

```bash
flutter build apk --debug
```

The first build for each platform takes longer than usual: cargo compiles Rust from scratch. After that, only the changes are rebuilt.

Check that the library made it into the macOS app and exports the functions:

```bash
nm -gU build/macos/Build/Products/Debug/ffi_hello.app/Contents/Frameworks/native.framework/native | grep native_
```

---

## 8. Day-to-day work

| What you did | What to run |
| --- | --- |
| Changed the body of a Rust function | nothing, `flutter run` rebuilds it (hot reload will not help, you need a restart) |
| Added, renamed or changed the signature of a function | `dart run tool/ffigen.dart`, then update `native.dart` |
| Added a new `.rs` file | a `pub mod <name>;` line in `lib.rs`, then `dart run tool/ffigen.dart` (see "Alternative: functions in separate files") |
| Added a Rust struct for Dart | `#[repr(C)]` + `dart run tool/ffigen.dart` |
| Strange build error | `flutter clean`, then try again |

Example: you added `native_multiply`.

```rust
#[unsafe(no_mangle)]
pub extern "C" fn native_multiply(a: i64, b: i64) -> i64 {
    a * b
}
```

```bash
dart run tool/ffigen.dart
```

After that, `native_multiply` appears in `native_bindings.g.dart`. Add the line `static int multiply(int a, int b) => raw.native_multiply(a, b);` to `Native`.

---

## 9. Troubleshooting

| Error or symptom | Cause | Fix |
| --- | --- | --- |
| `Running build hooks failed` during `dart run tool/ffigen.dart` | `dart run` compiles the hook first, and the hook has an error | read the text above this line: it has the file and line of the error |
| `could not compile native` with no details | the full cargo log is in a file | `.dart_tool/hooks_runner/ffi_hello/<hash>/stderr.txt` |
| `target may not be installed` | the Rust target is missing | `rustup target add <target>` (see step 1); the iOS simulator needs **both** `aarch64-apple-ios-sim` and `x86_64-apple-ios` |
| `cargo build failed` … `can't find crate for std` … `the aarch64-linux-android target may not be installed` (Android build) | the Rust targets for Android are not installed | `rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android`. By default `flutter build apk` builds all three architectures, so install all of them at once. You also need the NDK (step 1). After installing the targets, the build and a run on the emulator were verified |
| `flutter build macos` (release) fails: `can't find crate for std` and a hint `rustup target add x86_64-apple-darwin` | a macOS release builds for arm64 and x86_64 at once, while debug builds only for your Mac | `rustup target add x86_64-apple-darwin` (on an Intel Mac: `aarch64-apple-darwin`) |
| `Couldn't resolve native function ... No asset with id` | `name` in `CodeAsset` ≠ the bindings path inside `lib/` | make them the same (`src/native_bindings.g.dart`) |
| `native_bindings.g.dart` has thousands of functions (`abort`, `atoi`…) | ffigen took everything from `stdlib.h` | `Input(include: ...)` for `native.h` only |
| `native_bindings.g.dart` is empty | ffigen 23 includes nothing by default | `Visitor(func: (n) => n.isIncluded = true, ...)` |
| A struct in the `.h` has no fields (`typedef struct P P;`) | no `#[repr(C)]` | add `#[repr(C)]` above the struct |
| `error: unsafe attribute used without unsafe` | edition 2024, but you wrote `#[no_mangle]` | `#[unsafe(no_mangle)]` |
| ffigen cannot find `stdint.h` (macOS) | libclang does not see the SDK | in `Input`, add `compilerOptions: ['-isysroot', '<output of xcrun --sdk macosx --show-sdk-path>']` |
| Android: `linker ... not found` | no NDK | install the NDK in Android Studio, check `flutter doctor` |
| Rust changes are not visible | you used hot reload | stop and run `flutter run` again |
| Crash or leak with strings | the memory was freed by someone other than whoever allocated it | Rust → `native_free_*`, Dart → `calloc.free` |

### Walkthrough: `cargo build failed` … `can't find crate for std` when running on Android

The error looks like this (a real case: the app had run on macOS and iOS, then failed on Android):

```
Unhandled exception:
Exception: cargo build failed:

   Compiling native v0.1.0 (.../native)
error[E0463]: can't find crate for `std`
  |
  = note: the `aarch64-linux-android` target may not be installed
  = help: consider downloading the target with `rustup target add aarch64-linux-android`
```

**Your code is fine: the Rust target for Android is not installed.** What happens, step by step:

1. You run the app on an Android device or emulator with an arm64 CPU. On an Apple Silicon Mac the emulator is arm64 too.
2. Flutter calls `hook/build.dart` and tells it: build for Android arm64.
3. The hook runs `cargo build --target aarch64-linux-android`.
4. To compile code for Android, Rust needs its standard library (`std`) prebuilt for Android. `rustup` installs it only for your own computer and for the targets you added with `rustup target add`.
5. There is none for `aarch64-linux-android`, hence `can't find crate for std` and the hint `target may not be installed`.
6. The hook sees that cargo failed and throws `Exception: cargo build failed:` with cargo's output inside. That is the `throw Exception('cargo build failed: ...')` line in `hook/build.dart`.

**Why macOS and iOS worked:** their targets (`aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim`, `x86_64-apple-ios`) were already installed, and not a single Android target was.

**What Android needs to build:**

| What | Why |
| --- | --- |
| Rust targets for Android | `std` for Android, to compile |
| NDK | the linker that turns the compiled code into `libnative.so` |

**Fix:**

```bash
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
```

Install all three at once, even though only `aarch64` failed. `flutter run` builds for one device, but `flutter build apk` builds all three architectures by default and would otherwise fail on the next one.

**Verified:** after this command, `flutter build apk --debug` and `flutter run` on an arm64 emulator passed without errors. How to run on Android is described at the top of the file, under "Android: how to run".

Any platform whose target is missing fails the same way. Examples: the iOS simulator without `x86_64-apple-ios`, or a macOS release build without `x86_64-apple-darwin`. What to install for each platform is in the "Before you run" table at the top of the file.

---

## 10. Limitations of this approach

- **Web is not supported:** there is no `dart:ffi` in the browser. You need a separate `wasm32` build and `dart:js_interop`.
- **The call is synchronous and runs on the same thread.** A long Rust function will freeze the UI. Fix: `await Isolate.run(() => Native.heavy())`.
- **A Rust `async fn` cannot be passed through FFI.** Options: a Dart isolate, or a Rust thread plus `SendPort` / `NativeCallable.listener`.
- **ffigen understands only C, not C++.**

---

## 11. Questions and answers

### 11.1. One bindings file or a separate one for each `.rs`?

**Short answer:** a single `native_bindings.g.dart` is fine, and that is what people usually do. Split the **wrappers** (`native.dart`, `counter.dart`) across several files, not the generated file.

This is how real projects are set up:
- **pixer:** the whole Rust API is in one `native/src/ffi.rs`, with one `pixer.h` and one `lib/src/bindings/bindings.dart`.
- **frustbite:** one `bindings.dart`.

Why one file is enough:
- Nobody reads or edits a `.g.dart` file. Only the wrapper in `lib/src/` imports it.
- One ffigen run, one asset id and one entry in the hook.
- No duplicate types (see below).

Separate files make sense if you have hundreds of functions and different people work on different parts. Then you want `counter.dart` to see only `counter_*`.

**Pitfalls of separate generation:**
1. **A struct used by two modules is generated in both `.g.dart` files.** You get two different Dart types, and you cannot pass one in place of the other. Options:
   - keep shared structs and the functions that use them in one `.rs`;
   - use `Output(symbolFile: ...)` together with `FfiGenerator(importType: ...)`, the ffigen mechanism for shared types. I did not verify it.
2. **There are several files, but one library.** If you do not set an id, each file gets its own (the file URI), and the hook would need a `CodeAsset` for each. It is simpler to give all files one id through `NativeExternalBindings(assetId: ...)`: ffigen adds `@DefaultAsset` to each file.

**How to do it.** Verified on a copy of this project with a `counter.rs` added: `flutter analyze` reports no issues, 3 tests pass, `flutter build macos --debug` builds.

cbindgen still produces one `native.h` for the whole crate. The script finds the `extern "C" fn` functions in each `.rs` and runs ffigen for each file with only those.

`tool/ffigen.dart` (instead of the version from step 4):

```dart
import 'dart:io';

import 'package:ffigen/ffigen.dart';

/// Run: dart run tool/ffigen.dart
/// 1) cbindgen: the whole crate -> native/include/native.h (one header)
/// 2) for each native/src/<file>.rs find its `extern "C" fn`
///    and generate lib/src/bindings/<file>.g.dart with only those.
Future<void> main() async {
  final root = Platform.script.resolve('../');
  final nativeDir = root.resolve('native/');
  final header = nativeDir.resolve('include/native.h');
  final outDir = Directory.fromUri(root.resolve('lib/src/bindings/'));

  final cbindgen = Process.runSync('cbindgen', [
    '--config', 'cbindgen.toml',
    '--output', 'include/native.h',
  ], workingDirectory: nativeDir.toFilePath());
  if (cbindgen.exitCode != 0) {
    stderr.write(cbindgen.stderr);
    exit(cbindgen.exitCode);
  }

  // Delete the old .g.dart files so no bindings are left over from deleted .rs files.
  if (outDir.existsSync()) outDir.deleteSync(recursive: true);
  outDir.createSync(recursive: true);

  final fnName = RegExp(r'extern\s+"C"\s+fn\s+(\w+)');
  final rustFiles = Directory.fromUri(nativeDir.resolve('src/'))
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.rs'));

  for (final file in rustFiles) {
    final names = fnName
        .allMatches(file.readAsStringSync())
        .map((m) => m[1]!)
        .toSet();
    if (names.isEmpty) continue; // the file has no FFI functions

    final stem = file.uri.pathSegments.last.replaceAll('.rs', '');
    await FfiGenerator(
      input: Input(
        entryPoints: [header],
        include: (f) => f.path.endsWith('/native.h'),
      ),
      output: Output(
        dart: DartOutput(path: outDir.uri.resolve('$stem.g.dart')),
        // All files point to ONE library: the same id as in the hook.
        style: const NativeExternalBindings(
          assetId: 'package:ffi_hello/native',
        ),
      ),
      visitors: [
        Visitor(func: (node) => node.isIncluded = names.contains(node.originalName)),
      ],
    ).generate();
  }
}
```

In `hook/build.dart`, change one line in `CodeAsset`:

```dart
        name: 'native', // = assetId in tool/ffigen.dart
```

In the wrappers, change the import:

```dart
import 'bindings/lib.g.dart' as raw;      // in lib/src/native.dart
import 'bindings/counter.g.dart' as raw;  // in lib/src/counter.dart
```

After `dart run tool/ffigen.dart`, delete the old `lib/src/native_bindings.g.dart`. You get:

```
lib/src/
├── bindings/
│   ├── lib.g.dart       ← native_add, native_greet, native_free_string
│   └── counter.g.dart   ← counter_add, counter_reset, counter_value
├── native.dart          ← wrapper over lib.g.dart
└── counter.dart         ← wrapper over counter.g.dart
```

Limits of regular-expression matching:
- it will not see functions that a macro creates;
- it will treat a commented-out function as real. Then ffigen simply will not find it in the `.h`, and it will not appear in the file.

If this gets in the way, name functions with a module prefix (`counter_*`) and filter by prefix: `node.originalName.startsWith('counter_')`.

### 11.2. Does the hook build Rust for all platforms and CPUs at once?

**No.** `_rustTarget` in the hook is a list of what **can** be built. **What gets built** is decided by the Flutter command: it calls the hook separately for each "OS + architecture" pair that this build needs.

| Command | What the hook is called for |
| --- | --- |
| `flutter run -d macos`, `flutter build macos --debug` | only your Mac's architecture (verified: arm64) |
| `flutter build macos` (release) | arm64 **and** x86_64, a universal app. Without `x86_64-apple-darwin` the build fails (verified) |
| `flutter build ios --simulator` | arm64 simulator **and** x86_64 (verified) |
| `flutter build ios` | arm64 (iPhone) (verified) |
| `flutter build apk` | by default arm, arm64 and x64; `--target-platform` narrows the list (verified: the debug APK holds three `libnative.so`) |
| `flutter run` on an Android device | the device's architecture (not verified) |
| `flutter build windows` / `linux` | the architecture of the computer you build on |

Who needs what:
- **Whoever installs the app needs nothing.** The prebuilt library is inside the `.app`, `.apk` or `.exe`.
- **Whoever builds** needs Rust, the targets from step 1, and for Android the NDK. Desktop builds only on its own OS: Windows on Windows, Linux on Linux, macOS and iOS on a Mac. Android can be built from any OS.
- **If an architecture is not in `_rustTarget`,** the build stops with an `UnsupportedError`. For example, Linux on RISC-V.

**If this is a package for pub.dev, not an app,** your hook runs for everyone who adds the package, and all of them will need Rust. pixer solves this as follows (verified in the code, commit `eadef8e`):
- CI builds 12 binaries (Android ×3, iOS ×3, macOS ×2, Windows ×2, Linux ×2) and puts them in GitHub Releases;
- the hook (`packages/pixer/hook/build.dart`) downloads the binary for the needed platform and checks its hash against a list in the package;
- building from source is enabled only through the user define `local_build: true` and goes through the [`native_toolchain_rust`](https://pub.dev/packages/native_toolchain_rust) package (`RustBuilder`). It does the same as our hook: it picks the target and sets the NDK linker;
- the Rust version and all targets are pinned in `native/rust-toolchain.toml`.

For your own app, none of this is required: building from source, as in step 5, is enough. If you still want prebuilt binaries (for example, some developers on your team do not have Rust), section 12 describes how frustbite and pixer do it and how to do the same.

### 11.3. Do you need the `abstract final class Native` wrapper?

**It is not required.** You can call the generated functions directly: `raw.counter_add(1)` works. For functions with only `int` and `double`, the wrapper is just cosmetic.

**You need it when there are pointers:** strings, structs, handles, error codes. The wrapper:
- **manages memory:** `toNativeUtf8` and `calloc.free` on one side, `native_free_string` on the other. If you forget to free, it leaks; if you free with the wrong one, it crashes;
- **turns error codes into exceptions**;
- **gives Dart names** (`Native.add` instead of `native_add`), and the rest of the code does not see `Pointer`;
- **keeps the API stable:** after regeneration only the wrapper changes, the UI is untouched;
- **lets you build a web version** with the same API (through a conditional import).

An `abstract final class` with `static` methods is just a namespace: you cannot create an instance or extend it. You can write top-level functions instead, there is no difference.

**pixer has a wrapper, and even in two layers:**
- `lib/src/backend_native.dart`: `final class BackendImage implements Finalizable`.
  - Holds a `Pointer<ImageHandle>`, that is, a Rust object.
  - `NativeFinalizer` calls `pixer_free` itself when the Dart object is garbage collected.
  - Passes strings through an `arena`.
  - Turns error codes into exceptions (`checkImageError`).
  - Checks the binary's ABI version.
- `lib/src/pixer_base.dart`: the public class `Pixer`. Through a conditional import it picks `backend_native.dart` or `web/backend_web.dart`.
- `lib/pixer.dart` exports only the public classes and does not expose the bindings (`bindings.dart`).

How this differs from our example: in pixer the wrapper is a **class with instances**, because each `Pixer` owns its own Rust object. In ours the methods are `static`, because the Rust functions are either stateless (`add`) or use one global state (`COUNTER`).

Rule: if Rust hands you a pointer to an object that you must free later, make a class with instances and a `NativeFinalizer`, as in pixer.

Do not copy `tool/generate_bindings.dart` from pixer as is: it uses ffigen 20 with the old API (`headers:`, `functions: Functions(include: ...)`). In ffigen 23 these are `input:` and `visitors:`, as in step 4.

---

## 12. Prebuilt binaries for all platforms (as in frustbite and pixer)

**Main point:** in neither frustbite nor pixer does the hook build everything itself. **CI** builds for all platforms: GitHub Actions on three operating systems. There is no other way, because iOS and macOS build only on a Mac, and Windows only on Windows. This gives 12 binaries, and when you build the app, the hook just picks the prebuilt one for the right platform.

|  | frustbite | pixer | this section |
| --- | --- | --- | --- |
| Who builds the 12 binaries | CI `build_release.yaml`: 12 jobs, `dart tool/build.dart` | CI `build_release.yaml`: 3 jobs (one per OS), `dart tool/build.dart` | CI `native.yaml`: 3 jobs, `dart tool/build_native.dart` |
| Where they live | inside the package on pub.dev: `prebuilt/<target>/` + `checksums.json` | in GitHub Releases, the hook downloads them | in the repository: `native/prebuilt/<target>/` |
| How they are checked | sha256 from `checksums.json` | sha256 from `hashes.dart` | sha256 and the hash of the Rust sources in `build.json` |
| If there is no prebuilt binary | cargo; the mode is set by `source: auto / prebuilt / build / none` or `library: <path>` | cargo via `native_toolchain_rust` (`local_build: true`) | cargo; the mode is set by `source: auto / prebuilt / build` |
| Linux arm64 | `cargo zigbuild`, glibc 2.17 | `gcc-aarch64-linux-gnu` | `gcc-aarch64-linux-gnu` |

**Why the app needs this, not just the package:**
- a colleague who writes only Flutter builds the app without Rust;
- the app's CI works without Rust;
- the first build is faster: cargo does not compile from scratch.

**Main risk:** the binary is stale, that is, Rust changed but `prebuilt/` did not. So `build.json` stores a hash of the Rust sources (`Cargo.toml`, `build.rs`, `src/**/*.rs`), and the hook compares it with the current files.

**How the hook picks the library** (`source` in `pubspec.yaml`, `auto` by default):

| `source` | `prebuilt/` is fresh | `prebuilt/` is stale or missing |
| --- | --- | --- |
| `auto` | uses the prebuilt one | cargo; if there is no cargo, a clear error |
| `prebuilt` | uses the prebuilt one | error: "build it with `dart tool/build_native.dart <target>`" |
| `build` | always cargo | cargo |

If the sha256 of the file does not match `build.json`, it is an error in any mode: the file was replaced or damaged.

> **Verified** on a copy of the project on macOS (Apple Silicon). Without cargo in `PATH` (with `prebuilt/` built), these work: `flutter test`, `flutter build macos --debug`, `flutter build ios --simulator --debug` (x86_64 + arm64) and `flutter build ios --debug --no-codesign`. All modes were verified too:
> - a fresh `prebuilt/` is used without cargo;
> - after a Rust edit, without cargo there is an "is stale" error, with cargo the build goes through cargo;
> - `source: prebuilt` with a stale `prebuilt/` gives an error with the command;
> - a replaced file gives a sha256 error;
> - `flutter analyze` reports no issues.
>
> **Not verified:**
> - Android, Windows and Linux;
> - the workflow on GitHub (I did not run it, I only checked that the YAML parses);
> - `macos_x86_64`: I do not have the `x86_64-apple-darwin` target installed.

### 12.1. Dependency

```bash
flutter pub add crypto
```

### 12.2. `lib/src/hook/native_build.dart`: shared code for the hook and the script

It lives in `lib/` so that both `hook/build.dart` and `tool/build_native.dart` can import it (via `package:ffi_hello/...`). frustbite and pixer do the same (`lib/src/hook/`). The app itself does not import this file.

The minimum OS versions (`iOSMinVersion`, `macOSMinVersion`) must be **no higher** than in the project:
- iOS: `IPHONEOS_DEPLOYMENT_TARGET` in `ios/Runner.xcodeproj/project.pbxproj` (in the Flutter 3.50 template it is 15.0);
- macOS: `MACOSX_DEPLOYMENT_TARGET` in `macos/Runner.xcodeproj/project.pbxproj` (12.0).

```dart
// Shared code for hook/build.dart and tool/build_native.dart.
// The app does not import this file.
import 'dart:convert';
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:crypto/crypto.dart';

/// All platforms Rust is built for: folder name in prebuilt → Rust target.
const nativeTargets = <String, (OS, String)>{
  'android_arm64': (OS.android, 'aarch64-linux-android'),
  'android_armv7': (OS.android, 'armv7-linux-androideabi'),
  'android_x86_64': (OS.android, 'x86_64-linux-android'),
  'ios_arm64': (OS.iOS, 'aarch64-apple-ios'),
  'ios_sim_arm64': (OS.iOS, 'aarch64-apple-ios-sim'),
  'ios_sim_x86_64': (OS.iOS, 'x86_64-apple-ios'),
  'macos_arm64': (OS.macOS, 'aarch64-apple-darwin'),
  'macos_x86_64': (OS.macOS, 'x86_64-apple-darwin'),
  'windows_arm64': (OS.windows, 'aarch64-pc-windows-msvc'),
  'windows_x86_64': (OS.windows, 'x86_64-pc-windows-msvc'),
  'linux_arm64': (OS.linux, 'aarch64-unknown-linux-gnu'),
  'linux_x86_64': (OS.linux, 'x86_64-unknown-linux-gnu'),
};

/// Minimum OS versions for prebuilt binaries. No higher than in the project:
/// ios/Runner.xcodeproj (IPHONEOS_DEPLOYMENT_TARGET) and
/// macos/Runner.xcodeproj (MACOSX_DEPLOYMENT_TARGET).
const iOSMinVersion = '15.0';
const macOSMinVersion = '12.0';
const androidMinApi = 24;

/// Target name (a key of [nativeTargets]) for what Flutter is building now.
String targetName(CodeConfig code) {
  final os = code.targetOS;
  final arch = code.targetArchitecture;
  final archName = switch (arch) {
    Architecture.arm64 => 'arm64',
    Architecture.x64 => 'x86_64',
    Architecture.arm when os == OS.android => 'armv7',
    _ => throw UnsupportedError('Rust: architecture $arch for $os is not configured'),
  };
  final simulator =
      os == OS.iOS && code.iOS.targetSdk == IOSSdk.iPhoneSimulator;
  final name = '${os.name.toLowerCase()}${simulator ? '_sim' : ''}_$archName';
  if (!nativeTargets.containsKey(name)) {
    throw UnsupportedError('Rust: target $name is not configured');
  }
  return name;
}

/// Library file name: libnative.so / libnative.dylib / native.dll.
String libraryFileName(OS os) => os.dylibFileName('native');

/// `cargo build --release --target <triple>`. Returns the path to the library.
Future<File> cargoBuild({
  required Uri nativeDir,
  required String name,
  required Uri targetDir,
  Map<String, String> environment = const {},
}) async {
  final (os, triple) = nativeTargets[name]!;
  final result = await Process.run(
    'cargo',
    [
      'build',
      '--release',
      '--target', triple,
      '--target-dir', targetDir.toFilePath(),
    ],
    workingDirectory: nativeDir.toFilePath(),
    environment: environment,
  );
  if (result.exitCode != 0) {
    throw Exception('cargo build ($name) failed:\n${result.stdout}\n${result.stderr}');
  }
  return File.fromUri(targetDir.resolve('$triple/release/${libraryFileName(os)}'));
}

/// Hash of the Rust sources. It is written next to the prebuilt binary:
/// if the sources changed, the binary is considered stale.
String sourceHash(Uri nativeDir) {
  final root = Directory.fromUri(nativeDir).absolute.uri;
  final files = [
    File.fromUri(root.resolve('Cargo.toml')),
    File.fromUri(root.resolve('build.rs')),
    ...Directory.fromUri(root.resolve('src/'))
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.rs')),
  ].where((f) => f.existsSync()).toList();

  final skip = root.pathSegments.where((s) => s.isNotEmpty).length;
  final entries = [
    for (final f in files)
      (
        f.absolute.uri.pathSegments.skip(skip).join('/'),
        // We strip \r: git on Windows may change line endings.
        f.readAsStringSync().replaceAll('\r', ''),
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));

  final text = entries.map((e) => '${e.$1}\n${e.$2}\n').join();
  return sha256.convert(utf8.encode(text)).toString();
}

String fileHash(File file) => sha256.convert(file.readAsBytesSync()).toString();

/// `native/prebuilt/<name>/`
Uri prebuiltDir(Uri nativeDir, String name) =>
    nativeDir.resolve('prebuilt/$name/');

/// Puts the built library into `prebuilt/<name>/` and writes `build.json`.
void savePrebuilt(Uri nativeDir, String name, File library) {
  final (os, _) = nativeTargets[name]!;
  final dir = Directory.fromUri(prebuiltDir(nativeDir, name))
    ..createSync(recursive: true);
  final copy = library.copySync(
    dir.uri.resolve(libraryFileName(os)).toFilePath(),
  );
  File.fromUri(dir.uri.resolve('build.json')).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({
      'source': sourceHash(nativeDir),
      'sha256': fileHash(copy),
    })}\n',
  );
}

/// The prebuilt library for [name]: the file, or the reason it cannot be used.
({File? file, String? problem}) findPrebuilt(Uri nativeDir, String name) {
  final (os, _) = nativeTargets[name]!;
  final dir = prebuiltDir(nativeDir, name);
  final file = File.fromUri(dir.resolve(libraryFileName(os)));
  final info = File.fromUri(dir.resolve('build.json'));
  if (!file.existsSync() || !info.existsSync()) {
    return (file: null, problem: 'no native/prebuilt/$name/');
  }
  final json = jsonDecode(info.readAsStringSync()) as Map<String, Object?>;
  if (json['sha256'] != fileHash(file)) {
    // The file was replaced or damaged: this is an error, not a reason to rebuild.
    throw StateError('native/prebuilt/$name: sha256 does not match build.json');
  }
  if (json['source'] != sourceHash(nativeDir)) {
    return (file: null, problem: 'native/prebuilt/$name is stale: the Rust code has changed');
  }
  return (file: file, problem: null);
}
```

### 12.3. `hook/build.dart` (instead of the version from step 5)

```dart
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:ffi_hello/src/hook/native_build.dart';
import 'package:hooks/hooks.dart';

/// Runs by itself on flutter run / flutter build / flutter test.
///
/// Where the library comes from (`source` in pubspec.yaml, auto by default):
///   auto     — `native/prebuilt/<target>/` if it exists and is fresh; otherwise cargo
///   prebuilt — only native/prebuilt/, no cargo (error if missing or stale)
///   build    — always cargo
///
/// pubspec.yaml:
///   hooks:
///     user_defines:
///       ffi_hello:
///         source: build
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;

    final code = input.config.code;
    final nativeDir = input.packageRoot.resolve('native/');
    final name = targetName(code);
    final source = input.userDefines['source'] as String? ?? 'auto';
    if (!const {'auto', 'prebuilt', 'build'}.contains(source)) {
      throw ArgumentError('source: $source — allowed values are auto, prebuilt, build');
    }

    final prebuilt = source == 'build'
        ? (file: null, problem: null)
        : findPrebuilt(nativeDir, name);

    final File library;
    if (prebuilt.file != null) {
      library = prebuilt.file!;
    } else if (source == 'prebuilt') {
      throw StateError(
        '${prebuilt.problem}. Build it with: dart tool/build_native.dart $name',
      );
    } else {
      try {
        library = await cargoBuild(
          nativeDir: nativeDir,
          name: name,
          targetDir: input.outputDirectoryShared.resolve('cargo/'),
          environment: _cargoEnvironment(code, nativeTargets[name]!.$2),
        );
      } on ProcessException {
        // cargo is not installed.
        throw StateError(
          '${prebuilt.problem ?? 'source: build'}, and cargo was not found. '
          'Install Rust (https://rustup.rs) or use a fresh native/prebuilt/.',
        );
      }
    }

    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: 'src/native_bindings.g.dart',
        linkMode: DynamicLoadingBundled(),
        file: library.uri,
      ),
    );

    // Rebuild when these files change. The hook runner treats a nonexistent
    // file as "just changed" and reruns the hook on every build,
    // so we add only what exists. We create the prebuilt/ folder to
    // notice when a new target appears in it.
    final prebuiltRoot = Directory.fromUri(nativeDir.resolve('prebuilt/'))
      ..createSync(recursive: true);
    output.dependencies.addAll([
      prebuiltRoot.uri,
      nativeDir.resolve('Cargo.toml'),
      nativeDir.resolve('build.rs'),
      ...Directory.fromUri(nativeDir.resolve('src/'))
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.rs'))
          .map((f) => f.uri),
      if (Directory.fromUri(prebuiltDir(nativeDir, name)).existsSync())
        prebuiltDir(nativeDir, name),
      for (final f in ['build.json', libraryFileName(code.targetOS)])
        if (File.fromUri(prebuiltDir(nativeDir, name).resolve(f)).existsSync())
          prebuiltDir(nativeDir, name).resolve(f),
    ]);
  });
}

Map<String, String> _cargoEnvironment(CodeConfig code, String rustTarget) {
  final env = <String, String>{};
  switch (code.targetOS) {
    case OS.android:
      // The linker from the NDK that Flutter has already found.
      final key = 'CARGO_TARGET_${rustTarget.toUpperCase().replaceAll('-', '_')}_LINKER';
      env[key] = _androidLinker(code, rustTarget);
    case OS.iOS:
      env['IPHONEOS_DEPLOYMENT_TARGET'] = _version(code.iOS.deploymentVersion);
    case OS.macOS:
      env['MACOSX_DEPLOYMENT_TARGET'] = _version(code.macOS.deploymentVersion);
    default:
  }
  return env;
}

String _androidLinker(CodeConfig code, String rustTarget) {
  final clang = code.cCompiler?.compiler;
  if (clang == null) throw StateError('Android NDK clang not found');
  final binDir = File.fromUri(clang).parent.path;
  final prefix = rustTarget == 'armv7-linux-androideabi'
      ? 'armv7a-linux-androideabi'
      : rustTarget;
  final api = code.android.targetNdkApi;
  final ext = Platform.isWindows ? '.cmd' : '';
  return '$binDir${Platform.pathSeparator}$prefix$api-clang$ext';
}

String _version(AppleVersion v) => '${v.major}.${v.minor}';
```

Why dependencies are added only for existing files. The hook runner (`hooks_runner`, `dependencies_hash_file.dart`) treats a nonexistent file as "just changed" and then reruns the hook on **every** build. The hook creates the `prebuilt/` folder itself: this way it notices when a new target appears in it.

### 12.4. `tool/build_native.dart`: build ahead of time

```dart
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:ffi_hello/src/hook/native_build.dart';

/// Builds Rust ahead of time and puts it into `native/prebuilt/<target>/`.
///
///   dart tool/build_native.dart                     # everything possible on this OS
///   dart tool/build_native.dart macos_arm64 ios_arm64
///   dart tool/build_native.dart all                 # all 12 (needs all OSes — this is for CI)
///
/// What is built where:
///   macOS   → ios_*, macos_*        (+ android_*, if ANDROID_NDK_ROOT is set)
///   Linux   → linux_*, android_*    (android needs ANDROID_NDK_ROOT)
///   Windows → windows_*
Future<void> main(List<String> args) async {
  final nativeDir = Platform.script.resolve('../native/');
  final names = switch (args) {
    [] => _hostTargets(),
    ['all'] => nativeTargets.keys.toList(),
    _ => args,
  };
  final unknown = names.where((n) => !nativeTargets.containsKey(n));
  if (unknown.isNotEmpty) {
    stderr.writeln('Unknown targets: ${unknown.join(', ')}');
    stderr.writeln('Known targets: ${nativeTargets.keys.join(', ')}');
    exit(64);
  }

  for (final name in names) {
    final (os, triple) = nativeTargets[name]!;
    stdout.writeln('== $name ($triple)');
    final library = await cargoBuild(
      nativeDir: nativeDir,
      name: name,
      targetDir: nativeDir.resolve('target/'),
      environment: _environment(os, triple),
    );
    savePrebuilt(nativeDir, name, library);
    stdout.writeln('   -> native/prebuilt/$name/');
  }
}

List<String> _hostTargets() {
  final ndk = _ndkRoot() != null;
  bool forOs(OS os) =>
      (Platform.isMacOS && (os == OS.iOS || os == OS.macOS)) ||
      (Platform.isLinux && os == OS.linux) ||
      (Platform.isWindows && os == OS.windows) ||
      (ndk && os == OS.android);
  return [
    for (final MapEntry(key: name, value: (os, _)) in nativeTargets.entries)
      if (forOs(os)) name,
  ];
}

Map<String, String> _environment(OS os, String triple) {
  final linkerKey = 'CARGO_TARGET_${triple.toUpperCase().replaceAll('-', '_')}_LINKER';
  switch (os) {
    case OS.iOS:
      return {'IPHONEOS_DEPLOYMENT_TARGET': iOSMinVersion};
    case OS.macOS:
      return {'MACOSX_DEPLOYMENT_TARGET': macOSMinVersion};
    case OS.android:
      return {linkerKey: _androidLinker(triple)};
    case OS.linux when triple.startsWith('aarch64') && Abi.current() != Abi.linuxArm64:
      // Cross-building arm64 on x64: sudo apt-get install gcc-aarch64-linux-gnu
      return {linkerKey: 'aarch64-linux-gnu-gcc'};
    default:
      return {};
  }
}

String? _ndkRoot() =>
    Platform.environment['ANDROID_NDK_ROOT'] ?? Platform.environment['ANDROID_NDK_HOME'];

String _androidLinker(String triple) {
  final ndk = _ndkRoot();
  if (ndk == null) {
    throw StateError('For Android, set ANDROID_NDK_ROOT (the NDK folder)');
  }
  final host = Platform.isMacOS
      ? 'darwin-x86_64'
      : Platform.isWindows
          ? 'windows-x86_64'
          : 'linux-x86_64';
  final prefix = triple == 'armv7-linux-androideabi' ? 'armv7a-linux-androideabi' : triple;
  final ext = Platform.isWindows ? '.cmd' : '';
  return '$ndk/toolchains/llvm/prebuilt/$host/bin/$prefix$androidMinApi-clang$ext';
}
```

Run **`dart tool/build_native.dart`, not `dart run tool/build_native.dart`.** `dart run` first runs the package's build hook. In `source: prebuilt` mode with a stale `prebuilt/`, the hook fails, and the script that is supposed to fix this never starts (verified). `dart tool/...` does not run the hook (verified). In frustbite, CI runs it the same way: `dart tool/build.dart`.

On a Mac (it builds `ios_*` and `macos_*`; `macos_x86_64` requires `rustup target add x86_64-apple-darwin`):

```bash
dart tool/build_native.dart
```

One target:

```bash
dart tool/build_native.dart macos_arm64
```

You get:

```
native/prebuilt/
├── ios_arm64/        libnative.dylib + build.json
├── ios_sim_arm64/    ...
├── ios_sim_x86_64/
├── macos_arm64/
└── ...               (12 in total after CI)
```

`build.json`:

```json
{
  "source": "7f4ead94…",   ← hash of the Rust sources
  "sha256": "48f94c88…"    ← hash of the library itself
}
```

`native/prebuilt/` **is committed** to git, unlike `native/target/`. Here each binary weighs about 300 KB. If the library is heavy (frustbite has megabytes per target) and changes often, git will bloat quickly. In that case Git LFS or GitHub Releases with a download step is better, as in pixer.

### 12.5. `.github/workflows/native.yaml`: all 12 on three OSes

```yaml
# Builds Rust for all 12 targets on three OSes and provides native/prebuilt/
# as one artifact. Download it, unpack it into native/prebuilt/ and commit.
name: native

on:
  workflow_dispatch: # manual run: Actions → native → Run workflow
  push:
    paths: [native/**]

jobs:
  build:
    strategy:
      fail-fast: false
      matrix:
        include:
          - os: ubuntu-latest
            rust_targets: aarch64-linux-android armv7-linux-androideabi x86_64-linux-android aarch64-unknown-linux-gnu
            build: android_arm64 android_armv7 android_x86_64 linux_x86_64 linux_arm64
          - os: macos-latest
            rust_targets: aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios aarch64-apple-darwin x86_64-apple-darwin
            build: ios_arm64 ios_sim_arm64 ios_sim_x86_64 macos_arm64 macos_x86_64
          - os: windows-latest
            rust_targets: aarch64-pc-windows-msvc
            build: windows_x86_64 windows_arm64
    runs-on: ${{ matrix.os }}
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
      - uses: dtolnay/rust-toolchain@stable
        with:
          targets: ${{ matrix.rust_targets }}

      # Android: the NDK is already installed on GitHub's ubuntu runners.
      # Linux arm64 on an x64 runner: a cross linker is needed.
      - name: Android NDK and cross linker
        if: runner.os == 'Linux'
        run: |
          echo "ANDROID_NDK_ROOT=$ANDROID_NDK_LATEST_HOME" >> "$GITHUB_ENV"
          sudo apt-get update && sudo apt-get install -y gcc-aarch64-linux-gnu

      - run: flutter pub get
      # `dart tool/...`, not `dart run`: this way the build hook does not run.
      - run: dart tool/build_native.dart ${{ matrix.build }}

      - uses: actions/upload-artifact@v4
        with:
          name: prebuilt-${{ runner.os }}
          path: native/prebuilt/
          if-no-files-found: error

  # Merges the three artifacts into one: native/prebuilt/<12 folders>.
  merge:
    needs: build
    runs-on: ubuntu-latest
    steps:
      - uses: actions/download-artifact@v4
        with:
          pattern: prebuilt-*
          merge-multiple: true
          path: prebuilt/
      - name: Check that all 12 are there
        run: |
          ls -R prebuilt/
          test "$(ls prebuilt | wc -l)" -eq 12
      - uses: actions/upload-artifact@v4
        with:
          name: prebuilt
          path: prebuilt/
```

How to use it:
1. You change Rust and push. The workflow starts by itself: it has `paths: [native/**]`. You can also run it manually: Actions → native → Run workflow.
2. Download the `prebuilt` artifact and unpack it into `native/prebuilt/`, replacing the old files.
3. Commit.

Until you do this, colleagues with Rust in `auto` mode build everything through cargo. Colleagues without Rust get an "is stale" error, not a silent run on old code.

### 12.6. Strict mode

For the CI of an app without Rust, or to never build Rust locally, add this to `pubspec.yaml`:

```yaml
hooks:
  user_defines:
    ffi_hello:
      source: prebuilt
```

Conversely, `source: build` always builds through cargo. This is handy when you are editing Rust and do not want to refresh `prebuilt/` every time.

### 12.7. `native/build.rs`: are all platforms there?

**No, it has only Android and Apple, but that is enough for a Flutter app.** Windows and Linux work without special linker flags.

| OS | this project (`build.rs`) | frustbite | pixer |
| --- | --- | --- | --- |
| Android | `-z max-page-size=16384`: 16 KB pages, a Google Play requirement | the same, in `build.rs` | the same, but in `native/.cargo/config.toml` (`rustflags`) |
| macOS, iOS | `-headerpad_max_install_names` and `-install_name @rpath/libnative.dylib`: Flutter renames the library inside the `.framework` | the same | no |
| Linux | nothing | `-static-libgcc`: the library does not need `libgcc_s.so.1`, which minimal Docker images lack | only cross linkers in `.cargo/config.toml` |
| Windows | nothing | `+crt-static` in `native/.cargo/config.toml`: the DLL works without the VC++ Redistributable | nothing |

- **Linux `-static-libgcc` and Windows `+crt-static`** are needed by frustbite because it also runs in pure Dart, on servers. A regular Linux desktop has `libgcc_s`. If you want it like frustbite, add this to the `match` in `build.rs`:
  ```rust
  "linux" => println!("cargo:rustc-cdylib-link-arg=-static-libgcc"),
  ```
- **`+crt-static` cannot be set through `build.rs`.** It is a `-C target-feature`, and `build.rs` can only pass linker arguments. That is why frustbite keeps it in `.cargo/config.toml`:
  ```toml
  [target.x86_64-pc-windows-msvc]
  rustflags = ["-C", "target-feature=+crt-static"]

  [target.aarch64-pc-windows-msvc]
  rustflags = ["-C", "target-feature=+crt-static"]
  ```
  I did not verify whether a Flutter app on Windows needs this.
- **Why the flags are in `build.rs` and not in `.cargo/config.toml`, as in pixer.** The `RUSTFLAGS` environment variable of whoever runs the build **replaces** `rustflags` from `config.toml`, and the 16 KB flag silently disappears. The output of `build.rs` is always applied. This is the explanation from a comment in frustbite's `native/build.rs`.

---

## Links

**ffigen**
- [pub.dev/packages/ffigen](https://pub.dev/packages/ffigen): Getting Started, requirements, configuration.
- [API: FfiGenerator, Input, Output, Visitor](https://pub.dev/documentation/ffigen/latest/ffigen/).
- [FAQ](https://github.com/dart-lang/native/blob/main/pkgs/ffigen/doc/faq.md): renaming, filters, strings, enums, macros.
- [Common errors](https://github.com/dart-lang/native/blob/main/pkgs/ffigen/doc/errors.md).
- [Examples](https://github.com/dart-lang/native/tree/main/pkgs/ffigen/example).
- [Changelog](https://pub.dev/packages/ffigen/changelog): major versions break the API.
- [Migrating from YAML to the Dart API](https://github.com/dart-lang/native/tree/main/pkgs/ffigen/skills/ffigen-migrate-yaml-to-dart). Articles that use `ffigen.yaml` are stale.

**cbindgen**
- [docs.md: all cbindgen.toml options](https://github.com/mozilla/cbindgen/blob/master/docs.md).
- [template.toml with default values](https://github.com/mozilla/cbindgen/blob/master/template.toml).

**dart:ffi, hooks, Flutter**
- [C interop using dart:ffi (dart.dev)](https://dart.dev/server/c-interop).
- [dart:ffi in Flutter (docs.flutter.dev)](https://docs.flutter.dev/interop/dart-ffi).
- [FFIgen in Flutter (docs.flutter.dev)](https://docs.flutter.dev/interop/ffigen).
- [Build hooks (dart.dev)](https://dart.dev/tools/hooks).
- [package:hooks](https://pub.dev/packages/hooks), [package:code_assets](https://pub.dev/packages/code_assets), [package:ffi](https://pub.dev/packages/ffi).

**Rust**
- [rustup](https://rustup.rs), [list of targets](https://doc.rust-lang.org/rustc/platform-support.html).
- [Rust FFI in the Rustonomicon](https://doc.rust-lang.org/nomicon/ffi.html).
- [`unsafe(no_mangle)` in edition 2024](https://doc.rust-lang.org/edition-guide/rust-2024/unsafe-attributes.html).

**Live examples**
- frustbite, building all platforms: [`.github/workflows/build_release.yaml`](frustbite/.github/workflows/build_release.yaml), [`tool/build.dart`](frustbite/packages/frustbite/tool/build.dart), [`hook/build.dart`](frustbite/packages/frustbite/hook/build.dart), [`native/build.rs`](frustbite/native/build.rs), [`native/.cargo/config.toml`](frustbite/native/.cargo/config.toml).
- pixer, building all platforms: [`build_release.yaml`](https://github.com/hawkkiller/pixer/blob/main/.github/workflows/build_release.yaml), [`native/.cargo/config.toml`](https://github.com/hawkkiller/pixer/blob/main/native/.cargo/config.toml), [`native/rust-toolchain.toml`](https://github.com/hawkkiller/pixer/blob/main/native/rust-toolchain.toml).
- frustbite: [`tool/generate_bindings.dart`](frustbite/packages/frustbite/tool/generate_bindings.dart), [`native/cbindgen.toml`](frustbite/native/cbindgen.toml), `hook/build.dart`. This is a large real-world setup: `isLeaf`, `assetId`, separate enums.
- [hawkkiller/pixer](https://github.com/hawkkiller/pixer): an example from the Flutter chat, with build hooks. Look at:
  - [`hook/build.dart`](https://github.com/hawkkiller/pixer/blob/main/packages/pixer/hook/build.dart): downloading prebuilt binaries;
  - [`lib/src/backend_native.dart`](https://github.com/hawkkiller/pixer/blob/main/packages/pixer/lib/src/backend_native.dart): a wrapper with `NativeFinalizer`;
  - [`tool/generate_bindings.dart`](https://github.com/hawkkiller/pixer/blob/main/packages/pixer/tool/generate_bindings.dart): ffigen 20.
- [native_toolchain_rust](https://pub.dev/packages/native_toolchain_rust): a ready-made `RustBuilder` for the hook instead of a manual `cargo build`.

**Related notes**
- [ffigen-guide.md](ffigen-guide.md) (in Russian): the same path in pure Dart (without Flutter), plus structs.
- [flutter-native-calls.md](flutter-native-calls.md) (in Russian): theory (threads, platform channels, FFI, hooks).
