# Glance tiles

A glance tile is a tile on a face that you can tap to open its
app. Faces keep their quick view small, and the tile is the way
into the full view.

The picture below shows a glance tile on the Weather face:
tapping anywhere on it opens the Weather app.

![Weather face, whose whole face is a glance tile that opens the Weather app, in Light mode](images/weather-face-light.png)

![Weather face, whose whole face is a glance tile that opens the Weather app, in Dark mode](images/weather-face-dark.png)

## How they work

- A glance tile always opens something that works. A tile never
  leads nowhere.
- The tile opens the app for that same thing: the Weather tile
  opens the Weather app, the Calendar tile opens the Calendar
  app, the Timer countdown opens the Timer app, and so on.
- A Safety alert tile opens the Home Assistant app instead,
  because Safety has no app of its own.
- A Doorbell alert tile opens the Cameras app, where the feeds
  live, because Doorbell has no app of its own.

## Faces with glance tiles

Timer, Weather, Calendar, Home, Cameras, Media, Reminders,
Doorbell, and Photos have a tile that opens their app. The
Alarms tile opens its app when an alarm is due; when no alarm
is due, there is nothing to tap. Each face's own page says
what its tile opens.
