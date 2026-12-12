# Settings

Settings is the app's own settings. Open the Apps Drawer and
tap Settings. To go back to where you opened it from, swipe
down, swipe from the left edge to the right, or use the close
button.

![Settings in Light mode, showing the top sections](images/settings-light.png)

![Settings in Dark mode, showing the top sections](images/settings-dark.png)

Settings shows the simple sections first. Tap Advanced at the
bottom to open the extra sections.

## Home

- **Address**: the Home Assistant address in use.
- **Change address**: change the Home Assistant address, with
  the same address check as the first setup.

## Web apps

Other web UIs beside Home Assistant: [Hermes](hermes.md) and
[OpenClaw](openclaw.md). Each has a **switch** and an
**address** field. Turn the switch on and save the address,
and the app appears in the Apps Drawer. Turning the switch
off hides it again; the saved address is kept. Sign-in stays
on the web UI's own page.

## Theme

- **Automatic, Dark, or Light**: Automatic follows the device.
- **Sync with Home Assistant**: when on, your Dark or Light
  choice is sent to Home Assistant. The theme you picked
  here is the one the app uses — it applies when the app
  starts, without touching Settings. When Home Assistant
  reports its own theme, that is shown here too.
- The whole app follows the theme: every screen is fully light
  in Light mode and fully dark in Dark mode — never a mix of
  the two.

## Faces in Home

This is where you choose which faces Home shows, and in what
order.

- Each face has a **switch**. Turn it off to hide the face
  from Home; turn it on to show it again. Hidden faces stay
  listed here, so you can turn them back on.
- A face that says "No matching devices yet" is hidden
  automatically, because Home Assistant has no matching
  device for it. That is not a hide you made, and nothing in
  Home Assistant is changed. The face appears on its own once
  the device exists.
- Each face has **Up** and **Down** buttons. They move the
  face earlier or later in the swipe order on Home.
- **Start on face**: pick the face Home shows when the app
  starts. Pick None to start on the first face in your order.

## Home favourites

Pick up to 4 favourites for the [Home face](home-face.md).
You can search the list by name. With nothing picked, the
face uses the default: the thermostat, then the first
accessories. If no Home devices exist yet, it says so, and
the favourites use the default once devices appear.

## Apps

A list of the drawer apps, with a note for each: always in the
drawer, or what device makes it appear. This list is for
reading only; it has no switches, because an app with no data
would be a tile that opens nothing.

Under Apps there is also **Drawer background**: what sits
behind the app grid — a pastel colour, a built-in image, or
photos from Home Assistant. Pick **Built-in images** and tap
one of the twenty thumbnails to choose it. Pick **Album** and
the screen names the first photo feed it will use, or says
there is no photo feed and the pastel shows instead.



![Settings, Drawer background set to Album, in Light mode](images/settings-drawer-album-light.png)

![Settings, Drawer background set to Album, in Dark mode](images/settings-drawer-album-dark.png)

Under Apps there is also **Camera dashboard path**: type the
path of a camera dashboard here and tap Save path, to get the
"Open camera dashboard" button in the Cameras app. The button
only appears when the path is saved for the current Home
Assistant address. Tap Clear to remove the saved path. If the
path was saved for a different address, the screen says so:
save it again for this address.

## Always-on display

- **Dimmed Clock**: the dim clock that shows after a long
  time with no touch. See
  [Dimmed Clock](always-on-display.md).
- **Night hours start** and **Night hours end**: the hours
  when the dim clock is at its warmest and dimmest. The
  default is 10 at night to 7 in the morning. The clock stays
  visible through the night; night hours never turn the
  screen off.

## Advanced

Tap Advanced to open these sections. Tap it again to close
them.

- **Calendars**: pick which calendars the Calendar face and
  app show. You can search the list by name.
- **Timer**: turn the Timer face on or off, change how many
  seconds after a timer starts or pauses the Timer face
  appears, and choose whether other timers are shown.
- **World Clock zones**: add or remove the places on the
  [World Clock](world-clock.md) face. You can search the
  list by name.
- **Certificates**: the hosts you allowed during setup, when
  their certificates were not trusted. You can remove a host
  here.
- **About**: the app name and version.
- **Backup & restore**: copy all settings to another screen,
  or restore them after reinstalling. See
  [Backup and restore](backup-restore.md).
