import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/live_activities_face.dart';
import 'package:ha_view/services/calendar_data.dart';
import 'package:ha_view/services/home_camera_data.dart';
import 'package:ha_view/services/media_data.dart';
import 'package:ha_view/services/photos_data.dart';
import 'package:ha_view/services/timer_data.dart';

TimerEntity timer(
  String id,
  String state, {
  double? remaining,
  int? finishesAtMs,
}) =>
    TimerEntity(
      entityId: id,
      name: id,
      state: state,
      durationSeconds: 600,
      remainingSeconds: remaining,
      finishesAtMs: finishesAtMs,
    );

MediaPlayerEntity player(String id, String state) => MediaPlayerEntity(
      entityId: id,
      name: id,
      state: state,
      sourceList: const [],
    );

CalendarEvent event(
  String id,
  DateTime start,
  DateTime end,
) =>
    CalendarEvent(
      id: id,
      calendarEntity: 'calendar.main',
      summary: id,
      start: start,
      end: end,
      allDay: false,
      location: '',
    );

CameraEntity camera(String id, String name) => CameraEntity(
      entityId: id,
      name: name,
      state: 'streaming',
      stateLabel: 'Streaming',
      entityPicture: null,
    );

void main() {
  group('isPhotoCamera', () {
    test('matches every term in the entity id', () {
      expect(isPhotoCamera('camera.album_slideshow', 'Slideshow'), isTrue);
      expect(isPhotoCamera('camera.immich_picture', 'Pictures'), isTrue);
      expect(isPhotoCamera('camera.family_album', 'Family'), isTrue);
      expect(isPhotoCamera('camera.photo_frame', 'Frame'), isTrue);
      expect(isPhotoCamera('camera.synology_photos', 'NAS'), isTrue);
    });

    test('matches every term in the name alone', () {
      expect(isPhotoCamera('camera.feed_a', 'Album Slideshow'), isTrue);
      expect(isPhotoCamera('camera.feed_b', 'Immich'), isTrue);
      expect(isPhotoCamera('camera.feed_c', 'Family album'), isTrue);
      expect(isPhotoCamera('camera.feed_d', 'Photo frame'), isTrue);
      expect(isPhotoCamera('camera.feed_e', 'Synology album'), isTrue);
    });

    test('matching is case-insensitive', () {
      expect(isPhotoCamera('camera.ALBUM_SLIDESHOW', 'FEED'), isTrue);
      expect(isPhotoCamera('camera.feed', 'IMMICH PICTURE'), isTrue);
      expect(isPhotoCamera('camera.Synology', 'Feed'), isTrue);
      expect(isPhotoCamera('camera.feed', 'PhOtO'), isTrue);
    });

    test('rejects non-matching cameras', () {
      expect(isPhotoCamera('camera.front_door', 'Front Door'), isFalse);
      expect(isPhotoCamera('camera.driveway', 'Driveway'), isFalse);
      expect(isPhotoCamera('camera.baby_room', 'Nursery'), isFalse);
      expect(isPhotoCamera('', ''), isFalse);
    });
  });

  group('photoCamera', () {
    test('picks the first matching camera in list order', () {
      final cameras = [
        camera('camera.front_door', 'Front Door'),
        camera('camera.album_slideshow', 'Slideshow'),
        camera('camera.immich_feed', 'Immich'),
      ];
      expect(
        photoCamera(cameras)?.entityId,
        'camera.album_slideshow',
      );
    });

    test('returns null when nothing matches', () {
      expect(
        photoCamera([camera('camera.front_door', 'Front Door')]),
        isNull,
      );
      expect(photoCamera([]), isNull);
    });
  });

  group('liveTimer', () {
    test('prefers active over paused, paused over idle', () {
      expect(
        liveTimer([
          timer('timer.idle', 'idle'),
          timer('timer.paused', 'paused', remaining: 120),
          timer('timer.active', 'active', finishesAtMs: 9999999999999),
        ])?.entityId,
        'timer.active',
      );
      expect(
        liveTimer([
          timer('timer.idle', 'idle'),
          timer('timer.paused', 'paused', remaining: 120),
        ])?.entityId,
        'timer.paused',
      );
    });

    test('returns null for idle-only or empty lists', () {
      expect(liveTimer([timer('timer.idle', 'idle')]), isNull);
      expect(liveTimer([]), isNull);
    });
  });

  group('nowPlayingMedia', () {
    test('returns the playing player, ignores paused and idle', () {
      expect(
        nowPlayingMedia([
          player('media_player.tv', 'idle'),
          player('media_player.speaker', 'paused'),
          player('media_player.phone', 'playing'),
        ])?.entityId,
        'media_player.phone',
      );
    });

    test('returns null when nothing is playing', () {
      expect(
        nowPlayingMedia([
          player('media_player.tv', 'idle'),
          player('media_player.speaker', 'paused'),
        ]),
        isNull,
      );
      expect(nowPlayingMedia([]), isNull);
    });
  });

  group('nextUpcomingEvent', () {
    test('returns the earliest event ending after now', () {
      final now = DateTime(2026, 10, 29, 12, 0);
      expect(
        nextUpcomingEvent([
          event(
            'later',
            DateTime(2026, 10, 29, 15, 0),
            DateTime(2026, 10, 29, 16, 0),
          ),
          event(
            'ended',
            DateTime(2026, 10, 29, 9, 0),
            DateTime(2026, 10, 29, 10, 0),
          ),
          event(
            'next',
            DateTime(2026, 10, 29, 13, 0),
            DateTime(2026, 10, 29, 14, 0),
          ),
        ], now)?.id,
        'next',
      );
    });

    test('returns null when all events have ended', () {
      final now = DateTime(2026, 10, 29, 12, 0);
      expect(
        nextUpcomingEvent([
          event(
            'ended',
            DateTime(2026, 10, 29, 9, 0),
            DateTime(2026, 10, 29, 10, 0),
          ),
        ], now),
        isNull,
      );
      expect(nextUpcomingEvent([], now), isNull);
    });
  });

  group('hasLiveActivities', () {
    test('true when any section has content, false otherwise', () {
      expect(
        hasLiveActivities(
          timer: timer('timer.x', 'active', finishesAtMs: 9999999999999),
          player: null,
          event: null,
        ),
        isTrue,
      );
      expect(
        hasLiveActivities(
          timer: null,
          player: player('media_player.x', 'playing'),
          event: null,
        ),
        isTrue,
      );
      expect(
        hasLiveActivities(timer: null, player: null, event: null),
        isFalse,
      );
    });
  });
}
