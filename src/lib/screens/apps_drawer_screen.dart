import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/clock_format.dart';
import '../services/home_camera_controller.dart';
import '../services/photos_data.dart';
import '../widgets/app_back_gestures.dart';

import 'apps_drawer_data.dart';

export 'apps_drawer_data.dart';

part 'apps_drawer_widgets.dart';

class AppsDrawerScreen extends StatefulWidget {
  const AppsDrawerScreen({
    super.key,
    required this.onOpenHa,
    required this.onOpenSettings,
    required this.onBackToHome,
    this.apps = const [],
    this.backgroundId,
    this.backgroundModeId,
    this.builtInImageId,
    this.cameraController,
    this.gridColumns = 5,
  });

  final void Function() onOpenHa;
  final void Function() onOpenSettings;
  final void Function() onBackToHome;

  /// Persisted pastel id from Settings
  /// (`appsDrawerBackgroundColor`); null means the default
  /// (mint), so the screenshot harness and older callers keep
  /// working without a settings read.
  final String? backgroundId;

  /// Roadmap 5: persisted background mode id from Settings
  /// (`appsDrawerBackgroundMode`); null means the default
  /// (Color), so the drawer keeps its pastel until the user
  /// picks Built-in images or Album.
  final String? backgroundModeId;

  /// Roadmap 5: picked built-in image id from Settings
  /// (`appsDrawerBuiltInImage`); null means the default
  /// (gradient7). Only read when the mode is Built-in.
  final String? builtInImageId;

  /// Roadmap 5: the shared camera controller (the Photos face
  /// uses the same one). Only read when the mode is Album: the
  /// first photo-feed camera's thumbnail is the background.
  /// Null means no Album photo is available, so Album falls
  /// back to the pastel.
  final HomeCameraController? cameraController;

  /// Drawer grid width, from Settings (`appsDrawerGridColumns`).
  /// Default 5: HA supports wider screens than Apple's 4-column
  /// launcher, so the wider grid is the default and 4 columns
  /// is the Apple-like option in Settings. Only 4 or 5 is
  /// honoured; anything else falls back to 5.
  final int gridColumns;

  /// Face + App pair entries, in drawer order. Empty keeps
  /// the basic drawer (HA + Settings only).
  final List<AppDrawerEntry> apps;

  @override
  State<AppsDrawerScreen> createState() => _AppsDrawerScreenState();
}

class _AppsDrawerScreenState extends State<AppsDrawerScreen> {
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  void initState() {
    super.initState();
    // 30 seconds: the header time stays current while the
    // drawer is open, without a per-second rebuild.
    _clockTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() => _now = DateTime.now()),
    );
    // Roadmap 5: Album mode reads the shared camera
    // controller, like the Photos face. The listener rebuilds
    // the drawer when the thumbnail arrives (crossfade in);
    // snapshotsEnabled starts the HA snapshot fetches while
    // the drawer is open and stops them when it closes.
    widget.cameraController?.addListener(_onCamerasChanged);
    if (_isAlbumMode) {
      widget.cameraController?.snapshotsEnabled = true;
    }
  }

  @override
  void dispose() {
    // Remove the listener FIRST: clearing snapshotsEnabled
    // notifies listeners, and notifying this (unmounting) state
    // would call setState on a defunct element. Same order as
    // the Photos face.
    widget.cameraController?.removeListener(_onCamerasChanged);
    if (_isAlbumMode) {
      widget.cameraController?.snapshotsEnabled = false;
    }
    _clockTimer?.cancel();
    super.dispose();
  }

  void _onCamerasChanged() {
    if (mounted) setState(() {});
  }

  bool get _isAlbumMode =>
      DrawerBackgroundMode.fromId(widget.backgroundModeId) ==
      DrawerBackgroundMode.album;

  /// The Album photo, when the mode is Album and the first
  /// photo-feed camera already has a thumbnail. Null in every
  /// other case — Album without a photo falls back to the
  /// pastel, it never shows a broken image.
  Uint8List? get _albumPhoto {
    final controller = widget.cameraController;
    if (!_isAlbumMode || controller == null) return null;
    final camera = photoCamera(controller.cameras);
    if (camera == null) return null;
    return controller.thumbnailFor(camera.entityId);
  }

  String _dateLine(DateTime now) {
    return '${_weekdays[now.weekday - 1].toUpperCase()}, '
        '${_months[now.month - 1].toUpperCase()} ${now.day}';
  }

  @override
  Widget build(BuildContext context) {
    final entries = <_DrawerItem>[
      _DrawerItem(
        key: const ValueKey('app-ha'),
        id: 'ha',
        icon: Icons.home,
        label: 'Home Assistant',
        onTap: widget.onOpenHa,
      ),
      _DrawerItem(
        key: const ValueKey('app-settings'),
        id: 'settings',
        icon: Icons.settings,
        label: 'Settings',
        onTap: widget.onOpenSettings,
      ),
      for (final app in widget.apps)
        _DrawerItem(
          key: ValueKey('app-${app.id}'),
          id: app.id,
          icon: app.icon,
          label: app.label,
          onTap: app.onTap,
        ),
    ];
    final background = AppsDrawerBackground.fromId(widget.backgroundId);
    final mode =
        DrawerBackgroundMode.fromId(widget.backgroundModeId);
    final albumPhoto = _albumPhoto;
    // Roadmap 5: a photo background is showing exactly when
    // the mode is Built-in, or Album with a thumbnail in hand.
    // Album without a photo falls back to the pastel, so the
    // drawer never shows a broken image or an empty frame.
    final hasPhoto = mode == DrawerBackgroundMode.builtin ||
        (mode == DrawerBackgroundMode.album && albumPhoto != null);
    // Roadmap 6: header text follows the palette — dark slate on
    // the light pastels, near-white on the darkened counterparts.
    // Roadmap 5: over a photo the text is white in both modes —
    // the photo is content, not chrome — and a real scrim (not
    // a text shadow) keeps it readable on any photo.
    final palette = AppPalette.ofContext(context);
    final textColor = hasPhoto ? Colors.white : palette.text;
    return AppBackGestures(
      onBack: widget.onBackToHome,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Background layer, crossfaded (300ms) whenever the
          // layer changes: mode switch, built-in pick, or the
          // Album thumbnail arriving. The photo is fetched once
          // and kept — the drawer never re-fetches on open, so
          // the background never flashes or pops.
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _BackgroundLayer(
              key: ValueKey(
                '${mode.id}-${widget.builtInImageId}-'
                '${palette.brightness}-${albumPhoto != null}',
              ),
              background: background,
              mode: mode,
              builtInImageId: widget.builtInImageId,
              albumPhoto: albumPhoto,
              brightness: palette.brightness,
            ),
          ),
          // Scrim over photo backgrounds only: a designed
          // top-to-bottom gradient, stronger where the header
          // sits, so white header and label text reads on any
          // photo. The tiles are solid opaque squircles, so the
          // photo never bleeds through them — it stays behind
          // the grid.
          if (hasPhoto)
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.fromRGBO(0, 0, 0, 0.45),
                    Color.fromRGBO(0, 0, 0, 0.18),
                    Color.fromRGBO(0, 0, 0, 0.32),
                  ],
                  stops: [0.0, 0.5, 1.0],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _dateLine(_now),
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.75),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                // Roadmap 2: the photo's header is date + time, not
                // an 'Apps' title — the time is large, like the photo.
                Text(
                  '${formatTime12h(_now)} ${formatPeriod(_now)}',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 40,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 32),
                for (var i = 0;
                    i < entries.length;
                    i += (widget.gridColumns == 4 ? 4 : 5)) ...[
                  if (i > 0) const SizedBox(height: 28),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var j = 0;
                          j < (widget.gridColumns == 4 ? 4 : 5);
                          j++)
                        Expanded(
                          child: i + j < entries.length
                              ? _AppIcon(
                                  key: entries[i + j].key,
                                  icon: entries[i + j].icon,
                                  label: entries[i + j].label,
                                  color:
                                      _iconColor(entries[i + j].id),
                                  onTap: entries[i + j].onTap,
                                  labelColor: textColor,
                                )
                              : const SizedBox.shrink(),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Roadmap 5: the drawer background layer. Color is the pastel
/// gradient (light pastels or the darkened counterparts, per
/// Roadmap 6). Built-in is the picked bundled image, full-bleed.
/// Album is the photo-feed thumbnail, full-bleed, or the pastel
/// when there is no thumbnail yet.
