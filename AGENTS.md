# HA View — agent notes

Project and development notes live here, in this one file. The user
guide is `docs/` (strictly user-facing: present-tense truth about
using the app, no development notes, no build instructions). The
build runbook is `build/README.md`.

## Layout

- `src/` — the Flutter app (single source for Android and
  Windows, the platforms with empirical builds). iOS, macOS, and
  Linux scaffolding was removed to focus on the proven
  platforms; to return: `flutter create --platforms <platform> .`
  in `src/`, then re-apply bundle id `com.haview.app.ha_view`,
  display name "HA View", the macOS `network.client` entitlement,
  and the app icons via `brand/generate-icons.py`. Everything the
  app shows comes from Home Assistant;
  the only exceptions are the Hermes and OpenClaw web apps.
- `docs/` — user guide.
- `build/` — all build and deployment tooling: Dart build
  tools (`build.windows.dart`, `build.android.dart`),
  provisioning tools, the Inno Setup installer
  (`installer/ha-view.iss`), and their runbooks. GitHub
  workflow definitions stay in `.github/workflows/`
  (GitHub requires that location) and only call the Dart
  build tools; they are manual-run only.

## Build and test

From `src/`: `flutter pub get`, `flutter analyze --no-pub`,
`flutter test --no-pub`. The lockfile stays committed;
dependency updates are deliberate (`flutter pub upgrade`,
then analyze + tests, then commit the lock). Builds:
`dart run build/build.windows.dart` (installer) and
`dart run build/build.android.dart` (signed APK) — see
`build/README.md`. Native Windows (C++) and Android
(Kotlin) code cannot compile in every environment; the
platform build is the proof for native changes. No test
skips to force success. Build entry points are named
`build/build.<platform>.dart` and exist only for platforms
with empirical build evidence (Windows and Android); do
not add a builder for another platform until that
platform has actually been built.

## Deploying

Normal deploys need no agent and no bespoke tooling:
build, take the output, run the installer.

```sh
dart run build/build.windows.dart   # -> build/output/HAView-Setup.exe
dart run build/build.android.dart --install
```

The Windows installer health-gates the new version with
`ha_view.exe --status` and restores the previous version
on failure; supervision is the app itself in `--watchdog`
mode — started by the installer's logon task, and also
by a plain app launch when no watchdog is running (the
watchdog is a singleton per install; `--no-watchdog`
opts out, debug builds never self-supervise). Android
supervision is a
foreground watchdog service plus a boot receiver. Full
contract: `build/README.md`.


## Rules

- Build tooling stays standard: exit codes, console
  output, exe metadata, the registry, the Event Log, and
  Task Scheduler are the results — no custom JSON
  contracts, no release pins, no expected-hash parameters,
  no signature/hash gates, no verification ceremony.
  Derive identity from the artifact itself; verify only
  what the next step needs.
- No UI may promise what it cannot back.
- The local web screenshot harness (`src/tool/screenshot_*_main.dart`)
  is a dev-only tool: never commit or ship it.
- The kiosk device is runtime only; build on a dev machine.
- Preserve app settings, previous releases, and
  `%LOCALAPPDATA%\HA View\WebView2` on the kiosk device,
  including the launcher's process-scoped
  `WEBVIEW2_USER_DATA_FOLDER`. Never uninstall during a
  normal update.
- Never put secrets in Git, source, or logs.
- Build logs alone are not deployment evidence; verify with
  `--status` (Windows) or the Android equivalent.

## Vendored Windows WebView plugin

`src/third_party/flutter_inappwebview_windows` is a vendored copy
of `flutter_inappwebview_windows` 0.6.0 (MIT), wired in via
`src/pubspec_overrides.yaml`. Do not bump it through pubspec
alone; updating means re-vendoring the new version and
re-applying the focus patch below.

**The patch (typing into web text fields did nothing on
Windows).** The plugin rendered WebView2 in composition mode: a
Flutter texture fed by a hidden zero-size Chrome window, with
mouse input forwarded by hand (`SendMouseInput`). Physical
keystrokes could be made to work with `MoveFocus`, but Windows
text services never registered a real editable window, so the
touch keyboard opened and its text never landed. The patch
hosts WebView2 windowed instead — the standard
`CreateCoreWebView2Controller` child window, like Edge and
MAUI — so text services, IME, and accessibility work natively.

- Native (`windows/in_app_webview/in_app_webview.{h,cpp}`):
  surface views create a windowed controller inside the
  per-view host window. `setSurfaceSize`/`setPosition` place
  the host window over the Flutter widget rect and set the
  controller bounds + rasterization scale. `setVisible`
  shows/hides the child window (it paints above Flutter, so
  Dart hides it under loading/error/dialog screens and when
  another destination covers it). The Chrome child windows are
  subclassed to forward pointer down/up/cancel to Dart for
  focus timing; input itself reaches the page natively.
  `InAppWebView::moveFocus()` calls
  `ICoreWebView2Controller::MoveFocus(COREWEBVIEW2_MOVE_FOCUS_REASON_PROGRAMMATIC)`.
- Native (`windows/custom_platform_view/custom_platform_view.cc`):
  method-channel methods `moveFocus`, `releaseFocus`, and
  `setVisible`; pointer events on the event channel;
  `releaseFocus` returns Win32 focus to the `FLUTTERVIEW`
  sibling window so Flutter text fields receive keys again.
  The Flutter texture stays registered only because channel
  names derive from its id; it never produces a frame.
  `prepare` also turns on `IsPasswordAutosaveEnabled` and
  `IsGeneralAutofillEnabled` (WebView2 defaults password
  autosave off): logins save into HA View's own WebView2
  profile and autofill. Edge's saved passwords are not
  shared — WebView2 never uses the Edge profile. The
  default page background is opaque white: upstream's
  transparent default renders pages on black in windowed
  hosting (no Flutter surface behind the WebView), which
  hid black page text entirely. The host window is a real
  WS_CHILD of the Flutter window and controller bounds use
  the default DIP mode. Known quirk:
  WebView2's save-password prompt and the touch
  copy/paste toolbar anchor to the top-left corner instead
  of the WebView's top-right/selection — context menus and
  autofill dropdowns anchor correctly; host style, bounds
  mode, bounds origin, and bounds re-assertion were all
  ruled out as causes.
- Dart (`lib/src/in_app_webview/custom_platform_view.dart`):
  `onFocusChange` moves/releases Win32 focus with Flutter focus;
  a tap re-asserts WebView focus when Flutter focus outlived
  Win32 focus (alt-tab); app resume re-asserts it too. The focus
  move is deferred until pointer-up: calling MoveFocus mid-click
  lets WebView2's internal window grab focus and mouse capture
  before button-up, wedging the click so the field never
  receives DOM focus. Release is conditional: MoveFocus makes
  the Flutter view lose OS focus and the framework parks focus
  on the root scope, which reports as this node losing focus —
  releasing then steals the keyboard straight back out of the
  WebView (the touch keyboard flashes up and vanishes). The
  patch tracks that the WebView holds the keyboard and releases
  only when a real node (Flutter field, another WebView) takes
  focus; view refocus re-asserts MoveFocus. Regression test:
  `src/test/custom_platform_view_focus_test.dart`.
