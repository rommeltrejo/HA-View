import 'dart:io';

import 'build_common.dart';

/// Prepares a Windows machine to build HA View:
///
///   dart run build/provision.windows.dart
///
/// Installs only what is missing: Git, Visual Studio C++
/// Build Tools, the Flutter SDK, NuGet, and Inno Setup 6.
/// Build-side only; nothing here touches the tablet.
Future<void> main() async {
  if (!Platform.isWindows) {
    stderr.writeln('Windows provisioning runs on Windows.');
    exit(1);
  }

  if (!await _onPath('git')) {
    await _winget('Git.Git');
  }
  if (!await _vsCppInstalled()) {
    await _winget(
      'Microsoft.VisualStudio.2022.BuildTools',
      override:
          '--add Microsoft.VisualStudio.Workload.VCTools --includeRecommended',
    );
  }
  if (!await _onPath('flutter')) {
    await _installFlutter();
  }
  if (!await _onPath('nuget')) {
    await _installNuGet();
  }
  if (!File(r'C:\Program Files (x86)\Inno Setup 6\ISCC.exe').existsSync() &&
      !File(r'C:\Program Files\Inno Setup 6\ISCC.exe').existsSync()) {
    await _winget('JRSoftware.InnoSetup');
  }

  stdout.writeln('Provisioning done. Run: dart run build/build.windows.dart');
}

Future<bool> _onPath(String command) async {
  final result = await Process.run('where', [command]);
  return result.exitCode == 0;
}

Future<void> _winget(String id, {String? override}) async {
  await step('install $id', 'winget', [
    'install',
    '--id',
    id,
    '--exact',
    '--accept-source-agreements',
    '--accept-package-agreements',
    if (override != null) ...['--override', override],
  ], workingDirectory: repoRoot.path);
}

Future<bool> _vsCppInstalled() async {
  final vswhere = File(
      r'C:\Program Files (x86)\Microsoft Visual Studio\Installer\vswhere.exe');
  if (!vswhere.existsSync()) return false;
  final result = await Process.run(vswhere.path, [
    '-products',
    '*',
    '-requires',
    'Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
    '-property',
    'installationPath',
  ]);
  return result.exitCode == 0 &&
      (result.stdout as String).trim().isNotEmpty;
}

Future<void> _installFlutter() async {
  const version = '3.47.9';
  final home = Platform.environment['USERPROFILE'] ?? r'C:\';
  final target = Directory('$home\\flutter');
  final zip = File('$home\\flutter-$version.zip');
  stdout.writeln('==> download Flutter $version');
  final client = HttpClient();
  final request = await client.getUrl(Uri.parse(
      'https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_$version-stable.zip'));
  final response = await request.close();
  await response.pipe(zip.openWrite());
  client.close();
  await step(
    'extract Flutter',
    'powershell',
    [
      '-NoProfile',
      '-Command',
      'Expand-Archive -LiteralPath "${zip.path}" -DestinationPath "$home" -Force',
    ],
    workingDirectory: repoRoot.path,
  );
  if (!target.existsSync()) {
    stderr.writeln('Flutter extraction did not produce ${target.path}');
    exit(1);
  }
  stdout.writeln(
      'Flutter installed at ${target.path}. Add ${target.path}\\bin to PATH.');
}

Future<void> _installNuGet() async {
  final home = Platform.environment['USERPROFILE'] ?? r'C:\';
  final dir = Directory('$home\\nuget')..createSync(recursive: true);
  final exe = File('${dir.path}\\nuget.exe');
  stdout.writeln('==> download NuGet');
  final client = HttpClient();
  final request = await client
      .getUrl(Uri.parse('https://dist.nuget.org/win-x86-commandline/latest/nuget.exe'));
  final response = await request.close();
  await response.pipe(exe.openWrite());
  client.close();
  stdout.writeln('NuGet installed at ${exe.path}. Add ${dir.path} to PATH.');
}
