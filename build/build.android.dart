import 'dart:io';

import 'build_common.dart';

/// Builds the Android APK:
///
///   dart run build/build.android.dart            signed release APK
///   dart run build/build.android.dart --debug    debug APK (CI, dev)
///   dart run build/build.android.dart --install  release + adb install -r
///
/// The release build is signed with the release keystore in
/// src/android/key.properties (never committed; see
/// build/README.md). Without it the release build stops
/// with instructions instead of silently using the debug
/// key. Exit code and the APK file are the result.
Future<void> main(List<String> args) async {
  final debug = args.contains('--debug');
  final install = args.contains('--install');

  if (!debug) {
    final keyProperties = File('${srcDir.path}/android/key.properties');
    if (!keyProperties.existsSync()) {
      stderr.writeln(
          'src/android/key.properties is missing, so the release '
          'APK cannot be signed.\n'
          'Create a keystore once (keep the file and passwords '
          'safe — updates must be signed with the same key):\n'
          '  keytool -genkeypair -v -keystore ha-view-release.jks '
          '-keyalg RSA -keysize 2048 -validity 10000 -alias ha-view\n'
          'then write src/android/key.properties:\n'
          '  storeFile=<path to ha-view-release.jks>\n'
          '  storePassword=<password>\n'
          '  keyAlias=ha-view\n'
          '  keyPassword=<password>\n'
          'key.properties and *.jks are gitignored. '
          'Use --debug for an unsigned dev build.');
      exit(1);
    }
  }

  await step('pub get', 'flutter', ['pub', 'get']);
  await step('analyze', 'flutter', ['analyze', '--no-pub']);
  await step('test', 'flutter', ['test', '--no-pub']);
  await step('build apk', 'flutter',
      ['build', 'apk', if (debug) '--debug' else '--release']);

  final apk = File(
      '${srcDir.path}/build/app/outputs/flutter-apk/app-${debug ? 'debug' : 'release'}.apk');
  stdout.writeln(
      'APK: ${apk.path} (${apk.lengthSync()} bytes, version ${appVersion()})');

  if (install) {
    await step('adb install', 'adb', ['install', '-r', apk.path],
        workingDirectory: repoRoot.path);
  }
}
