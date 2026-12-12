import 'dart:io';

import 'build_common.dart';

/// Prepares a machine to build the Android APK:
///
///   dart run build/provision.android.dart
///
/// Installs the Android SDK packages the build needs
/// (platform-tools, android-36, build-tools 36.0.0, and the
/// pinned NDK) through sdkmanager, accepting licenses.
/// Needs an Android SDK with sdkmanager on PATH (or
/// ANDROID_HOME set) and a JDK 17.
Future<void> main() async {
  final sdkmanager = await _findSdkmanager();
  if (sdkmanager == null) {
    stderr.writeln(
        'sdkmanager not found. Install the Android command-line '
        'tools and put sdkmanager on PATH (or set ANDROID_HOME).');
    exit(1);
  }

  stdout.writeln('==> accept SDK licenses');
  final licenses = await Process.start(
    sdkmanager,
    ['--licenses'],
    mode: ProcessStartMode.normal,
    runInShell: Platform.isWindows,
  );
  for (var i = 0; i < 20; i++) {
    licenses.stdin.writeln('y');
  }
  await licenses.stdin.close();
  await licenses.stdout.pipe(stdout);
  await licenses.stderr.pipe(stderr);
  if (await licenses.exitCode != 0) {
    stderr.writeln('sdkmanager --licenses failed');
    exit(1);
  }

  await step('install SDK packages', sdkmanager, [
    'platform-tools',
    'platforms;android-36',
    'build-tools;36.0.0',
    'ndk;28.2.13676358',
  ], workingDirectory: repoRoot.path);

  stdout.writeln('Provisioning done. Run: dart run build/build.android.dart');
}

Future<String?> _findSdkmanager() async {
  final name = Platform.isWindows ? 'sdkmanager.bat' : 'sdkmanager';
  final home = Platform.environment['ANDROID_HOME'] ??
      Platform.environment['ANDROID_SDK_ROOT'];
  if (home != null) {
    final candidate = File(
        '$home${Platform.pathSeparator}cmdline-tools${Platform.pathSeparator}latest${Platform.pathSeparator}bin${Platform.pathSeparator}$name');
    if (candidate.existsSync()) return candidate.path;
  }
  final which = Platform.isWindows ? 'where' : 'which';
  final result = await Process.run(which, [name]);
  if (result.exitCode == 0) {
    return (result.stdout as String).split('\n').first.trim();
  }
  return null;
}
