#ifndef RUNNER_WATCHDOG_H_
#define RUNNER_WATCHDOG_H_

#include <string>

// Kiosk supervision without a separate daemon: the same
// executable runs in three modes.
//
//   ha_view.exe              the app
//   ha_view.exe --watchdog   supervision loop (logon task):
//                            launches/adopts the app, keeps its
//                            window borderless full-monitor,
//                            repairs hidden WebView input hosts,
//                            restarts on exit, on 60s without a
//                            window, and on 30s unresponsive
//                            (hung window or stale heartbeat)
//   ha_view.exe --status     plain-text health lines; exit 0
//                            when healthy, 1 otherwise
//
// The app writes a heartbeat file every few seconds (see
// the 'heartbeat' kiosk channel method); the watchdog and
// --status read its age. Everything lives under
// %LOCALAPPDATA%\HA View, beside the WebView2 profile.

// %LOCALAPPDATA%\HA View (created on demand by callers).
std::wstring HaViewDataDir();

// The heartbeat file the app refreshes.
std::wstring HaViewHeartbeatPath();

// Short hash of the executable path, so mutexes and
// supervision are scoped to this install (a dev build
// elsewhere never fights the installed kiosk).
std::wstring HaViewInstallTag();

// The watchdog's single-instance mutex name. The watchdog
// is a singleton per install: whoever starts it first
// (the logon task, or the app itself on a plain launch)
// owns supervision; later starts exit quietly.
std::wstring HaViewWatchdogMutexName();

// True when a watchdog for this install is already running.
bool HaViewWatchdogRunning();

// Starts `ha_view.exe --watchdog` detached, for a plain
// app launch that found no watchdog running. Returns
// false (and logs why) when the spawn fails; the app then
// runs unsupervised rather than not at all.
bool HaViewSpawnWatchdog();

// Appends one line to watchdog.log (same file the
// watchdog writes), for app-side supervision events.
void HaViewAppendLog(const std::wstring& message);

int RunWatchdog();
int RunStatus();

#endif  // RUNNER_WATCHDOG_H_
