# HA View 0.20.0

HA View turns a screen in your home into a simple, touch-friendly
display for your Home Assistant home. Home shows one face at a
time — a clock, the weather, your cameras, and more — and the
Apps Drawer opens the full apps: Home Assistant, Weather,
Calendar, Media, Reminders, Cameras, and Settings.

See the [user guide](docs/README.md) for what each face and
app shows and how to use it. Pictures in the guide show sample
data, not a live home.

## What it is

- **Home**: one face at a time, filling the screen. Swipe
  sideways to another face, swipe up for the Apps Drawer,
  swipe down from an app to come back to Home.
- **Home Assistant app**: your own Home Assistant dashboard,
  kept loaded in the background so it shows at once when you
  come back to it.
- **Faces**: Clock, Analog Clock, Flow, Weather, Calendar,
  World Clock, Safety, Timer, Home, Cameras, Media,
  Reminders, Doorbell, Alarms, and Photos. A face only
  appears when Home Assistant has matching devices for it,
  or when you turn it on in Settings.
- **Far view and Dimmed Clock**: after 2 minutes with no
  touch, Home shows a simplified far view of the same face;
  after 10 minutes, a dim warm clock, until you touch the
  screen.
- **Settings**: faces and their order, favourites, theme,
  drawer background and grid, room sensor, calendars, and
  backup and restore, all from the Apps Drawer.

It shows your Home Assistant home, plus the clocks and
local alarms that live on the screen itself. It never asks
for your Home Assistant password on its own screens — you
sign in on Home Assistant's own sign-in page.

HA View is an independent project. It is not affiliated
with or endorsed by Home Assistant, Nabu Casa, or Apple.

## License

Apache License 2.0 with a modified Commons Clause — see
[LICENSE](LICENSE). Free for any use, including production,
as long as the product is free to use. If anyone must pay to
use the product, a separate commercial license from the
copyright holder is required first.

The clause is modified from the standard Commons Clause: the
test is whether anyone must pay to use the product, not
whether a product's value derives substantially from the
software.

Example: selling a tablet with HA View preinstalled counts
as a Sale, because the buyer pays for a product that includes
it — a commercial license is required. Selling the same
tablet and giving buyers a script to install HA View
themselves does not count as a Sale — the product itself
stays free to use.
