# Apps Drawer

The Apps Drawer is the grid of apps. Swipe up from Home to
open it. The top left shows the day and date, with the time
large below them.

## Background

Settings → Apps → Drawer background picks what sits behind
the app grid. There are three choices:

- **Color** — a soft pastel ground. Mint by default, with
  Pink, Blue, Lavender, and Peach as options. It is a simple
  picker, not a colour wheel. In Dark mode each pastel has a
  darkened version of the same hue. The bottom rows are more
  apps, not a dock.
- **Built-in images** — 20 built-in designs, in four groups —
  Environment (4), Gradient (8), Illustrative (4), and Material
  (4). Each one ships in a light and a dark variant, and the
  drawer shows the variant for the theme: light in Light mode,
  dark in Dark mode. The image covers the whole drawer, but the
  tiles stay solid — the image does not bleed through them —
  and the header and labels turn white over a dark scrim, so
  they stay readable.









- **Album** — photos from Home Assistant. It uses the same
  photo feed as the Photos face: the first camera whose name
  looks like a photo feed (Album Slideshow, Immich, Synology,
  and the like). The photo is fetched once and kept — it does
  not reload every time the drawer opens — and it crossfades
  in. The tiles stay solid and the header and labels stay
  white, the same as with a built-in image. If Home Assistant
  has no photo feed, or no photo has arrived yet, the pastel
  shows instead.

![Apps Drawer over an album photo from Home Assistant, in Light mode](images/drawer-album-light.png)

![Apps Drawer over an album photo from Home Assistant, in Dark mode](images/drawer-album-dark.png)

![Apps Drawer with no photo feed, falling back to the pastel, in Light mode](images/drawer-album-nofeed-light.png)

![Apps Drawer with no photo feed, falling back to the pastel, in Dark mode](images/drawer-album-nofeed-dark.png)

## Grid width

Settings → Apps → Drawer grid picks the grid width.
The default is 5 columns across. The option is 4 columns
across. Header, icon glyphs, labels, and order are
unchanged either way, and there are no widgets and no
dock.

![Apps Drawer, showing the app grid, in Light mode](images/apps-drawer-light.png)

![Apps Drawer, showing the app grid, in Dark mode](images/apps-drawer-dark.png)

## What is in the drawer

- **Home Assistant** — your Home Assistant dashboard. It is
  always in the drawer.
- **Settings** — the app's own settings. It is always in the
  drawer.
- **Home** and **Alarms** are always in the drawer, like Home
  Assistant and Settings.
- **Hermes** and **OpenClaw** — other web UIs, beside Home
  Assistant. Each appears only while it is turned on in
  Settings → Web apps.
- The other apps — Timer, Weather, Calendar, Cameras, Media,
  Reminders, Photos, and Find My — appear only when their data
  exists. An app with no matching devices is not listed, so
  every tile in the drawer opens something that works.
  Doorbell has no app of its own: a doorbell alert opens the
  Cameras app, where the feeds live.

## Using the drawer

Tap a tile to open that app. To go back to Home, tap the back
arrow at the top left, swipe down, or swipe from the left edge
to the right.
