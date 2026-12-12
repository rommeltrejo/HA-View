import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/media_controller.dart';
import '../widgets/app_back_gestures.dart';
import '../widgets/complication_tile.dart';
import '../widgets/homeview_glass.dart';

String _formatDuration(double? seconds) {
  if (seconds == null || seconds.isNaN || seconds < 0) return '0:00';
  final total = seconds.round();
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final secs = total % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
  return '$minutes:${secs.toString().padLeft(2, '0')}';
}

/// Default when no album art exists (2026-10-31):
/// Apple has no fancy fallback — just a generic music-note
/// placeholder — so HA View keeps the note, but on a soft
/// blue-grey slate gradient like the less busy sky section
/// of the HomeView photo, instead of a flat black/grey box.
/// The gradient is fixed and neutral, never a fake cover,
/// and it is also the background when there is no art.
/// Roadmap 6: the gradient follows the palette — a light
/// soft blue-grey in light mode, the darker slate in dark mode.
LinearGradient _artGradient(AppPalette palette) {
  if (palette.brightness == Brightness.dark) {
    return const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF6B8CAE), Color(0xFF3A4A5E), Color(0xFF232E3D)],
    );
  }
  return const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFD6E0EA), Color(0xFFA9BCCB), Color(0xFF7E93A8)],
  );
}

/// Apple-style background: when art exists, the same art,
/// enlarged, blurred, and darkened — cropped to its top
/// (the less busy section, like the photo's sky) — behind
/// the square art and the frosted controls. When there is
/// no art, the default gradient above, full-bleed.
/// Roadmap 6: the art itself is content and never changes,
/// but the tint over it follows the mode — a dark tint in
/// dark mode, a light tint in light mode — so the palette
/// text on top stays readable in both modes.
Widget _mediaBackground(String imageUrl, AppPalette palette) {
  if (imageUrl.isEmpty) {
    return Container(
      decoration: BoxDecoration(gradient: _artGradient(palette)),
    );
  }
  return Stack(
    fit: StackFit.expand,
    children: [
      Image.network(
        imageUrl,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        errorBuilder: (_, _, _) => Container(
          decoration: BoxDecoration(gradient: _artGradient(palette)),
        ),
      ),
      BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          color: palette.brightness == Brightness.dark
              ? Colors.black.withValues(alpha: 0.45)
              : Colors.white.withValues(alpha: 0.60),
        ),
      ),
    ],
  );
}

String _resolveImage(String? url, String? haUrl) {
  if (url == null || url.isEmpty) return '';
  if (url.startsWith('http://') || url.startsWith('https://')) {
    return url;
  }
  if (haUrl == null || haUrl.isEmpty) return '';
  final base = haUrl.endsWith('/')
      ? haUrl.substring(0, haUrl.length - 1)
      : haUrl;
  return url.startsWith('/') ? '$base$url' : '$base/$url';
}

class MediaView extends StatefulWidget {
  const MediaView({
    super.key,
    required this.controller,
    this.haUrl,
    this.onBack,
  });

  final MediaController controller;
  final String? haUrl;

  /// Back to the Apps Drawer. Null hides the back button.
  final VoidCallback? onBack;

  @override
  State<MediaView> createState() => _MediaViewState();
}

class _MediaViewState extends State<MediaView> {
  Timer? _ticker;
  String _positionKey = '';
  double? _displayPosition;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final player = widget.controller.selected;
      if (player == null || !player.isPlaying) return;
      if (_displayPosition == null) return;
      setState(() {
        final duration = player.mediaDuration;
        _displayPosition = duration == null
            ? _displayPosition! + 1
            : math.min(_displayPosition! + 1, duration);
      });
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final players = widget.controller.players;
    final selected = widget.controller.selected;
    if (players.isEmpty || selected == null) {
      final empty = Container(
        color: palette.ground,
        child: Center(
          child: Text(
            'No media players found',
            style: TextStyle(color: palette.text, fontSize: 20),
          ),
        ),
      );
      if (widget.onBack == null) return empty;
      return Stack(
        children: [
          empty,
          Positioned(
            top: 16,
            left: 16,
            child: AppBackButton(onBack: widget.onBack!, color: palette.text),
          ),
        ],
      );
    }
    // Reset the locally ticking position whenever the selected
    // player or its reported position changes (a new poll).
    final key =
        '${selected.entityId}|${selected.mediaPosition}|${selected.state}';
    if (key != _positionKey) {
      _positionKey = key;
      _displayPosition = selected.mediaPosition;
    }
    final size = MediaQuery.sizeOf(context);
    final vmin = math.min(size.width, size.height);
    final pad = vmin * 0.04;
    final position = _displayPosition ?? selected.mediaPosition;
    final fraction =
        selected.mediaDuration == null ||
            selected.mediaDuration! <= 0 ||
            position == null
        ? null
        : (position / selected.mediaDuration!).clamp(0.0, 1.0);
    final imageUrl = _resolveImage(selected.mediaImageUrl, widget.haUrl);

    // Roadmap 2 (HomeView Music app photo): the now-playing
    // block is a centred column — a large square art tile on
    // top, title and artist centred below it — not the old
    // side-by-side glass card. Apple style: the background
    // is the same art, enlarged, blurred, darkened, cropped
    // to its top (less busy) section; with no art, the
    // default gradient + music note above, never a fake
    // cover. The photo's top-right lyrics/airplay icons are
    // NOT added: HA provides no lyrics, and a dead icon would
    // be a broken promise. The player list below stays: the
    // photo shows one player, but this app must still let you
    // pick between HA's players.
    final remaining = selected.mediaDuration == null || position == null
        ? null
        : (selected.mediaDuration! - position).clamp(
            0.0,
            selected.mediaDuration!,
          );
    // Photo-sized art square, capped so it never dominates a
    // tall screen either; the app scrolls, so this size is
    // kept instead of shrinking to fit beside the list.
    final artSize = math.min(vmin * 0.42, 360.0);
    return Stack(
      children: [
        Positioned.fill(child: _mediaBackground(imageUrl, palette)),
        Container(
          padding: EdgeInsets.all(pad),
          // The whole app scrolls: art + progress + transport fill
          // the first screen like the photo, and the player list
          // below scrolls into view. A short viewport therefore
          // never overflows, and no inner scroll view is needed.
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Roadmap 2 (photo): a large centred art square with
                // title/artist below it. The whole app scrolls (see
                // below), so the art keeps this size on a short
                // screen instead of shrinking to fit beside the list.
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: artSize,
                        height: artSize,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: imageUrl.isEmpty
                              ? Container(
                                  decoration: BoxDecoration(
                                    gradient: _artGradient(palette),
                                  ),
                                  child: Icon(
                                    Icons.music_note,
                                    color: palette.text,
                                    size: 80,
                                  ),
                                )
                              : Image.network(
                                  imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    decoration: BoxDecoration(
                                      gradient: _artGradient(palette),
                                    ),
                                    child: Icon(
                                      Icons.music_note,
                                      color: palette.text,
                                      size: 80,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        selected.name,
                        style: TextStyle(
                          color: palette.secondary,
                          fontSize: 16,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        selected.displayTitle,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 32,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (selected.displaySubtitle.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          selected.displaySubtitle,
                          style: TextStyle(
                            color: palette.secondary,
                            fontSize: 18,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        selected.state,
                        style: TextStyle(
                          color: palette.secondary,
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Progress, like the photo: elapsed on the left,
                // remaining (negative) on the right, slider between.
                // HomeView restyle: the seek slider
                // is a prominent glass control of its own.
                if (selected.mediaDuration != null) ...[
                  HomeViewGlass(
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _formatDuration(position),
                              style: TextStyle(color: palette.secondary),
                            ),
                            Text(
                              remaining == null
                                  ? _formatDuration(selected.mediaDuration)
                                  : '-${_formatDuration(remaining)}',
                              style: TextStyle(color: palette.secondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        // The progress bar is seekable
                        // (media_player.media_seek) when a duration is
                        // known. Dragging moves the local position; the
                        // seek fires on release, so a drag does not spam
                        // service calls. No duration (live sources) keeps
                        // the old read-only bar, never a dead slider.
                        if (fraction != null)
                          Slider(
                            value: fraction,
                            activeColor: palette.primary,
                            inactiveColor: palette.text.withValues(alpha: 0.24),
                            onChanged: (value) {
                              final duration = selected.mediaDuration;
                              if (duration != null) {
                                setState(
                                  () => _displayPosition = value * duration,
                                );
                              }
                            },
                            onChangeEnd: (value) {
                              final duration = selected.mediaDuration;
                              if (duration != null) {
                                widget.controller.seekTo(value * duration);
                              }
                            },
                          )
                        else
                          LinearProgressIndicator(
                            value: fraction,
                            backgroundColor: palette.text.withValues(
                              alpha: 0.24,
                            ),
                            color: palette.primary,
                            minHeight: 4,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                // HomeView restyle: transport and
                // volume in one glass control card, centered
                // transport controls, unchanged handlers.
                HomeViewGlass(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.skip_previous, size: 36),
                            color: palette.text,
                            onPressed: widget.controller.previous,
                            tooltip: 'Previous',
                          ),
                          const SizedBox(width: 24),
                          IconButton(
                            icon: Icon(
                              selected.isPlaying
                                  ? Icons.pause_circle
                                  : Icons.play_circle,
                              size: 64,
                            ),
                            color: palette.text,
                            onPressed: widget.controller.playPause,
                            tooltip: selected.isPlaying ? 'Pause' : 'Play',
                          ),
                          const SizedBox(width: 24),
                          IconButton(
                            icon: const Icon(Icons.skip_next, size: 36),
                            color: palette.text,
                            onPressed: widget.controller.next,
                            tooltip: 'Next',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.volume_down, color: palette.secondary),
                          Expanded(
                            child: Slider(
                              value: (selected.volumeLevel ?? 0).clamp(
                                0.0,
                                1.0,
                              ),
                              activeColor: palette.primary,
                              inactiveColor: palette.text.withValues(
                                alpha: 0.24,
                              ),
                              onChanged: widget.controller.setVolume,
                            ),
                          ),
                          Icon(Icons.volume_up, color: palette.secondary),
                        ],
                      ),
                      if (selected.sourceList.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        DropdownButton<String>(
                          underline: const SizedBox.shrink(),
                          value: selected.sourceList.contains(selected.source)
                              ? selected.source
                              : null,
                          hint: Text(
                            'Source',
                            style: TextStyle(color: palette.secondary),
                          ),
                          dropdownColor: palette.surface,
                          style: TextStyle(color: palette.text),
                          items: selected.sourceList
                            .map(
                                (source) => DropdownMenuItem(
                                  value: source,
                                  child: Text(source),
                                ),
                              )
                            .toList(),
                          onChanged: (source) {
                            if (source != null) {
                              widget.controller.selectSource(source);
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Player list: playing first, tap to select, each
                // player as a glass tile with playing state clear
                // (play/pause icon + check on the selected player).
                // A plain Column, not a lazy ListView: a short
                // viewport must not drop players below the fold
                // from the tree (the old ListView did exactly that
                // once the rows became glass tiles). The outer
                // SingleChildScrollView scrolls it into view.
                Column(
                  children: players
                    .map(
                        (player) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () =>
                                widget.controller.selectPlayer(player.entityId),
                            child: HomeViewGlassRow(
                              child: Row(
                                children: [
                                  Icon(
                                    player.isPlaying
                                        ? Icons.play_arrow
                                        : player.isPaused
                                        ? Icons.pause
                                        : Icons.music_note,
                                    color: palette.secondary,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          player.name,
                                          style: TextStyle(
                                            color: palette.text,
                                            fontSize: 18,
                                          ),
                                        ),
                                        if (player.displayTitle != player.name)
                                          Text(
                                            player.displayTitle,
                                            style: TextStyle(
                                              color: palette.secondary,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (player.entityId == selected.entityId)
                                    Icon(Icons.check, color: palette.text),
                                ],
                              ),
                            ),
                          ),
                        ),
                      )
                    .toList(),
                ),
              ],
            ),
          ),
        ),
        // Over the blurred art: the scrim form, top left.
        if (widget.onBack != null)
          Positioned(
            top: 16,
            left: 16,
            child: AppBackButton(scrim: true, onBack: widget.onBack!),
          ),
      ],
    );
  }
}

/// Media face, Glance: a single now-playing player
/// only — no player list, no controls, no volume/source. The
/// player shown is the last-chosen player when it is playing,
/// otherwise the first playing player.
///
/// - Tapping the player name cycles the last-chosen player to
///   the next playing player ([MediaController.cyclePlayingPlayer]);
///   with a single playing player the name is plain text, not a
///   button to nowhere. The last choice lives in the controller
///   in memory only and resets on restart (see the controller).
/// - Tapping the art/title opens the Media app ([MediaView]),
///   which holds the full list, controls, volume, and source.
///   With no [onOpenApp] the art/title renders plain — never a
///   dead tap.
class MediaFaceView extends StatefulWidget {
  const MediaFaceView({
    super.key,
    required this.controller,
    this.haUrl,
    this.onOpenApp,
  });

  final MediaController controller;
  final String? haUrl;
  final void Function()? onOpenApp;

  @override
  State<MediaFaceView> createState() => _MediaFaceViewState();
}

class _MediaFaceViewState extends State<MediaFaceView> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final playing = widget.controller.playing;
    if (playing.isEmpty) {
      return Container(
        color: palette.ground,
        child: Center(
          child: Text(
            'Nothing playing',
            style: TextStyle(color: palette.text, fontSize: 20),
          ),
        ),
      );
    }
    final selected = widget.controller.selected;
    final player = selected != null && selected.isPlaying
        ? selected
        : playing.first;
    final imageUrl = _resolveImage(player.mediaImageUrl, widget.haUrl);
    final onOpenApp = widget.onOpenApp;
    // HomeView restyle: the glance is a glass
    // tile with large title type. The player-name button
    // (cycle) and the art/title tap (open app) are unchanged.
    final nowPlaying = HomeViewGlass(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 120,
            height: 120,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: imageUrl.isEmpty
                  ? Container(
                      color: palette.text.withValues(alpha: 0.12),
                      child: Icon(
                        Icons.music_note,
                        color: palette.secondary,
                        size: 64,
                      ),
                    )
                  : Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: palette.text.withValues(alpha: 0.12),
                        child: Icon(
                          Icons.music_note,
                          color: palette.secondary,
                          size: 64,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.displayTitle,
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (player.displaySubtitle.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    player.displaySubtitle,
                    style: TextStyle(color: palette.secondary, fontSize: 16),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    return Container(
      color: palette.ground,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: playing.length > 1
                    ? TextButton(
                        style: TextButton.styleFrom(
                          alignment: Alignment.centerLeft,
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: widget.controller.cyclePlayingPlayer,
                        child: Text(
                          player.name,
                          style: TextStyle(
                            color: palette.secondary,
                            fontSize: 18,
                          ),
                        ),
                      )
                    : Text(
                        player.name,
                        style: TextStyle(
                          color: palette.secondary,
                          fontSize: 18,
                        ),
                      ),
              ),
              if (playing.length > 1)
                Text(
                  '${playing.indexWhere((p) => p.entityId == player.entityId) + 1} of ${playing.length} playing',
                  style: TextStyle(color: palette.secondary),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Center(
              child: onOpenApp == null
                  ? nowPlaying
                  : ComplicationTile(onTap: onOpenApp, child: nowPlaying),
            ),
          ),
        ],
      ),
    );
  }
}
