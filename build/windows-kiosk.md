# Windows kiosk

Build on a Windows build machine with
`dart run build/build.windows.dart`; the physical kiosk
needs only the installer output and the VC++/WebView2
runtimes (the installer adds them when missing). See
`build/README.md` for the full command list.

## Deploying

Run `HAView-Setup.exe` on the tablet as administrator.
For a dedicated kiosk account, pass it at install time:

```sh
HAView-Setup.exe /KioskUser=kiosk
```

The installer places the app in
`Program Files\HA View\versions\<version>`, records the
current version in `HKLM\Software\HA View`, sets
always-on power and a Private network profile, registers
the watchdog logon task, and health-gates the new version
with `ha_view.exe --status` — restoring the previous
version automatically if the new one does not come up
healthy. The three newest versions are kept.

The installer does not create accounts, configure
automatic sign-in, or reboot. Automatic sign-in for the
kiosk account is a Windows setting (netplwiz / registry),
configured outside HA View. The watchdog task uses an
interactive logon token, so it runs when the kiosk
account signs in and stores no password.

## Kiosk behavior

The **HA View Kiosk** scheduled task starts
`ha_view.exe --watchdog` at kiosk logon (15-second delay).
The watchdog launches or adopts the app, restores its
window if hidden or minimized, reapplies borderless
full-monitor bounds if the window drifts, repairs hidden
WebView input hosts, and restarts the app if it exits,
has no window after 60 seconds, or stays unresponsive
for 30 seconds (hung window or stale heartbeat). It logs
to `%LOCALAPPDATA%\HA View\watchdog.log`. A second task,
**HA View Network Private**, re-asserts the Private
network profile whenever the network changes.

The app refreshes `%LOCALAPPDATA%\HA View\heartbeat.txt`
every few seconds. The WebView2 profile stays at
`%LOCALAPPDATA%\HA View\WebView2` via the process-scoped
`WEBVIEW2_USER_DATA_FOLDER` the watchdog sets when it
launches the app. Never move it beside the executable in
Program Files, reset it, or uninstall during a normal
update.

## Checking a deploy

Run the installed executable with `--status`:

```sh
"C:\Program Files\HA View\versions\<version>\ha_view.exe" --status
```

It prints app, window, input, heartbeat, and watchdog
health in plain text and exits 0 when healthy. Reboot /
logon, minimize, rotation, sleep/wake, rendered content,
and Home Assistant sign-in are separate checks; do not
reboot or change sign-in without approval.
