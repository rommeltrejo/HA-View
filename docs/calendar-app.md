# Calendar app

The Calendar app is a month grid with the selected day's
events below it. In the app, today is a small circle in the
grid — dark blue in Light mode, light blue in Dark mode.

![Calendar app, showing the month grid and the selected day's events, in Light mode](images/calendar-app-light.png)

![Calendar app, showing the month grid and the selected day's events, in Dark mode](images/calendar-app-dark.png)

## What you see

- The month grid, with today marked and days that have
  events marked.
- Below the grid, only the selected day's events, in a
  slim list that fills the rest of the screen — white in
  Light mode, dark in Dark mode. Each event shows its name,
  its time (or "All day"), and, when known, its place and
  which calendar it is on. This is the Upcoming list:
  the coming days' events, grouped by day, starting
  with today.

![Upcoming list, in Light mode](images/upcoming-light.png)

![Upcoming list, in Dark mode](images/upcoming-dark.png)

## What you can do

- Tap a day in the grid to see that day's events.
- Tap **Today** to jump back to today.
- Use the month arrows to move to past or future months;
  the app fetches that month's events from Home Assistant.
- Tap **+ Add** to add an event to the selected day.

![Add event dialog, in Light mode](images/calendar-dialog-light.png)

![Add event dialog, in Dark mode](images/calendar-dialog-dark.png)
- Tap an event, then the blue edit button inside it, to
  change it, or the red delete button to remove it
  (with a confirm sheet). Add, edit, and delete act on
  Home Assistant through its calendar services, so the
  change shows up everywhere else too.
- Tap the back arrow at the top left, swipe down, or swipe
  from the left edge to the right, to go back to where you
  opened it from — its face if you tapped the face, the
  Apps Drawer if you opened it there.

## Opening it

Open the Apps Drawer and tap Calendar. The app only appears
in the drawer once Home Assistant has a calendar.

## Picking which calendars show

In Settings, under Advanced and Calendars, you can pick which
of your calendars are shown.
