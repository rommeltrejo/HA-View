import 'package:flutter/material.dart';

import 'media_data.dart';

/// Holds the latest media_player snapshot from the HA face
/// WebView, and the control callback the HA face wires to the
/// WebView. Notifies listeners (the Media face and the
/// availability gating) on every snapshot.
///
/// Control is user-initiated only. Optimistic feedback: the
/// local snapshot is updated immediately, and the next poll
/// reconciles it — mirroring the modular controller.
class MediaController extends ChangeNotifier {
  /// Called when the user taps a media control. The HA face
  /// implements it by evaluating the media control JS.
  void Function(MediaControl control)? onControl;

  List<MediaPlayerEntity> _players = [];
  String? _selectedId;

  List<MediaPlayerEntity> get players => orderPlayers(_players);
  bool get available => _players.isNotEmpty;

  List<MediaPlayerEntity> get playing =>
      players.where((player) => player.isPlaying).toList();

  /// The last player the user chose, in memory only: [_selectedId]
  /// is never written to storage, so a fresh controller (a restart)
  /// starts with no last choice and falls back to the first ordered
  /// player. The face's player-name tap cycles this choice among
  /// the currently playing players only.
  String? get lastChosenId => _selectedId;

  MediaPlayerEntity? get selected {
    final ordered = players;
    if (ordered.isEmpty) return null;
    if (_selectedId != null) {
      for (final player in ordered) {
        if (player.entityId == _selectedId) return player;
      }
    }
    return ordered.first;
  }

  void setPlayers(List<MediaPlayerEntity> next) {
    _players = List.of(next);
    // A selected player that disappeared falls back to the
    // first ordered player; a user pick otherwise survives polls.
    if (_selectedId != null &&
        !_players.any((player) => player.entityId == _selectedId)) {
      _selectedId = null;
    }
    notifyListeners();
  }

  void selectPlayer(String entityId) {
    if (!_players.any((player) => player.entityId == entityId)) return;
    _selectedId = entityId;
    notifyListeners();
  }

  /// Face switcher: move the last-chosen player to the
  /// next currently playing player, wrapping to the first. The
  /// cycle advances from the player the face actually shows —
  /// the last choice when it is playing, otherwise the first
  /// playing player — so the first tap from the displayed
  /// player always moves on, instead of re-selecting it. A
  /// no-op when nothing is playing. Idle/paused players are
  /// never cycled to — the face shows a single now-playing
  /// player.
  void cyclePlayingPlayer() {
    final playingPlayers = playing;
    if (playingPlayers.isEmpty) return;
    final current = selected;
    final displayed = current != null && current.isPlaying
        ? current
        : playingPlayers.first;
    final currentIndex = playingPlayers.indexWhere(
      (player) => player.entityId == displayed.entityId,
    );
    final nextIndex = (currentIndex + 1) % playingPlayers.length;
    _selectedId = playingPlayers[nextIndex].entityId;
    notifyListeners();
  }

  void _updateSelected(MediaPlayerEntity next) {
    _players = _players
      .map((player) => player.entityId == next.entityId ? next : player)
      .toList();
    notifyListeners();
  }

  void playPause() {
    final player = selected;
    final control = player == null ? null : playPauseControl(player);
    if (player == null || control == null) return;
    _updateSelected(
      player.copyWith(state: player.isPlaying ? 'paused' : 'playing'),
    );
    onControl?.call(control);
  }

  void next() {
    final player = selected;
    if (player == null) return;
    onControl?.call(nextControl(player));
  }

  void previous() {
    final player = selected;
    if (player == null) return;
    onControl?.call(previousControl(player));
  }

  void setVolume(double volume) {
    final player = selected;
    final control = player == null ? null : volumeControl(player, volume);
    if (player == null || control == null) return;
    _updateSelected(player.copyWith(volumeLevel: volume.clamp(0.0, 1.0)));
    onControl?.call(control);
  }

  void selectSource(String source) {
    final player = selected;
    final control = player == null ? null : sourceControl(player, source);
    if (player == null || control == null) return;
    _updateSelected(player.copyWith(source: source));
    onControl?.call(control);
  }

  /// Seek the selected player to [seconds].
  /// Optimistic like volume: the local position updates
  /// immediately and the next poll reconciles it. A player
  /// that reports no duration is a no-op (the UI hides the
  /// slider for it). Some players reject media_seek even
  /// with a duration (live sources, certain cast targets);
  /// for those the poll simply restores the real position —
  /// the seek is best-effort, never a crash or a stuck bar.
  void seekTo(double seconds) {
    final player = selected;
    final control = player == null ? null : seekControl(player, seconds);
    if (player == null || control == null) return;
    _updateSelected(
      player.copyWith(mediaPosition: control.seekPosition),
    );
    onControl?.call(control);
  }
}
