import 'dart:io';

/// Shared helpers for the Dart build tools in build/.
/// Standard tooling only: a step either exits 0 or the
/// build stops with that step's own output. No result
/// files, no custom contracts — the artifact and the exit
/// code are the result.

/// Repository root (the directory containing build/).
Directory get repoRoot =>
    Directory.fromUri(Platform.script.resolve('../'));

/// The Flutter project directory.
Directory get srcDir => Directory('${repoRoot.path}/src');

/// Runs [command] with inherited stdio; exits the build
/// with the command's exit code when it fails.
Future<void> step(String label, String command, List<String> args,
    {String? workingDirectory}) async {
  stdout.writeln('==> $label');
  final process = await Process.start(
    command,
    args,
    workingDirectory: workingDirectory ?? srcDir.path,
    mode: ProcessStartMode.inheritStdio,
    runInShell: Platform.isWindows,
  );
  final code = await process.exitCode;
  if (code != 0) {
    stderr.writeln('Build failed at: $label (exit $code)');
    exit(code);
  }
}

/// The app version from src/pubspec.yaml (`version: x.y.z+n`).
String appVersion() {
  final pubspec = File('${srcDir.path}/pubspec.yaml').readAsStringSync();
  final match = RegExp(r'^version:\s*(\S+)', multiLine: true)
      .firstMatch(pubspec);
  if (match == null) {
    stderr.writeln('No version found in src/pubspec.yaml');
    exit(1);
  }
  return match.group(1)!;
}

/// The version without the +build suffix (1.2.3).
String appVersionName() => appVersion().split('+').first;
