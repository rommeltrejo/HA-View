import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/home_camera_controller.dart';
import '../services/home_camera_data.dart';
import '../services/photos_data.dart';
import '../widgets/app_back_gestures.dart';
import '../widgets/complication_tile.dart';

class PhotosView extends StatefulWidget {
  const PhotosView({super.key, required this.controller, this.onOpenApp});

  final HomeCameraController controller;

  /// Destination: the Photos app. Tapping the
  /// ambient feed opens it. Null renders the feed plain —
  /// never a dead tap.
  final void Function()? onOpenApp;

  @override
  State<PhotosView> createState() => _PhotosViewState();
}

class _PhotosViewState extends State<PhotosView> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    // Visible only while this face is mounted: the HA face starts
    // snapshot fetches on this flag and stops when it clears, so
    // the thumbnail arrives like it does for the Home Camera face.
    widget.controller.snapshotsEnabled = true;
  }

  @override
  void dispose() {
    // Remove the listener FIRST: clearing snapshotsEnabled
    // notifies listeners, and notifying this (unmounting) state
    // would call setState on a defunct element.
    widget.controller.removeListener(_onChanged);
    widget.controller.snapshotsEnabled = false;
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final camera = photoCamera(widget.controller.cameras);
    if (camera == null) {
      return Container(
        color: palette.ground,
        child: Center(
          child: Text(
            'No photo feed found',
            style: TextStyle(color: palette.secondary, fontSize: 20),
          ),
        ),
      );
    }
    final thumbnail = widget.controller.thumbnailFor(camera.entityId);
    final onOpenApp = widget.onOpenApp;
    if (thumbnail == null) {
      final placeholder = Container(
        color: palette.ground,
        child: _Placeholder(camera: camera),
      );
      return onOpenApp == null
          ? placeholder
          : ComplicationTile(onTap: onOpenApp, child: placeholder);
    }
    final feed = Container(
      // Palette ground behind the feed: the photo itself (content)
      // covers it, but any uncovered edge follows the theme instead
      // of staying black in Light mode. The label scrim below stays
      // black — it is legibility over the photo, not chrome.
      color: palette.ground,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(
            thumbnail,
            fit: BoxFit.cover,
            // A thumbnail that fails to decode falls back to the
            // named placeholder, never a broken image.
            errorBuilder: (_, _, _) => _Placeholder(camera: camera),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color.fromRGBO(0, 0, 0, 0.65)],
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 32, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    camera.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 20,
                      shadows: [Shadow(blurRadius: 8, color: Colors.black54)],
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Latest image',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return onOpenApp == null
        ? feed
        : ComplicationTile(onTap: onOpenApp, child: feed);
  }
}

/// Named placeholder shown while no thumbnail has arrived (or one
/// fails to decode). A text glyph, not a Material Icon: icon-font
/// glyphs have rendered blank on the Windows build before.
/// Shows only the camera name — no "latest image" label, since
/// no image is shown.
class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.camera});

  final CameraEntity camera;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('◉', style: TextStyle(color: palette.secondary, fontSize: 96)),
          const SizedBox(height: 12),
          Text(
            camera.name,
            style: TextStyle(color: palette.text, fontSize: 20),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Photos app : choose and browse. Lists every
/// HA camera that matches the photo-feed heuristic
/// ([isPhotoCamera] — Album Slideshow, Immich Picture,
/// Synology DSM album feeds) and shows the chosen camera's
/// feed fullscreen, the same feed the face shows. The choice
/// is transient (widget state, not storage). Gated exactly
/// like the face: with no photo camera the app says so and
/// offers nothing to open.
class PhotosAppView extends StatefulWidget {
  const PhotosAppView({super.key, required this.controller, this.onBack});

  final HomeCameraController controller;

  /// Back to the Apps Drawer. Null hides the back button.
  final VoidCallback? onBack;

  @override
  State<PhotosAppView> createState() => _PhotosAppViewState();
}

class _PhotosAppViewState extends State<PhotosAppView> {
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    widget.controller.snapshotsEnabled = true;
  }

  @override
  void dispose() {
    // Remove the listener FIRST: clearing snapshotsEnabled
    // notifies listeners, and notifying this (unmounting) state
    // would call setState on a defunct element.
    widget.controller.removeListener(_onChanged);
    widget.controller.snapshotsEnabled = false;
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final photoCameras = widget.controller.cameras
      .where((camera) => isPhotoCamera(camera.entityId, camera.name))
      .toList();
    if (photoCameras.isEmpty) {
      final empty = Container(
        color: palette.ground,
        child: Center(
          child: Text(
            'No photo feed found',
            style: TextStyle(color: palette.secondary, fontSize: 20),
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
    var selected = photoCameras.first;
    if (_selectedId != null) {
      for (final camera in photoCameras) {
        if (camera.entityId == _selectedId) selected = camera;
      }
    }
    final thumbnail = widget.controller.thumbnailFor(selected.entityId);
    return Container(
      // Palette ground behind the feed and under the chooser strip:
      // the photo (content) covers the feed area, the chooser chips
      // follow the ambient theme via ThemeData. The label scrim
      // over the photo stays black for legibility, as on the face.
      color: palette.ground,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (thumbnail == null)
                    _Placeholder(camera: selected)
                  else ...[
                    Image.memory(
                      thumbnail,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _Placeholder(camera: selected),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Color.fromRGBO(0, 0, 0, 0.65),
                            ],
                          ),
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 32, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              selected.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 20,
                                shadows: [
                                  Shadow(blurRadius: 8, color: Colors.black54),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Latest image',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  // Over the photo (or its placeholder): the
                  // scrim form, top left.
                  if (widget.onBack != null)
                    Positioned(
                      top: 12,
                      left: 12,
                      child: AppBackButton(scrim: true, onBack: widget.onBack!),
                    ),
                ],
              ),
            ),
            if (photoCameras.length > 1)
              SizedBox(
                height: 72,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(12),
                  children: photoCameras
                    .map(
                        (camera) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(camera.name),
                            selected: camera.entityId == selected.entityId,
                            onSelected: (_) =>
                                setState(() => _selectedId = camera.entityId),
                          ),
                        ),
                      )
                    .toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
