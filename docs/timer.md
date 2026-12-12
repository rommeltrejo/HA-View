# Timer

The Timer face shows the time and your soonest Home Assistant
timer. The Timer app shows all of your timers and lets you
manage them.

## The face

![Timer face, showing the current time and the soonest timer's remaining time, in Light mode](images/timer-face-light.png)

![Timer face, showing the current time and the soonest timer's remaining time, in Dark mode](images/timer-face-dark.png)

## What you see on the face

- The current time, large.
- The soonest timer's remaining time, in amber, with the
  timer's name below it.
- A ring of ticks around the edge, showing how much of the
  timer is left.
- If there is no timer, it says "No timer".

## The app

![Timer app, showing the soonest timer and the other timers, in Light mode](images/timer-light.png)

![Timer app, showing the soonest timer and the other timers, in Dark mode](images/timer-dark.png)

## What you see in the app

- The same soonest timer, with the same ring.
- Your other timers, at the top right, each with its remaining
  time. A paused timer says "Paused".

## What you can do

- On the face, **tap the countdown** to open the Timer app.
- In the app, use **Pause** or **Resume** and **Cancel** on a
  timer to control it in Home Assistant.
- In the app, tap **+** to start a new timer: pick a duration
  on the wheel and tap **Start**. It runs on a timer helper
  that is idle in Home Assistant — the sheet names it. If no
  timer helper is idle, the sheet says to add a Timer helper
  in Home Assistant first.
- Tap the back arrow at the top left, swipe down, or swipe
  from the left edge to the right, to go back to where you
  opened it from — its face if you tapped the face, the
  Apps Drawer if you opened it there.

## When a timer finishes

When a timer reaches zero, the tone plays and the Timer face
opens showing **Done** with the timer's name, until you tap
**Dismiss**. A timer that is cancelled never shows Done — only
one that actually ran out.

![Timer app showing a finished timer, in Light mode](images/timer-done-light.png)

![Timer app showing a finished timer, in Dark mode](images/timer-done-dark.png)

A timer alerts you while the app is open: when it finishes,
the tone loops and the Timer face shows Done with the
timer's name, until you dismiss it. A timer never alerts
with the app closed. A paused or cancelled timer never
shows Done.

## Starting a new timer

![New timer sheet with a duration wheel, in Light mode](images/timer-new-light.png)

![New timer sheet with a duration wheel, in Dark mode](images/timer-new-dark.png)

## When the Timer face appears on its own

When a Home Assistant timer starts or pauses, the Timer face
opens on its own after a short delay, so you see the countdown
without swiping to it. When no live timer is left, Home goes
back to the face you were on. This only happens when the Timer
face is turned on in Settings.

## Settings

In Settings, under Advanced and Timer, you can turn the
Timer face on or off, change how soon it appears after a
timer starts or pauses, and choose whether other timers are
shown.

## If the face is missing

The Timer face only appears once Home Assistant has a timer
helper. It appears on its own once one exists.
