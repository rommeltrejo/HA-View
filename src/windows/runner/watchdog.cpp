#include "watchdog.h"

#include <windows.h>

#include <tlhelp32.h>
#include <winternl.h>

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cwchar>
#include <cwctype>
#include <map>
#include <vector>

namespace {

constexpr int kCheckSeconds = 5;
constexpr int kNoWindowRestartSeconds = 60;
constexpr int kUnresponsiveRestartSeconds = 30;
constexpr int kHeartbeatStaleSeconds = 30;
constexpr int kHealthyResetSeconds = 120;
constexpr int kInitialRestartDelaySeconds = 2;
constexpr int kMaxRestartDelaySeconds = 60;

std::wstring ExePath() {
  wchar_t buffer[MAX_PATH];
  DWORD length = GetModuleFileNameW(nullptr, buffer, MAX_PATH);
  if (length == 0 || length >= MAX_PATH) return L"";
  return std::wstring(buffer, length);
}

std::wstring ExeDir() {
  std::wstring path = ExePath();
  size_t slash = path.find_last_of(L'\\');
  return slash == std::wstring::npos ? L"." : path.substr(0, slash);
}

bool EnsureDir(const std::wstring& dir) {
  if (CreateDirectoryW(dir.c_str(), nullptr)) return true;
  return GetLastError() == ERROR_ALREADY_EXISTS;
}

std::wstring LogPath() { return HaViewDataDir() + L"\\watchdog.log"; }

void Log(const std::wstring& message) {
  EnsureDir(HaViewDataDir());
  std::wstring path = LogPath();
  WIN32_FILE_ATTRIBUTE_DATA attrs;
  if (GetFileAttributesExW(path.c_str(), GetFileExInfoStandard, &attrs)) {
    ULARGE_INTEGER size;
    size.LowPart = attrs.nFileSizeLow;
    size.HighPart = attrs.nFileSizeHigh;
    if (size.QuadPart > 1024 * 1024) {
      std::wstring old = path + L".old";
      DeleteFileW(old.c_str());
      MoveFileW(path.c_str(), old.c_str());
    }
  }
  SYSTEMTIME now;
  GetLocalTime(&now);
  wchar_t stamp[64];
  swprintf_s(stamp, L"%04d-%02d-%02d %02d:%02d:%02d ", now.wYear, now.wMonth,
             now.wDay, now.wHour, now.wMinute, now.wSecond);
  FILE* file = nullptr;
  if (_wfopen_s(&file, path.c_str(), L"a, ccs=UTF-8") == 0 && file) {
    fwprintf(file, L"%s%s\n", stamp, message.c_str());
    fclose(file);
  }
}

std::wstring Lower(std::wstring value) {
  std::transform(value.begin(), value.end(), value.begin(),
                 [](wchar_t c) { return std::towlower(c); });
  return value;
}

DWORD OwnSession() {
  DWORD session = 0;
  ProcessIdToSessionId(GetCurrentProcessId(), &session);
  return session;
}

// True when the process runs this exe in a helper mode
// (--watchdog / --status) rather than as the app. The
// watchdog and status modes share the app's exe path, so
// path matching alone cannot tell them apart.
bool IsHelperModeProcess(DWORD pid) {
  HANDLE process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
  if (!process) return false;
  // ProcessCommandLine (60) returns a UNICODE_STRING followed
  // by the command-line text.
  ULONG needed = 0;
  NtQueryInformationProcess(process, static_cast<PROCESSINFOCLASS>(60),
                            nullptr, 0, &needed);
  bool helper = false;
  if (needed > sizeof(UNICODE_STRING)) {
    std::vector<char> buffer(needed);
    if (NtQueryInformationProcess(process, static_cast<PROCESSINFOCLASS>(60),
                                  buffer.data(), needed, &needed) >= 0) {
      auto* text = reinterpret_cast<UNICODE_STRING*>(buffer.data());
      if (text->Buffer && text->Length > 0) {
        std::wstring command = Lower(
            std::wstring(text->Buffer, text->Length / sizeof(wchar_t)));
        helper = command.find(L"--watchdog") != std::wstring::npos ||
                 command.find(L"--status") != std::wstring::npos;
      }
    }
  }
  CloseHandle(process);
  return helper;
}

bool HasFlutterWindow(DWORD pid);

// The running app process for this install in this session,
// or 0. Matches by full exe path so a dev build elsewhere
// is never adopted or killed. Helper-mode processes
// (--watchdog / --status) are skipped: they share the exe
// path but are not the app.
DWORD FindAppProcess() {
  std::wstring exe = Lower(ExePath());
  DWORD own_pid = GetCurrentProcessId();
  DWORD session = OwnSession();
  HANDLE snapshot = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if (snapshot == INVALID_HANDLE_VALUE) return 0;
  PROCESSENTRY32W entry;
  entry.dwSize = sizeof(entry);
  std::vector<DWORD> candidates;
  if (Process32FirstW(snapshot, &entry)) {
    do {
      if (entry.th32ProcessID == own_pid || entry.th32ProcessID == 0) continue;
      DWORD pid_session = 0;
      if (!ProcessIdToSessionId(entry.th32ProcessID, &pid_session) ||
          pid_session != session) {
        continue;
      }
      HANDLE process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE,
                                   entry.th32ProcessID);
      if (!process) continue;
      wchar_t buffer[MAX_PATH];
      DWORD length = MAX_PATH;
      bool matches = QueryFullProcessImageNameW(process, 0, buffer, &length) &&
                     Lower(std::wstring(buffer, length)) == exe;
      CloseHandle(process);
      if (matches && !IsHelperModeProcess(entry.th32ProcessID)) {
        candidates.push_back(entry.th32ProcessID);
      }
    } while (Process32NextW(snapshot, &entry));
  }
  CloseHandle(snapshot);
  if (candidates.empty()) return 0;
  for (DWORD pid : candidates) {
    if (HasFlutterWindow(pid)) return pid;
  }
  return candidates[0];
}

bool IsAlive(DWORD pid) {
  HANDLE process = OpenProcess(SYNCHRONIZE, FALSE, pid);
  if (!process) return false;
  bool alive = WaitForSingleObject(process, 0) == WAIT_TIMEOUT;
  CloseHandle(process);
  return alive;
}

void KillTree(DWORD root_pid) {
  HANDLE snapshot = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  std::map<DWORD, DWORD> parents;
  if (snapshot != INVALID_HANDLE_VALUE) {
    PROCESSENTRY32W entry;
    entry.dwSize = sizeof(entry);
    if (Process32FirstW(snapshot, &entry)) {
      do {
        parents[entry.th32ProcessID] = entry.th32ParentProcessID;
      } while (Process32NextW(snapshot, &entry));
    }
    CloseHandle(snapshot);
  }
  std::vector<DWORD> order;
  order.push_back(root_pid);
  for (size_t i = 0; i < order.size(); ++i) {
    for (const auto& pair : parents) {
      if (pair.second == order[i] &&
          std::find(order.begin(), order.end(), pair.first) == order.end()) {
        order.push_back(pair.first);
      }
    }
  }
  for (auto it = order.rbegin(); it != order.rend(); ++it) {
    HANDLE process = OpenProcess(PROCESS_TERMINATE | SYNCHRONIZE, FALSE, *it);
    if (process) {
      TerminateProcess(process, 1);
      WaitForSingleObject(process, 5000);
      CloseHandle(process);
    }
  }
}

DWORD LaunchApp() {
  std::wstring data_dir = HaViewDataDir();
  EnsureDir(data_dir);
  std::wstring webview_dir = data_dir + L"\\WebView2";
  EnsureDir(webview_dir);

  // Environment: current block with WEBVIEW2_USER_DATA_FOLDER
  // pointed at the kiosk profile (never beside the exe).
  std::wstring env_block;
  LPWCH env = GetEnvironmentStringsW();
  if (env) {
    for (LPWCH p = env; *p; p += wcslen(p) + 1) {
      std::wstring entry(p);
      if (Lower(entry).rfind(L"webview2_user_data_folder=", 0) != 0) {
        env_block += entry;
        env_block.push_back(L'\0');
      }
    }
    FreeEnvironmentStringsW(env);
  }
  env_block += L"WEBVIEW2_USER_DATA_FOLDER=" + webview_dir;
  env_block.push_back(L'\0');
  env_block.push_back(L'\0');

  STARTUPINFOW startup{};
  startup.cb = sizeof(startup);
  PROCESS_INFORMATION info{};
  std::wstring exe = ExePath();
  std::wstring dir = ExeDir();
  BOOL ok = CreateProcessW(exe.c_str(), nullptr, nullptr, nullptr, FALSE,
                           CREATE_UNICODE_ENVIRONMENT, env_block.data(),
                           dir.c_str(), &startup, &info);
  if (!ok) return 0;
  CloseHandle(info.hThread);
  DWORD pid = info.dwProcessId;
  CloseHandle(info.hProcess);
  return pid;
}

// ---- Window inspection and repair (ported from the ps1
// supervisor's native helpers) ----

struct WindowInfo {
  HWND hwnd = nullptr;
  bool visible = false;
  bool minimized = false;
  bool enabled = false;
  LONG_PTR style = 0;
  std::wstring class_name;
  RECT bounds{};
  RECT monitor{};
};

bool ReadWindow(HWND hwnd, WindowInfo* out) {
  if (!GetWindowRect(hwnd, &out->bounds)) return false;
  HMONITOR monitor = MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
  MONITORINFO mi{};
  mi.cbSize = sizeof(mi);
  if (!monitor || !GetMonitorInfoW(monitor, &mi)) return false;
  out->monitor = mi.rcMonitor;
  wchar_t name[128];
  int length = GetClassNameW(hwnd, name, 128);
  out->class_name = length > 0 ? std::wstring(name, length) : L"";
  out->hwnd = hwnd;
  out->visible = IsWindowVisible(hwnd) != FALSE;
  out->enabled = IsWindowEnabled(hwnd) != FALSE;
  out->minimized = IsIconic(hwnd) != FALSE;
  out->style = GetWindowLongPtrW(hwnd, GWL_STYLE);
  return true;
}

struct EnumState {
  DWORD pid;
  std::vector<WindowInfo> windows;
};

BOOL CALLBACK EnumForProcess(HWND hwnd, LPARAM param) {
  auto* state = reinterpret_cast<EnumState*>(param);
  DWORD owner = 0;
  GetWindowThreadProcessId(hwnd, &owner);
  if (owner == state->pid) {
    WindowInfo info;
    if (ReadWindow(hwnd, &info)) state->windows.push_back(info);
  }
  return TRUE;
}

bool FindWindowForProcess(DWORD pid, WindowInfo* out) {
  EnumState state{pid, {}};
  EnumWindows(EnumForProcess, reinterpret_cast<LPARAM>(&state));
  if (state.windows.empty()) return false;
  std::sort(state.windows.begin(), state.windows.end(),
            [](const WindowInfo& a, const WindowInfo& b) {
              int am = a.class_name == L"FLUTTER_RUNNER_WIN32_WINDOW" ? 1 : 0;
              int bm = b.class_name == L"FLUTTER_RUNNER_WIN32_WINDOW" ? 1 : 0;
              if (am != bm) return bm < am;
              int av = a.visible ? 1 : 0;
              int bv = b.visible ? 1 : 0;
              if (av != bv) return bv < av;
              long long aa = static_cast<long long>(a.bounds.right - a.bounds.left) *
                             (a.bounds.bottom - a.bounds.top);
              long long ba = static_cast<long long>(b.bounds.right - b.bounds.left) *
                             (b.bounds.bottom - b.bounds.top);
              return ba < aa;
            });
  *out = state.windows[0];
  return true;
}

bool HasFlutterWindow(DWORD pid) {
  EnumState state{pid, {}};
  EnumWindows(EnumForProcess, reinterpret_cast<LPARAM>(&state));
  for (const WindowInfo& info : state.windows) {
    if (info.class_name == L"FLUTTER_RUNNER_WIN32_WINDOW") return true;
  }
  return false;
}

bool IsFullMonitor(const WindowInfo& info) {
  return std::abs(info.bounds.left - info.monitor.left) <= 2 &&
         std::abs(info.bounds.top - info.monitor.top) <= 2 &&
         std::abs(info.bounds.right - info.monitor.right) <= 2 &&
         std::abs(info.bounds.bottom - info.monitor.bottom) <= 2;
}

bool IsBorderless(const WindowInfo& info) {
  return (info.style & WS_CAPTION) == 0 && (info.style & WS_THICKFRAME) == 0;
}

bool ApplyBorderlessMonitorBounds(const WindowInfo& info) {
  LONG_PTR style = GetWindowLongPtrW(info.hwnd, GWL_STYLE);
  LONG_PTR remove = WS_CAPTION | WS_THICKFRAME | WS_BORDER | WS_DLGFRAME;
  SetWindowLongPtrW(info.hwnd, GWL_STYLE, style & ~remove);
  return SetWindowPos(info.hwnd, nullptr, info.monitor.left, info.monitor.top,
                      info.monitor.right - info.monitor.left,
                      info.monitor.bottom - info.monitor.top,
                      SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED) != FALSE;
}

// Composition WebViews use hidden CustomPlatformView hosts.
// Some versions create these as owned top-level windows (no
// WS_CHILD); MoveFocus can then activate an invisible window
// instead of the Flutter shell. Keep these specific hosts as
// children of the visible Flutter view, without showing them
// or touching their WebView2 controllers/profile.
int RepairInputHosts(HWND main) {
  HWND flutter = nullptr;
  for (HWND child = GetWindow(main, GW_CHILD); child;
       child = GetWindow(child, GW_HWNDNEXT)) {
    wchar_t name[128];
    if (GetClassNameW(child, name, 128) > 0 &&
        std::wstring(name) == L"FLUTTERVIEW") {
      flutter = child;
      break;
    }
  }
  if (!flutter) return 0;
  DWORD owner = 0;
  GetWindowThreadProcessId(main, &owner);
  EnumState state{owner, {}};
  EnumWindows(EnumForProcess, reinterpret_cast<LPARAM>(&state));
  int repaired = 0;
  for (const WindowInfo& info : state.windows) {
    if (info.visible || info.class_name != L"CustomPlatformView") continue;
    LONG_PTR style = GetWindowLongPtrW(info.hwnd, GWL_STYLE);
    SetWindowLongPtrW(info.hwnd, GWL_STYLE,
                      (style & ~0x80CF0000LL) | WS_CHILD);
    SetParent(info.hwnd, flutter);
    SetWindowPos(info.hwnd, nullptr, 0, 0, 0, 0,
                 SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED |
                     SWP_NOSIZE | SWP_NOMOVE);
    ++repaired;
  }
  return repaired;
}

bool HiddenForegroundOwned(HWND main) {
  HWND foreground = GetForegroundWindow();
  if (!foreground || foreground == main || IsWindowVisible(foreground)) {
    return false;
  }
  DWORD owner = 0, foreground_owner = 0;
  GetWindowThreadProcessId(main, &owner);
  GetWindowThreadProcessId(foreground, &foreground_owner);
  return owner != 0 && owner == foreground_owner;
}

// Recover only an invisible foreground window owned by this
// app. Never join another application's input queue or steal
// focus from a visible WebView.
bool RepairHiddenForeground(HWND main) {
  if (!IsWindowVisible(main) || !IsWindowEnabled(main) ||
      !HiddenForegroundOwned(main)) {
    return false;
  }
  DWORD owner = 0;
  DWORD target = GetWindowThreadProcessId(main, &owner);
  DWORD current = GetCurrentThreadId();
  bool attached = false;
  bool ok = false;
  if (current != target) {
    attached = AttachThreadInput(current, target, TRUE) != FALSE;
    if (!attached) return false;
  }
  if (SetForegroundWindow(main) && GetForegroundWindow() == main) {
    for (HWND child = GetWindow(main, GW_CHILD); child;
         child = GetWindow(child, GW_HWNDNEXT)) {
      wchar_t name[128];
      if (GetClassNameW(child, name, 128) > 0 &&
          std::wstring(name) == L"FLUTTERVIEW" && IsWindowVisible(child) &&
          IsWindowEnabled(child)) {
        SetFocus(child);
        break;
      }
    }
    ok = GetForegroundWindow() == main;
  }
  if (attached) AttachThreadInput(current, target, FALSE);
  return ok;
}

// Seconds since the heartbeat file was last written, or -1
// when it does not exist.
long long HeartbeatAgeSeconds() {
  WIN32_FILE_ATTRIBUTE_DATA attrs;
  if (!GetFileAttributesExW(HaViewHeartbeatPath().c_str(),
                            GetFileExInfoStandard, &attrs)) {
    return -1;
  }
  FILETIME now;
  GetSystemTimeAsFileTime(&now);
  ULARGE_INTEGER now_int, file_int;
  now_int.LowPart = now.dwLowDateTime;
  now_int.HighPart = now.dwHighDateTime;
  file_int.LowPart = attrs.ftLastWriteTime.dwLowDateTime;
  file_int.HighPart = attrs.ftLastWriteTime.dwHighDateTime;
  if (now_int.QuadPart <= file_int.QuadPart) return 0;
  return static_cast<long long>((now_int.QuadPart - file_int.QuadPart) /
                                10000000ULL);
}

long long NowSeconds() {
  return static_cast<long long>(GetTickCount64() / 1000);
}

std::wstring PidText(DWORD pid) {
  wchar_t buffer[32];
  swprintf_s(buffer, L"%lu", pid);
  return buffer;
}

}  // namespace

std::wstring HaViewDataDir() {
  wchar_t buffer[MAX_PATH];
  DWORD length = GetEnvironmentVariableW(L"LOCALAPPDATA", buffer, MAX_PATH);
  std::wstring base = length > 0 && length < MAX_PATH
                          ? std::wstring(buffer, length)
                          : ExeDir();
  return base + L"\\HA View";
}

std::wstring HaViewHeartbeatPath() {
  return HaViewDataDir() + L"\\heartbeat.txt";
}

std::wstring HaViewInstallTag() {
  std::wstring path = Lower(ExePath());
  uint32_t hash = 2166136261u;
  for (wchar_t c : path) {
    hash ^= static_cast<uint32_t>(c);
    hash *= 16777619u;
  }
  wchar_t buffer[16];
  swprintf_s(buffer, L"%08x", hash);
  return buffer;
}

std::wstring HaViewWatchdogMutexName() {
  return L"Local\\HAViewWatchdog-" + HaViewInstallTag();
}

bool HaViewWatchdogRunning() {
  HANDLE mutex =
      OpenMutexW(SYNCHRONIZE, FALSE, HaViewWatchdogMutexName().c_str());
  if (!mutex) return false;
  CloseHandle(mutex);
  return true;
}

bool HaViewSpawnWatchdog() {
  std::wstring exe = ExePath();
  if (exe.empty()) {
    Log(L"app could not start watchdog: exe path unknown");
    return false;
  }
  std::wstring command = L"\"" + exe + L"\" --watchdog";
  STARTUPINFOW startup{};
  startup.cb = sizeof(startup);
  PROCESS_INFORMATION process{};
  BOOL ok = CreateProcessW(exe.c_str(), command.data(), nullptr, nullptr,
                           FALSE, DETACHED_PROCESS | CREATE_NEW_PROCESS_GROUP,
                           nullptr, ExeDir().c_str(), &startup, &process);
  if (!ok) {
    Log(L"app could not start watchdog: CreateProcess error " +
        std::to_wstring(GetLastError()));
    return false;
  }
  CloseHandle(process.hThread);
  CloseHandle(process.hProcess);
  Log(L"app started watchdog (none was running)");
  return true;
}

void HaViewAppendLog(const std::wstring& message) { Log(message); }

int RunWatchdog() {
  HANDLE mutex =
      CreateMutexW(nullptr, FALSE, HaViewWatchdogMutexName().c_str());
  if (mutex && GetLastError() == ERROR_ALREADY_EXISTS) {
    Log(L"watchdog already running; exiting");
    CloseHandle(mutex);
    return 0;
  }

  Log(L"watchdog started for " + ExePath());
  int restart_delay = kInitialRestartDelaySeconds;
  long long restart_at = 0;
  DWORD app_pid = 0;
  long long app_since = 0;
  long long no_window_since = -1;
  long long unresponsive_since = -1;
  long long healthy_since = -1;

  while (true) {
    if (app_pid == 0) {
      app_pid = FindAppProcess();
      if (app_pid == 0) {
        if (NowSeconds() < restart_at) {
          Sleep(1000);
          continue;
        }
        app_pid = LaunchApp();
        if (app_pid == 0) {
          Log(L"app launch failed");
          restart_at = NowSeconds() + restart_delay;
          restart_delay = std::min(kMaxRestartDelaySeconds, restart_delay * 2);
          Sleep(1000);
          continue;
        }
        Log(L"app started (pid " + PidText(app_pid) + L")");
      } else {
        Log(L"app adopted (pid " + PidText(app_pid) + L")");
      }
      app_since = NowSeconds();
      no_window_since = -1;
      unresponsive_since = -1;
      healthy_since = -1;
    }

    if (!IsAlive(app_pid)) {
      Log(L"app exited (pid " + PidText(app_pid) + L")");
      app_pid = 0;
      restart_at = NowSeconds() + restart_delay;
      restart_delay = std::min(kMaxRestartDelaySeconds, restart_delay * 2);
      Sleep(1000);
      continue;
    }

    WindowInfo info;
    bool have_window = FindWindowForProcess(app_pid, &info);
    if (have_window) {
      no_window_since = -1;
      if (info.minimized || !info.visible) {
        ShowWindow(info.hwnd, SW_SHOWNOACTIVATE);
        ReadWindow(info.hwnd, &info);
        Log(L"window restored (was hidden or minimized)");
      }
      if (!IsBorderless(info) || !IsFullMonitor(info)) {
        ApplyBorderlessMonitorBounds(info);
        ReadWindow(info.hwnd, &info);
        Log(L"fullscreen applied (was not borderless full-monitor)");
      }
      int repaired = RepairInputHosts(info.hwnd);
      if (repaired > 0) {
        Log(L"input hosts repaired (" + PidText(static_cast<DWORD>(repaired)) +
            L" reparented to Flutter view)");
      }
      if (HiddenForegroundOwned(info.hwnd)) {
        if (RepairHiddenForeground(info.hwnd)) {
          Log(L"hidden foreground repaired");
        } else {
          Log(L"hidden foreground repair deferred");
        }
      }
    } else {
      if (no_window_since < 0) no_window_since = NowSeconds();
      if (NowSeconds() - no_window_since >= kNoWindowRestartSeconds) {
        Log(L"no window for 60s; restarting app");
        KillTree(app_pid);
        app_pid = 0;
        restart_at = NowSeconds() + restart_delay;
        restart_delay = std::min(kMaxRestartDelaySeconds, restart_delay * 2);
        Sleep(1000);
        continue;
      }
    }

    long long heartbeat_age = HeartbeatAgeSeconds();
    bool hung = have_window && IsHungAppWindow(info.hwnd);
    bool heartbeat_stale =
        heartbeat_age > kHeartbeatStaleSeconds ||
        (heartbeat_age < 0 && NowSeconds() - app_since > kNoWindowRestartSeconds);
    if (hung || heartbeat_stale) {
      if (unresponsive_since < 0) unresponsive_since = NowSeconds();
      if (NowSeconds() - unresponsive_since >=
          kUnresponsiveRestartSeconds) {
        Log(hung ? L"window hung for 30s; restarting app"
                 : L"heartbeat stale for 30s; restarting app");
        KillTree(app_pid);
        app_pid = 0;
        restart_at = NowSeconds() + restart_delay;
        restart_delay = std::min(kMaxRestartDelaySeconds, restart_delay * 2);
        Sleep(1000);
        continue;
      }
      healthy_since = -1;
    } else {
      unresponsive_since = -1;
      if (healthy_since < 0) healthy_since = NowSeconds();
      if (NowSeconds() - healthy_since >= kHealthyResetSeconds) {
        restart_delay = kInitialRestartDelaySeconds;
      }
    }

    Sleep(kCheckSeconds * 1000);
  }
}

int RunStatus() {
  if (!AttachConsole(ATTACH_PARENT_PROCESS)) {
    AllocConsole();
  }
  FILE* out = nullptr;
  freopen_s(&out, "CONOUT$", "w", stdout);

  DWORD pid = FindAppProcess();
  bool healthy = false;
  if (pid == 0) {
    wprintf(L"app: not running\n");
    wprintf(L"window: n/a\n");
    wprintf(L"input: n/a\n");
  } else {
    wprintf(L"app: running (pid %lu)\n", pid);
    WindowInfo info;
    if (!FindWindowForProcess(pid, &info)) {
      wprintf(L"window: missing\n");
      wprintf(L"input: n/a\n");
    } else {
      bool fullscreen = info.visible && !info.minimized &&
                        IsFullMonitor(info) && IsBorderless(info);
      if (info.minimized) {
        wprintf(L"window: minimized\n");
      } else if (!info.visible) {
        wprintf(L"window: hidden\n");
      } else if (fullscreen) {
        wprintf(L"window: fullscreen\n");
      } else {
        wprintf(L"window: visible, not fullscreen\n");
      }
      bool input_ok = info.visible && info.enabled &&
                      !HiddenForegroundOwned(info.hwnd);
      wprintf(L"input: %s\n",
              input_ok ? L"healthy"
                       : L"hidden foreground window owned by app");
      long long age = HeartbeatAgeSeconds();
      bool heartbeat_ok = age >= 0 && age <= kHeartbeatStaleSeconds;
      healthy = fullscreen && input_ok && heartbeat_ok &&
                !IsHungAppWindow(info.hwnd);
    }
  }
  long long age = HeartbeatAgeSeconds();
  if (age < 0) {
    wprintf(L"heartbeat: missing\n");
  } else {
    wprintf(L"heartbeat: %llds ago\n", age);
  }
  bool watchdog_running = HaViewWatchdogRunning();
  wprintf(L"watchdog: %s\n", watchdog_running ? L"running" : L"not running");
  wprintf(L"overall: %s\n", healthy ? L"healthy" : L"unhealthy");
  return healthy ? 0 : 1;
}
