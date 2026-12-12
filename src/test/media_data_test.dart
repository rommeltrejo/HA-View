import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/media_data.dart';

void main() {
  test('normalizeMediaPlayer accepts casting and music players alike', () {
    final player = normalizeMediaPlayer({
      'entity_id': 'media_player.living_room_tv',
      'state': 'playing',
      'attributes': {
        'friendly_name': 'Living Room TV',
        'media_title': 'Show',
        'media_artist': 'Artist',
        'media_position': 30,
        'media_duration': 120,
        'volume_level': 0.5,
        'source': 'HDMI',
        'source_list': ['HDMI', 'Cast'],
      },
    });
    expect(player, isNotNull);
    expect(player!.displayTitle, 'Show');
    expect(player.displaySubtitle, 'Artist');
    expect(player.progressFraction, 0.25);
    expect(player.isPlaying, isTrue);
  });

  test('normalizeMediaPlayer rejects non-media_player entities', () {
    expect(
      normalizeMediaPlayer({'entity_id': 'light.kitchen', 'state': 'on'}),
      isNull,
    );
    expect(parseMediaStates('not json'), isEmpty);
    expect(parseMediaStates(null), isEmpty);
  });

  test('orderPlayers puts playing first, then paused', () {
    final players = parseMediaStates(
      '[{"entity_id":"media_player.b","state":"idle","attributes":{}},'
      '{"entity_id":"media_player.a","state":"playing","attributes":{}},'
      '{"entity_id":"media_player.c","state":"paused","attributes":{}}]',
    );
    expect(
      orderPlayers(players).map((p) => p.entityId).toList(),
      ['media_player.a', 'media_player.c', 'media_player.b'],
    );
  });

  test('controls: play/pause flips by state, volume and source validated', () {
    final playing = normalizeMediaPlayer({
      'entity_id': 'media_player.a',
      'state': 'playing',
      'attributes': {'source_list': ['Spotify']},
    })!;
    expect(playPauseControl(playing)!.service, 'media_pause');
    expect(volumeControl(playing, 2)!.volume, 1.0);
    expect(sourceControl(playing, 'Nope'), isNull);
    expect(sourceControl(playing, 'Spotify')!.service, 'select_source');
  });
}
