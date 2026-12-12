#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"
#include "watchdog.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Kiosk modes of this same executable (see watchdog.h):
  // --watchdog supervises the app, --status prints
  // plain-text health for installers and people. Neither
  // starts the Flutter engine. --no-watchdog opts a plain
  // app launch out of self-supervision (dev runs).
  bool no_watchdog = false;
  {
    std::vector<std::string> args = GetCommandLineArguments();
    for (const std::string& arg : args) {
      if (arg == "--watchdog") return RunWatchdog();
      if (arg == "--status") return RunStatus();
      if (arg == "--no-watchdog") no_watchdog = true;
    }
  }

  // One app instance per install: a second launch (double
  // click, watchdog race) exits quietly; the running app
  // stays. The tag scopes this to the install path, so a
  // dev build elsewhere still runs beside the kiosk.
  static HANDLE app_mutex = CreateMutexW(
      nullptr, FALSE, (L"Local\\HAViewApp-" + HaViewInstallTag()).c_str());
  if (app_mutex && GetLastError() == ERROR_ALREADY_EXISTS) {
    return EXIT_SUCCESS;
  }

  // One WebView2 profile no matter who launched the app:
  // point WebView2 at the kiosk data dir before the engine
  // (and any WebView) starts, unless the watchdog or the
  // environment already set it.
  {
    wchar_t existing[MAX_PATH];
    DWORD length = GetEnvironmentVariableW(L"WEBVIEW2_USER_DATA_FOLDER",
                                           existing, MAX_PATH);
    if (length == 0) {
      std::wstring profile = HaViewDataDir() + L"\\WebView2";
      CreateDirectoryW(HaViewDataDir().c_str(), nullptr);
      CreateDirectoryW(profile.c_str(), nullptr);
      SetEnvironmentVariableW(L"WEBVIEW2_USER_DATA_FOLDER",
                              profile.c_str());
    }
  }

  // Supervision is on by default: a plain launch starts
  // the watchdog when none is running, so double-clicking
  // the exe gets the same supervised kiosk the installer's
  // logon task provides. The watchdog is a singleton (its
  // own mutex), so this never doubles up. Debug builds
  // skip it: a debugger session must be able to close the
  // app without the watchdog relaunching it.
#if defined(NDEBUG)
  if (!no_watchdog && !HaViewWatchdogRunning()) {
    HaViewSpawnWatchdog();
  }
#else
  (void)no_watchdog;
#endif

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"ha_view", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
