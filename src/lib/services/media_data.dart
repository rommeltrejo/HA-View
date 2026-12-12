import 'dart:convert';
import 'app_log.dart';

/// Media player normalization, mirroring the modular/timer data
/// modules. Pure functions, unit-testable. No data is synthesized:
/// a player shows only what Home Assistant actually reports.
///
/// In HA, casting and music are the same domain: a Chromecast,
/// Google Home, Spotify, Sonos, or TV player all surface as
/// media_player.* with the same attributes, so one list covers
/// both. Lyrics/transcripts are not available from HA and are
/// never shown.

bool _isNumber(dynamic value) => value is num && value.isFinite;

double? _asDouble(dynamic value) =>
    _isNumber(value) ? (value as num).toDouble() : null;

String _asString(dynamic value) => value is String ? value : '';

bool _validEntityId(String id) =>
    RegExp(r'^media_player\.[a-z0-9_]+$').hasMatch(id);

class MediaPlayerEntity {
  const MediaPlayerEntity({
    required this.entityId,
    required this.name,
    required this.state,
    this.mediaTitle,
    this.mediaArtist,
    this.mediaAlbumName,
    this.mediaImageUrl,
    this.mediaPosition,
    this.mediaDuration,
    this.volumeLevel,
    this.isVolumeMuted,
    this.source,
    required this.sourceList,
  });

  final String entityId;
  final String name;
  final String state;
  final String? mediaTitle;
  final String? mediaArtist;
  final String? mediaAlbumName;
  final String? mediaImageUrl;
  final double? mediaPosition;
  final double? mediaDuration;
  final double? volumeLevel;
  final bool? isVolumeMuted;
  final String? source;
  final List<String> sourceList;

  bool get isPlaying => state == 'playing';
  bool get isPaused => state == 'paused';
  bool get isIdleOrOff => state == 'idle' || state == 'off';

  /// Display title: media title first, then player name, never empty.
  String get displayTitle {
    final title = (mediaTitle ?? '').trim();
    return title.isEmpty ? name : title;
  }

  String get displaySubtitle {
    final parts = [
      (mediaArtist ?? '').trim(),
      (mediaAlbumName ?? '').trim(),
    ].where((part) => part.isNotEmpty).toList();
    return parts.join(' · ');
  }

  double? get progressFraction {
    if (mediaPosition == null ||
        mediaDuration == null ||
        mediaDuration! <= 0) {
      return null;
    }
    return (mediaPosition! / mediaDuration!).clamp(0.0, 1.0);
  }

  MediaPlayerEntity copyWith({
    String? state,
    double? volumeLevel,
    String? source,
    double? mediaPosition,
  }) =>
      MediaPlayerEntity(
        entityId: entityId,
        name: name,
        state: state ?? this.state,
        mediaTitle: mediaTitle,
        mediaArtist: mediaArtist,
        mediaAlbumName: mediaAlbumName,
        mediaImageUrl: mediaImageUrl,
        mediaPosition: mediaPosition ?? this.mediaPosition,
        mediaDuration: mediaDuration,
        volumeLevel: volumeLevel ?? this.volumeLevel,
        isVolumeMuted: isVolumeMuted,
        source: source ?? this.source,
        sourceList: sourceList,
      );
}

/// One validated control action, handed to the HA face WebView.
/// [volume] is used only for volume_set, [source] only for
/// select_source; both are validated before a service call.
class MediaControl {
  const MediaControl({
    required this.service,
    required this.entityId,
    this.volume,
    this.source,
    this.seekPosition,
  });

  final String service;
  final String entityId;
  final double? volume;
  final String? source;

  /// Seconds for media_seek only, clamped to the track
  /// duration by [seekControl].
  final double? seekPosition;
}

MediaPlayerEntity? normalizeMediaPlayer(dynamic raw) {
  if (raw is! Map) return null;
  final entityId = _asString(raw['entity_id']);
  if (!_validEntityId(entityId)) return null;
  final state = _asString(raw['state']);
  if (state.isEmpty) return null;
  final attrs = raw['attributes'];
  if (attrs is! Map) return null;
  final name = _asString(attrs['friendly_name']);
  final image = _asString(attrs['media_image_url']);
  final picture = _asString(attrs['entity_picture']);
  final sourceListRaw = attrs['source_list'];
  final sourceList = sourceListRaw is List
      ? sourceListRaw.whereType<String>().toList()
      : const <String>[];
  return MediaPlayerEntity(
    entityId: entityId,
    name: name.isEmpty ? entityId : name,
    state: state,
    mediaTitle: _asString(attrs['media_title']).isEmpty
        ? null
        : _asString(attrs['media_title']),
    mediaArtist: _asString(attrs['media_artist']).isEmpty
        ? null
        : _asString(attrs['media_artist']),
    mediaAlbumName: _asString(attrs['media_album_name']).isEmpty
        ? null
        : _asString(attrs['media_album_name']),
    mediaImageUrl: image.isEmpty
        ? (picture.isEmpty ? null : picture)
        : image,
    mediaPosition: _asDouble(attrs['media_position']),
    mediaDuration: _asDouble(attrs['media_duration']),
    volumeLevel: _asDouble(attrs['volume_level']),
    isVolumeMuted: attrs['is_volume_muted'] is bool
        ? attrs['is_volume_muted'] as bool
        : null,
    source: _asString(attrs['source']).isEmpty
        ? null
        : _asString(attrs['source']),
    sourceList: sourceList,
  );
}

List<MediaPlayerEntity> parseMediaStates(dynamic result) {
  if (result is! String || result.isEmpty) return [];
  try {
    final decoded = jsonDecode(result);
    if (decoded is! List) return [];
    final players = decoded
      .map(normalizeMediaPlayer)
      .whereType<MediaPlayerEntity>()
      .toList();
    players.sort((a, b) => a.entityId.compareTo(b.entityId));
    return players;
  } catch (e) {
    AppLog.warn('media', 'media states parse failed', e);
    return [];
  }
}

/// Players that are actually playing first, then paused, then the
/// rest, each group sorted by entity id. The face's list follows
/// this order; the selected player is the first playing player
/// unless the user picked another.
List<MediaPlayerEntity> orderPlayers(List<MediaPlayerEntity> players) {
  int rank(MediaPlayerEntity player) {
    if (player.isPlaying) return 0;
    if (player.isPaused) return 1;
    return 2;
  }

  final ordered = List.of(players);
  ordered.sort((a, b) {
    final byRank = rank(a).compareTo(rank(b));
    return byRank != 0 ? byRank : a.entityId.compareTo(b.entityId);
  });
  return ordered;
}

MediaControl? playPauseControl(MediaPlayerEntity player) {
  if (player.isPlaying) {
    return MediaControl(service: 'media_pause', entityId: player.entityId);
  }
  if (player.isPaused || player.isIdleOrOff) {
    return MediaControl(service: 'media_play', entityId: player.entityId);
  }
  return null;
}

MediaControl nextControl(MediaPlayerEntity player) =>
    MediaControl(service: 'media_next_track', entityId: player.entityId);

MediaControl previousControl(MediaPlayerEntity player) =>
    MediaControl(
      service: 'media_previous_track',
      entityId: player.entityId,
    );

MediaControl? volumeControl(MediaPlayerEntity player, double volume) {
  final clamped = volume.clamp(0.0, 1.0);
  return MediaControl(
    service: 'volume_set',
    entityId: player.entityId,
    volume: clamped,
  );
}

MediaControl? sourceControl(MediaPlayerEntity player, String source) {
  if (!player.sourceList.contains(source)) return null;
  return MediaControl(
    service: 'select_source',
    entityId: player.entityId,
    source: source,
  );
}

/// Seek: media_player.media_seek with
/// seek_position in seconds. Returns null when the player
/// reports no duration (live streams and players without a
/// track cannot be seeked, so the UI hides the slider for
/// them instead of sending a meaningless seek). The position
/// is clamped to the track, so dragging past the end seeks
/// to the end rather than failing.
MediaControl? seekControl(MediaPlayerEntity player, double seconds) {
  final duration = player.mediaDuration;
  if (duration == null || duration <= 0) return null;
  return MediaControl(
    service: 'media_seek',
    entityId: player.entityId,
    seekPosition: seconds.clamp(0.0, duration),
  );
}
