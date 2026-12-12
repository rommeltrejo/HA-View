# HA View user guide

HA View turns a screen in your home into a simple display for your
Home Assistant home. The main screen is called Home. Home shows one
face at a time: a clock, the weather, your cameras, and more. You
swipe through faces, and you open apps from the Apps Drawer.

Pictures in this guide show sample data, not a live home. Names,
times, and readings in the pictures are examples.

## Start here

- [Getting started](getting-started.md) — first setup, signing in,
  and the first-run steps.
- [Home and gestures](home-and-gestures.md) — what Home is and how
  to move around.
- [Apps Drawer](apps-drawer.md) — opening apps.
- [Home Assistant app](ha-app.md) — your Home Assistant dashboard.
- [Hermes app](hermes.md) — your Hermes web UI.
- [OpenClaw app](openclaw.md) — your OpenClaw web UI.

## Faces

- [Clock](clock.md)
- [Analog Clock](analog-clock.md)
- [Flow](flow.md)
- [Weather face](weather-face.md)
- [Calendar face](calendar-face.md)
- [World Clock](world-clock.md)
- [Safety](safety.md)
- [Timer](timer.md)
- [Home face](home-face.md)
- [Cameras face](cameras-face.md)
- [Media face](media-face.md)
- [Reminders](reminders.md)
- [Doorbell](doorbell.md)
- [Alarms](alarms.md)
- [Photos](photos.md)
- [Glance tiles](complications.md) — tiles on a face that open an app.

## Apps

- [Weather app](weather-app.md)
- [Calendar app](calendar-app.md)
- [Home app](home-app.md)
- [Cameras app](cameras-app.md)
- [Media app](media-app.md)
- [Find My](find-my.md)
- [Settings](settings.md)

## The screen when you are away

- [Far view and Near view](far-and-near.md)
- [Dimmed Clock](always-on-display.md) — the dim clock that shows
  after a long time with no touch.
- [Live Activities chips](live-activities.md) — small chips at the
  top of Home for a running timer, playing music, or the next event.

## Settings and backup

- [First-run wizard](first-run-wizard.md)
- [Backup and restore](backup-restore.md)

## Pictures

These pages have no picture:

- Home Assistant app — no picture. The dashboard is a live
  web page from your own Home Assistant, so it cannot be
  pictured with sample data.
- Backup and restore — no picture. The backup controls live
  in Settings, under Advanced, then Backup & restore, below
  the sections shown in the Settings picture.
- Near view — no separate picture. Near view is the face itself
  in full detail, so each face's own picture shows it.

## Faces and apps that only appear when their devices exist

Some faces and apps only show up when Home Assistant has matching
devices. If you have no weather device, there is no Weather face.
If you have no cameras, there is no Cameras face. This is normal:
nothing is broken, and nothing needs fixing. The face or app
appears on its own once the device exists in Home Assistant.
Hidden faces are different: those are faces you turned off
yourself in Settings, and you can turn them back on there.
See [Settings](settings.md).
