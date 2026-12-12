# Media app

The Media app is the full player, with the full list of
players below it. Controls act on the selected player
only.

![Media app, showing the full player and the player list, in Light mode](images/media-app-light.png)

![Media app, showing the full player and the player list, in Dark mode](images/media-app-dark.png)

## What you see

- The selected player's art, large and centred, with its
  title and artist centred below it, and its source.
  Behind the art, the same art enlarged, blurred, and
  darkened, cropped to the top. When the player has no
  art, the background and the art tile are a fixed soft
  gradient with a large white music note — blue-grey in
  Light mode, dark slate in Dark mode — never a fake
  cover.
- How far through the track it is, and how much is left.
- The volume, and the source, when the player reports them.
- The player list below, with playing players first. The
  selected player is marked.

## What you can do

- **Tap Previous, Play/Pause, or Next** to control the
  selected player.
- **Drag the progress bar** to move within the track. The
  move happens when you let go. It only appears when the
  player reports a track length; live sources with no track
  length keep a reading-only bar. A player that refuses the
  move simply stays where it was on the next update.
- **Drag the volume slider** to change the volume.
- **Pick a source** from the source list, when the player
  offers sources.
- **Tap a player in the list** to select it. The controls
  above then act on that player.
- Tap the back arrow at the top left, swipe down, or swipe
  from the left edge to the right, to go back to where you
  opened it from — its face if you tapped the face, the
  Apps Drawer if you opened it there.

## Opening it

Tap the song area on the [Media face](media-face.md), or open
the Apps Drawer and tap Media. The app only appears in the
drawer once Home Assistant has a media player.
