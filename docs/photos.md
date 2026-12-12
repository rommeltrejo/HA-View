# Photos

Photos shows a photo feed from Home Assistant, full screen.
It does not show a photo library of its own: the feed comes
from a camera in Home Assistant that carries an album feed,
for example an Album Slideshow, an Immich Picture feed, or a
Synology album feed.

## The face

![Photos face, showing the photo feed camera, in Light mode](images/photos-face-light.png)

![Photos face, showing the photo feed camera, in Dark mode](images/photos-face-dark.png)

## What you see on the face

- The latest picture from the photo feed camera, filling the
  screen, with the camera's name and "Latest image" at the
  bottom.
- While no picture has arrived yet, the camera's name on a
  plain screen instead — light in Light mode, dark in Dark
  mode.

## The app

![Photos app, showing the photo feed picker, in Light mode](images/photos-app-light.png)

![Photos app, showing the photo feed picker, in Dark mode](images/photos-app-dark.png)

## What you can do in the app

- **Pick a feed** from the list, when more than one photo feed
  camera exists. The picked feed shows full screen.
- Tap the back arrow at the top left, swipe down, or swipe
  from the left edge to the right, to go back to where you
  opened it from — its face if you tapped the face, the
  Apps Drawer if you opened it there.

## Opening the app

Tap the face, or open the Apps Drawer and tap Photos.

## If the face is missing

Photos only shows a feed if your Home Assistant has a camera
feed set up as an album feed, as above. With no such camera,
the face says "No photo feed found", and the app is not listed
in the drawer. A regular security camera is not a photo feed,
so it does not appear here; it appears on the Cameras face.
