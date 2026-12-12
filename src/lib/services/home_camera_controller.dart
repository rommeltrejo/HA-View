import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'home_camera_data.dart';

/// Holds the latest camera list from the HA face WebView, plus the
/// tap-to-enlarge selection and live thumbnails. Notifies listeners
/// (the Home Camera face and the availability gating) on every
/// snapshot.
///
/// An expanded feed that vanishes from the list collapses on its
/// own, mirroring the old renderer. Thumbnails merge, never
/// replace: a failed fetch keeps the last good thumbnail, and
/// thumbnails for vanished cameras are pruned with the list.
class HomeCameraController extends ChangeNotifier {
  List<CameraEntity> _cameras = [];
  CameraSelection _selection = const CameraSelection();
  final Map<String, Uint8List> _thumbnails = {};
  bool _snapshotsEnabled = false;

  List<CameraEntity> get cameras => List.unmodifiable(_cameras);
  CameraSelection get selection => _selection;

  /// True while the Home Camera face is visible. The HA face reads
  /// this to start/stop snapshot fetches; it is set by the face
  /// widget's lifecycle, not by the adapter.
  bool get snapshotsEnabled => _snapshotsEnabled;

  set snapshotsEnabled(bool value) {
    if (_snapshotsEnabled == value) return;
    _snapshotsEnabled = value;
    notifyListeners();
  }

  Uint8List? thumbnailFor(String entityId) => _thumbnails[entityId];

  void setThumbnails(Map<String, Uint8List> next) {
    var changed = false;
    next.forEach((id, bytes) {
      if (_thumbnails[id] != bytes) {
        _thumbnails[id] = bytes;
        changed = true;
      }
    });
    if (changed) notifyListeners();
  }
  CameraEntity? get expanded {
    final id = _selection.expandedId;
    if (id == null) return null;
    for (final camera in _cameras) {
      if (camera.entityId == id) return camera;
    }
    return null;
  }

  /// The face is available (shown in the chooser) when at least one
  /// camera entity exists.
  bool get available => _cameras.isNotEmpty;

  void setCameras(List<CameraEntity> next) {
    _cameras = List.of(next);
    _selection = _selection.prune(_cameras);
    _thumbnails.removeWhere(
      (id, _) => !_cameras.any((camera) => camera.entityId == id),
    );
    notifyListeners();
  }

  void toggleExpanded(String entityId) {
    _selection = _selection.toggle(entityId, _cameras);
    notifyListeners();
  }
}
