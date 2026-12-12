# Dimmed Clock

After 10 minutes with no touch, Home shows the Dimmed Clock
instead of the far view. The screen never goes dark: the clock
stays visible, dim and warm, until you touch the screen. The
screen itself dims too, where the screen allows it, and its
brightness comes back when you wake it. The Dimmed Clock
looks the same in Light mode and Dark mode: it is always dark.

![Dimmed Clock, showing a dim warm clock on black, in Light mode](images/aod-light.png)

![Dimmed Clock, showing a dim warm clock on black, in Dark mode](images/aod-dark.png)

## What you see

- The time only, in dim warm letters on black.
- Nothing else: no face, no tiles, no controls.

## Drift

The clock slowly shifts its position by a small amount, step
by step, once a minute. It never sits on the same pixels for
long, and it never moves far from the middle. This is to
avoid wearing out one spot on the screen.

## Night hours

During the night hours, the clock is at its warmest and
dimmest, but it stays visible. Night hours never turn the
screen off. The default night hours are 10 at night to 7 in
the morning. Change them in Settings, under Always-on
display, with Night hours start and Night hours end.

## Waking

Tap anywhere on the Dimmed Clock to wake it. You go back to
the last face you were on, in full detail. The tap is used
only to wake: it does not also press a control on the face
underneath.

On a device with a proximity sensor, coming near the screen
also wakes it, and Home stays awake while you are near. Turn
that off in Settings, under Always-on display, with Wake
when you approach. The screen dimming has its own switch
there too: Dim the screen itself.

## Staying running

HA View keeps itself running. If the app stops or the device
restarts, HA View comes back on its own, fullscreen, with
your settings and sign-in intact. On Android, if Settings
shows "Let HA View keep running" under Always-on display,
tap it and allow HA View to run without battery limits —
without that, Android may stop HA View in the background
and it cannot restart itself.
