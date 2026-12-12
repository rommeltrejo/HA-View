# Weather app

The Weather app shows the full forecast: the current
conditions at the top, a Conditions panel with the hourly
forecast, then the daily forecast and highlights below.

![Weather app, showing the current conditions and the Conditions panel, in Light mode](images/weather-app-light.png)

![Weather app, showing the current conditions and the Conditions panel, in Dark mode](images/weather-app-dark.png)

## What you see

- The place name, centred, with the current temperature
  large below it, the condition, and today's high and low,
  over a painted sky (Home Assistant gives no sky photo).
- The Conditions panel: a horizontal strip of hours, each
  with the hour, the condition, and the temperature. The
  toggle at the top right of the panel switches the strip
  between temperature (cloud icon) and precipitation (drop
  icon). The wind icon is shown greyed out and does nothing:
  Home Assistant's hourly forecast carries no hourly wind,
  so there is nothing to show.
- The daily forecast: each day with its condition, the
  chance of rain when reported, and the low and high
  temperatures.
- Highlights: the current conditions for context.

## What you can do

- When Home Assistant has more than one weather device,
  tap the menu icon at the top left. A panel opens over
  the left third of the screen, with the app still visible
  behind it on the right. It lists every weather device:
  name, condition, and temperature, with the current one
  highlighted. Tap one to switch to it; tap outside the
  panel, or the X at its top, to close it without changing
  anything. There is no search: the list is exactly the
  weather devices Home Assistant reports, and no per-city
  time is shown, because Home Assistant gives no timezone
  per device. Your pick is remembered; if that device ever
  disappears, the app goes back to picking automatically.

![Weather locations menu, in Light mode](images/weather-locations-light.png)

![Weather locations menu, in Dark mode](images/weather-locations-dark.png)
- Scroll the list to see more hours and days.
- Tap the back arrow at the top left, swipe down, or swipe
  from the left edge to the right, to go back to where you
  opened it from — its face if you tapped the face, the
  Apps Drawer if you opened it there.

## Opening it

Tap the [Weather face](weather-face.md), or open the Apps
Drawer and tap Weather. The app only appears in the drawer once
Home Assistant has a weather device. The clock at the top
right is the device's own clock.
