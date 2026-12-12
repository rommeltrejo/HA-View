# Build and deployment

HA View is one product for Windows and Android. Builds are
Dart tools in this folder; deployment is a standard
installer on Windows and `adb install` on Android. The
result of a build is its exit code and its artifact —
there are no result files to parse.

## Commands

Windows (on a Windows machine):

```sh
dart run build/provision.windows.dart   # once per build machine
dart run build/build.windows.dart       # -> build/output/HAView-Setup.exe
```

Android (any machine with the Android SDK + JDK 17):

```sh
dart run build/provision.android.dart   # once per build machine
dart run build/build.android.dart       # signed release APK
dart run build/build.android.dart --install   # release + adb install -r
dart run build/build.android.dart --debug     # debug APK (dev/CI)
```

App checks, from `src/`:

```sh
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
```

Dependency updates are deliberate: `flutter pub upgrade`
in `src/`, then analyze + tests, then commit the lockfile.
Builds never change dependencies on their own.

## Windows deployment

Run `HAView-Setup.exe` on the tablet (admin). The
installer:

- installs to `Program Files\HA View\versions\<version>`
  and records the current version in
  `HKLM\Software\HA View` (`CurrentVersion`, `CurrentPath`);
  the three newest versions are kept for rollback;
- installs the VC++ and WebView2 runtimes only when
  missing (downloaded from Microsoft);
- sets always-on power (no standby/monitor/disk timeouts
  on AC, hibernate off) and a Private network profile,
  with a scheduled task that re-asserts Private when the
  network changes;
- registers the `HA View Kiosk` logon task running
  `ha_view.exe --watchdog` for the kiosk account
  (`/KioskUser=<name>` at install time; default is the
  account running setup). The task uses an interactive
  logon token — no password is stored. Automatic sign-in
  itself is a Windows setting, configured outside HA View;
- starts the watchdog and health-gates the new version
  with `ha_view.exe --status`. If the new version does not
  come up healthy within about a minute, the previous
  version is restored and the new one removed.

The watchdog is the app executable itself in `--watchdog`
mode: it launches or adopts the app, keeps the window
borderless full-monitor, repairs hidden WebView input
hosts, and restarts the app on exit, after 60s without a
window, or after 30s unresponsive (hung window or stale
heartbeat). Supervision is on by default: the installer
starts the watchdog from the logon task, and a plain app
launch (double-clicking the exe) starts it too when none
is running — the watchdog is a singleton per install, so
the two paths never double up. `--no-watchdog` opts a
launch out (dev runs); debug builds never self-supervise.
The app refreshes
`%LOCALAPPDATA%\HA View\heartbeat.txt` every few seconds;
the watchdog logs to `watchdog.log` beside it. The
WebView2 profile lives in `%LOCALAPPDATA%\HA View\WebView2`
and is preserved across updates.

`ha_view.exe --status` prints plain-text health (app,
window, input, heartbeat, watchdog) and exits 0 when
healthy. It is the installer's health gate and the first
thing to run when a tablet misbehaves.

Uninstall (Windows Settings → Apps → HA View) stops the
watchdog, removes the tasks and all versions, and keeps
the user's HA View data (settings, sign-in, WebView2
profile) unless "Also remove HA View data" is checked.

## Android deployment

`dart run build/build.android.dart --install` builds the
signed release APK and installs it with `adb install -r`
(settings and sign-in survive). First install needs USB
debugging or wireless debugging paired once.

Release signing uses `src/android/key.properties`
(gitignored, never committed):

```properties
storeFile=C:/path/to/ha-view-release.jks
storePassword=...
keyAlias=ha-view
keyPassword=...
```

Create the keystore once with keytool (the build tool
prints the exact command when key.properties is missing)
and keep it safe: every future update must be signed with
the same key, or Android refuses the install.

On the device, HA View keeps itself running: a foreground
watchdog service relaunches the app when its heartbeat
goes stale, and a boot receiver starts the watchdog after
a reboot. If Settings → Always-on display shows "Let HA
View keep running", allow the battery exemption — without
it Android may stop the watchdog. Lock-task kiosk mode
engages only when HA View is the device owner; a normal
install is never locked in.

## Machine roles

- Build on a Windows dev machine (Windows) or any dev
  machine (Android). The kiosk device is runtime only —
  never build on it.
- The workflows in `.github/workflows/` are manual-run
  only and call the same Dart build tools. CI builds the
  Android debug APK (the release keystore never lives in
  CI).
- Preserve app settings, previous releases, and the
  WebView2 profile on the kiosk device. Never uninstall
  during a normal update.

## When something is wrong

1. Run `ha_view.exe --status` (Windows) and read
   `%LOCALAPPDATA%\HA View\watchdog.log`.
2. On Android, check the heartbeat file age via
   `adb shell run-as com.haview.app.ha_view ls -l files`
   (debug builds) and `adb logcat` for the watchdog
   service.
