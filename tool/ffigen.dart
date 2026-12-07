import 'dart:io';

import 'package:ffigen/ffigen.dart';

/// Запуск: dart run tool/ffigen.dart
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
      // Только наш заголовок, без stdlib.h / stdint.h.
      include: (file) => file.path.endsWith('/native.h'),
    ),
    output: Output(
      dart: DartOutput(path: root.resolve('lib/src/native_bindings.g.dart')),
    ),
    visitors: [
      // В ffigen 23 по умолчанию ничего не включается.
      Visitor(
        func: (node) => node.isIncluded = true,
        struct: (node) => node.isIncluded = true,
      ),
    ],
  ).generate();
}