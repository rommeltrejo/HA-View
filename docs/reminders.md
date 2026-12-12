# Reminders

Reminders shows your Home Assistant to-do lists. The face
shows a short view; the app shows the full list, and lets you
tick items off and add new ones.

## The face

![Reminders face, showing the short list view, in Light mode](images/reminders-face-light.png)

![Reminders face, showing the short list view, in Dark mode](images/reminders-face-dark.png)

## What you see on the face

- How many items are still to do, across all of your lists.
- The next item that is due, with its due day, when there is
  one. When nothing is due, it says "Nothing due".

## The app

The app follows the theme: white in Light mode, dark in
Dark mode. Every time it is opened, it opens in
the default list's reminders — the list picked in
Settings (Default reminder list), or the first list when
none is picked — not in the lists view. Tap the back
arrow (top left) in a list to return to the lists view.
The lists view shows the first 4 lists as short,
generously rounded coloured tiles on top, each with its
icon, name, and open count, then further lists (5th
onwards) as plain rows below the tiles (icon, name,
count on the right). Each list appears once. Add List
sits directly under the tiles and rows.
In a list, its items are plain rows: a circle checkbox,
the name, and a secondary line only for data Home
Assistant actually gives (due date and/or description).
No tags or repeat info is shown — Home Assistant does
not provide them.

![Reminders app, showing the list overview, in Light mode](images/reminders-app-light.png)

![Reminders app, showing the list overview, in Dark mode](images/reminders-app-dark.png)

![Reminders app, showing one list's items, in Light mode](images/reminders-list-light.png)

![Reminders app, showing one list's items, in Dark mode](images/reminders-list-dark.png)

## What you can do in the app

- **Pick a list** in the lists view by tapping its tile
  (first 4 lists) or its row (5th onwards). The tiles
  and rows are the lists Home Assistant returns. Each
  list appears once.
- **Default list:** in Settings, pick Default reminder
  list (First list, or a named list). The app opens in
  that list every time; a stored list Home Assistant no
  longer returns falls back to the first list.
- **Add a list** from the lists view: tap + Add List. A
  short prompt tells you the steps — tap Create Helper,
  tap Local To-Do, type a name, tap Submit — tap OK and
  Home Assistant opens in a window (80% of the screen,
  with a close button) where you create the list. Close
  the window and the new list shows up. Lists are made
  in Home Assistant itself: Home Assistant has no way
  for the app to create a list, and deleting or renaming
  a list is done in Home Assistant too.

![Add List instruction popup, in Light mode](images/reminders-add-popup-light.png)

![Add List instruction popup, in Dark mode](images/reminders-add-popup-dark.png)

![Add List Home Assistant window, in Light mode](images/reminders-add-modal-light.png)

![Add List Home Assistant window, in Dark mode](images/reminders-add-modal-dark.png)
- An item's description and/or due day, when Home Assistant
  gives them, show as one secondary line under its name.
  No tags or repeat info is shown — Home Assistant does
  not provide them.
- **Hide completed / Clear completed** live in the small
  3-line menu at the top right of a list. Hide completed
  hides ticked-off items (a checkmark shows when it is
  on); turn it off again to see them struck through and
  greyed. Clear completed removes every ticked-off item
  from the list, and only appears when there are
  ticked-off items to clear.

![Reminders 3-line menu, in Light mode](images/reminders-menu-light.png)

![Reminders 3-line menu, in Dark mode](images/reminders-menu-dark.png)
- **Tap a checkbox** to tick an item off, or to untick it.
- **Tap the floating +** (bottom right) in a list (a text
  box only appears after you tap it), type the item and
  tap Add (or press Enter) to add it to the list. Tap
  Cancel to hide the box again. When the list supports
  it, you can also pick a due date and add a description
  before tapping Add.
- **Tap an item's name** to change it: rename it, change
  or clear its due date, or change or clear its
  description. What you can change depends on what the
  list supports — a list that does not support due dates
  shows no due date control.
- If a change cannot be saved, the app tries again a
  couple of times, then says so and puts the item back
  how it was.
- **Delete an item** with the trash icon on its row.
- Tap the back arrow at the top left, swipe down, or swipe
  from the left edge to the right, to go back to where you
  opened it from — its face if you tapped the face, the
  Apps Drawer if you opened it there.

## Opening the app

Tap the face, or open the Apps Drawer and tap Reminders. The
face and the app only appear once Home Assistant has a to-do
list.
