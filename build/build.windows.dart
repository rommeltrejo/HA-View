import 'dart:io';

import 'build_common.dart';

/// Builds the Windows installer:
///
///   dart run build/build.windows.dart
///
/// pub get, analyze, test, `flutter build windows
/// --release`, then Inno Setup compiles
/// build/installer/ha-view.iss into
/// build/output/HAView-Setup.exe. Exit code and the
/// installer file are the result.
///
/// Dependency updates are deliberate: `flutter pub upgrade`
/// in src/, then analyze + tests, then commit the lockfile.
/// The build itself never changes dependencies.
Future<void> main() async {
  if (!Platform.isWindows) {
    stderr.writeln(
        'The Windows build runs on Windows (Flutter Windows '
        'builds and Inno Setup are Windows tools).');
    exit(1);
  }

  await step('pub get', 'flutter', ['pub', 'get']);
  await step('analyze', 'flutter', ['analyze', '--no-pub']);
  await step('test', 'flutter', ['test', '--no-pub']);
  await step(
      'build windows', 'flutter', ['build', 'windows', '--release']);

  final releaseDir = Directory(
      '${srcDir.path}/build/windows/x64/runner/Release');
  if (!File('${releaseDir.path}/ha_view.exe').existsSync()) {
    stderr.writeln('ha_view.exe not found in ${releaseDir.path}');
    exit(1);
  }

  final iscc = findInnoCompiler();
  if (iscc == null) {
    stderr.writeln(
        'Inno Setup 6 not found. Run '
        'dart run build/provision.windows.dart first.');
    exit(1);
  }

  final outputDir = Directory('${repoRoot.path}/build/output')
    ..createSync(recursive: true);
  await step(
    'compile installer',
    iscc,
    [
      '/DAppVersion=${appVersionName()}',
      '/DSourceDir=${releaseDir.path}',
      '/O${outputDir.path}',
      '${repoRoot.path}/build/installer/ha-view.iss',
    ],
    workingDirectory: repoRoot.path,
  );

  final installer = File('${outputDir.path}/HAView-Setup.exe');
  stdout.writeln(
      'Installer: ${installer.path} '
      '(${installer.lengthSync()} bytes, version ${appVersion()})');
}

String? findInnoCompiler() {
  final candidates = [
    r'C:\Program Files (x86)\Inno Setup 6\ISCC.exe',
    r'C:\Program Files\Inno Setup 6\ISCC.exe',
  ];
  for (final candidate in candidates) {
    if (File(candidate).existsSync()) return candidate;
  }
  final path = Platform.environment['PATH'] ?? '';
  for (final dir in path.split(';')) {
    final candidate = '$dir\\ISCC.exe';
    if (File(candidate).existsSync()) return candidate;
  }
  return null;
}
