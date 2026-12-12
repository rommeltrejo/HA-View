import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/app_theme.dart';
import '../services/home_camera_controller.dart';
import '../services/home_camera_data.dart';
import '../widgets/app_back_gestures.dart';

/// Home Camera face: up to 9 camera feeds in a grid that adapts by
/// count (1 feed fills the face, 2-4 use 2 columns, 5-9 use 3),
/// mirroring the old home-camera face.
///
/// Face/app split: on Home the grid is the face — tapping a
/// tile opens the Home Camera app with that camera enlarged
/// (see [onTileTap]); inside the app, with no [onTileTap], tap
/// a tile to enlarge it to fullscreen and tap again to return
/// to the grid, as before.
///
/// Thumbnails are live snapshots fetched inside the HA face
/// WebView (same-origin session, downscaled to 480px, JPEG), via
/// the camera adapter. A tile with no thumbnail yet shows the named
/// tile (icon + name + state), never a broken image; a thumbnail
/// that fails to decode falls back the same way.
///
/// When a camera dashboard path is configured in Settings (and
/// saved for the current Home Assistant address), the enlarged
/// view offers to open it: the HA face navigates to that dashboard.
/// The button is only present when the shortcut is configured, so
/// it never promises a dashboard that does not exist.
class HomeCameraView extends StatefulWidget {
  const HomeCameraView({
    super.key,
    required this.controller,
    this.onOpenCameraDashboard,
    this.onTileTap,
    this.onBack,
    this.backController,
  });

  final HomeCameraController controller;

  /// Opens the configured camera dashboard on the HA face, or null
  /// when no dashboard path is configured for this address.
  final void Function()? onOpenCameraDashboard;

  /// Face behaviour: called with the tapped camera
  /// instead of expanding in place. Null keeps the old
  /// expand-in-place behaviour (the app view).
  final void Function(CameraEntity camera)? onTileTap;

  /// Back to the Apps Drawer, in the app view only
  /// (onTileTap null). Null hides the back button. With a
  /// camera enlarged, back collapses it to the grid first.
  final VoidCallback? onBack;

  /// Registers the enlarged-camera back step with the
  /// shell, so back swipes collapse before leaving.
  final AppBackController? backController;

  @override
  State<HomeCameraView> createState() => _HomeCameraViewState();
}

class _HomeCameraViewState extends State<HomeCameraView> {
  @override
  void initState() {
    super.initState();
    // Visible only while this face is mounted: the HA face starts
    // snapshot fetches on this flag and stops when it clears.
    widget.controller.snapshotsEnabled = true;
  }

  @override
  void dispose() {
    widget.backController?.setHandler(null);
    widget.controller.snapshotsEnabled = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final cameras = controller.cameras;
        final palette = AppPalette.ofContext(context);
        // Face mode is always the grid, even when the app left a
        // camera enlarged: the enlarged view belongs to the app.
        final expanded = widget.onTileTap == null ? controller.expanded : null;
        // Back steps inside the app first: an enlarged camera
        // collapses to the grid; at the grid, back leaves
        // the app (the shell's drawer destination).
        void handleBack() {
          if (expanded != null) {
            controller.toggleExpanded(expanded.entityId);
          } else {
            widget.onBack?.call();
          }
        }

        widget.backController?.setHandler(expanded != null ? handleBack : null);
        final scaffold = Scaffold(
          backgroundColor: palette.ground,
          body: expanded != null
              ? Column(
                  children: [
                    Expanded(
                      child: _CameraTile(
                        camera: expanded,
                        thumbnail: controller.thumbnailFor(expanded.entityId),
                        enlarged: true,
                        onTap: () =>
                            controller.toggleExpanded(expanded.entityId),
                      ),
                    ),
                    if (widget.onOpenCameraDashboard != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: TextButton.icon(
                          icon: const Icon(Icons.open_in_new),
                          label: const Text('Open camera dashboard'),
                          onPressed: widget.onOpenCameraDashboard,
                        ),
                      ),
                  ],
                )
              : cameras.isEmpty
              ? Center(
                  child: Text(
                    'No cameras found',
                    style: TextStyle(color: palette.secondary),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = gridColumnsFor(cameras.length);
                    final rows = (cameras.length + columns - 1) ~/ columns;
                    // Desktop: padding 2.5vmin, gap 2vmin.
                    final vmin = (constraints.maxWidth < constraints.maxHeight
                        ? constraints.maxWidth
                        : constraints.maxHeight);
                    final padding = vmin * 0.025;
                    final spacing = vmin * 0.02;
                    final tileWidth =
                        (constraints.maxWidth -
                            padding * 2 -
                            spacing * (columns - 1)) /
                        columns;
                    final tileHeight =
                        (constraints.maxHeight -
                            padding * 2 -
                            spacing * (rows - 1)) /
                        rows;
                    return GridView.count(
                      crossAxisCount: columns,
                      crossAxisSpacing: spacing,
                      mainAxisSpacing: spacing,
                      padding: EdgeInsets.all(padding),
                      childAspectRatio: tileWidth / tileHeight,
                      children: cameras
                        .map(
                            (camera) => _CameraTile(
                              camera: camera,
                              thumbnail: controller.thumbnailFor(
                                camera.entityId,
                              ),
                              onTap: widget.onTileTap == null
                                  ? () => controller.toggleExpanded(
                                      camera.entityId,
                                    )
                                  : () => widget.onTileTap!(camera),
                            ),
                          )
                        .toList(),
                    );
                  },
                ),
        );
        if (widget.onBack == null || widget.onTileTap != null) {
          return scaffold;
        }
        // App mode, over the camera grid: the scrim form, top left.
        return Stack(
          children: [
            scaffold,
            Positioned(
              top: 16,
              left: 16,
              child: AppBackButton(scrim: true, onBack: handleBack),
            ),
          ],
        );
      },
    );
  }
}

class _CameraTile extends StatelessWidget {
  const _CameraTile({
    required this.camera,
    required this.onTap,
    this.thumbnail,
    this.enlarged = false,
  });

  final CameraEntity camera;
  final void Function() onTap;

  /// Live snapshot bytes, or null when none has arrived yet.
  final Uint8List? thumbnail;
  final bool enlarged;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    // Desktop label: bottom overlay, name weight 600 (14-22px)
    // with the state below it at 0.8em, left-aligned.
    //
    // Two colourings of the same label: white over the camera
    // feed (content — the photo/gradient underneath is unchanged)
    // and palette text on the tile surface for the named-tile
    // fallback, where white would vanish on the light surface.
    Column buildLabel({
      required Color nameColor,
      required Color stateColor,
      bool shadow = false,
    }) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            camera.name,
            style: TextStyle(
              color: nameColor,
              fontWeight: FontWeight.w600,
              fontSize: enlarged ? 24 : 17,
              shadows: shadow
                  ? const [Shadow(blurRadius: 8, color: Colors.black54)]
                  : null,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            camera.stateLabel,
            style: TextStyle(color: stateColor, fontSize: enlarged ? 17 : 14),
          ),
        ],
      );
    }

    final photoLabel = buildLabel(
      nameColor: Colors.white,
      stateColor: Colors.white.withValues(alpha: 0.8),
      shadow: true,
    );
    final surfaceLabel = buildLabel(
      nameColor: palette.text,
      stateColor: palette.secondary,
    );
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border.all(color: palette.divider),
          borderRadius: BorderRadius.circular(24),
        ),
        clipBehavior: Clip.antiAlias,
        child: thumbnail == null
            ? Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.videocam_outlined,
                      color: palette.secondary,
                      size: enlarged ? 72 : 48,
                    ),
                    const SizedBox(height: 12),
                    Center(child: surfaceLabel),
                  ],
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(
                    thumbnail!,
                    fit: BoxFit.cover,
                    // A thumbnail that fails to decode falls back
                    // to the named tile, never a broken-image icon.
                    errorBuilder: (context, _, _) => Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.videocam_outlined,
                            color: palette.secondary,
                            size: enlarged ? 72 : 48,
                          ),
                          const SizedBox(height: 12),
                          surfaceLabel,
                        ],
                      ),
                    ),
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
                      child: photoLabel,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
