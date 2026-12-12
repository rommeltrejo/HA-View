import 'dart:convert';
import 'app_log.dart';
import 'dart:typed_data';

/// Home Camera normalization, mirroring the old desktop home-data
/// (normalizeCameras) and home-camera renderer. Pure functions,
/// unit-testable. No data is synthesized: a tile shows only what
/// Home Assistant actually reports.
///
/// Live thumbnails: the old desktop host fetched each camera's
/// entity_picture inside the dashboard page (same-origin session),
/// downscaled it to 480px wide, and handed the face a JPEG data
/// URL. The camera adapter does exactly the same thing inside the
/// HA face WebView — Flutter's image loader never touches HA
/// directly, because it cannot share the WebView session's cookies.
/// A tile with no thumbnail yet (or a failed fetch) falls back to
/// the named tile: icon + name + state, never a broken image.

/// The old desktop camera cap: at most 9 feeds on the face.
const cameraLimit = 9;

String _asString(dynamic value) => value is String ? value : '';

class CameraEntity {
  const CameraEntity({
    required this.entityId,
    required this.name,
    required this.state,
    required this.stateLabel,
    required this.entityPicture,
  });

  final String entityId;
  final String name;
  final String state;
  final String stateLabel;

  /// The entity_picture path HA reports (e.g. a camera_proxy path),
  /// kept for the future snapshot step. Not fetched yet.
  final String? entityPicture;
}

CameraEntity? normalizeCamera(Map<String, dynamic> entity) {
  final entityId = entity['entity_id'];
  final state = entity['state'];
  if (entityId is! String ||
      !RegExp(r'^camera\.[a-z0-9_]+$').hasMatch(entityId) ||
      state is! String) {
    return null;
  }
  final attributes = entity['attributes'];
  final attrs = attributes is Map<String, dynamic> ? attributes : {};
  final name = _asString(attrs['friendly_name']);
  final picture = _asString(attrs['entity_picture']);
  return CameraEntity(
    entityId: entityId,
    name: name.isNotEmpty ? name : entityId,
    state: state,
    stateLabel: state.isEmpty
        ? state
        : state[0].toUpperCase() + state.substring(1),
    entityPicture: picture.isNotEmpty ? picture : null,
  );
}

/// Cameras sorted by entity id, capped at [cameraLimit], mirroring
/// the old selectCameras.
List<CameraEntity> selectCameras(List<CameraEntity> entities) {
  final sorted = List<CameraEntity>.of(entities)
  ..sort((a, b) => a.entityId.compareTo(b.entityId));
  return sorted.take(cameraLimit).toList();
}

/// Parses the adapter's JSON string into a camera list. Bad input
/// yields an empty list, never a throw.
List<CameraEntity> parseCameraStates(dynamic value) {
  try {
    if (value is! String) return [];
    final decoded = jsonDecode(value);
    if (decoded is! List) return [];
    final cameras = <CameraEntity>[];
    for (final item in decoded) {
      if (item is Map<String, dynamic>) {
        final camera = normalizeCamera(item);
        if (camera != null) cameras.add(camera);
      }
    }
    return selectCameras(cameras);
  } catch (e) {
    AppLog.warn('camera', 'camera states parse failed', e);
    return [];
  }
}

/// Parses one canvas JPEG data URL into image bytes. Only the
/// canvas output format is accepted; anything else (wrong prefix,
/// bad base64, empty, or absurdly large) yields null, so a bad
/// page value can never become a broken tile.
Uint8List? parseSnapshotDataUrl(String? value) {
  if (value == null) return null;
  const prefix = 'data:image/jpeg;base64,';
  if (!value.startsWith(prefix)) return null;
  final encoded = value.substring(prefix.length);
  if (encoded.isEmpty) return null;
  try {
    final bytes = base64Decode(encoded);
    if (bytes.isEmpty || bytes.length > 1024 * 1024) return null;
    return bytes;
  } catch (e) {
    AppLog.warn('camera', 'snapshot data URL parse failed', e);
    return null;
  }
}

/// Parses the snapshot store JSON (entity id -> JPEG data URL)
/// into image bytes per camera. Bad JSON yields an empty map, and
/// bad entries are skipped individually, never throwing.
Map<String, Uint8List> parseSnapshotMap(dynamic value) {
  try {
    if (value is! String) return {};
    final decoded = jsonDecode(value);
    if (decoded is! Map<String, dynamic>) return {};
    final result = <String, Uint8List>{};
    decoded.forEach((key, raw) {
      final bytes = raw is String ? parseSnapshotDataUrl(raw) : null;
      if (bytes != null) result[key] = bytes;
    });
    return result;
  } catch (e) {
    AppLog.warn('camera', 'snapshot map parse failed', e);
    return {};
  }
}

/// Grid columns for a tile count, mirroring the old home-camera CSS:
/// 1 feed fills the face, 2-4 use a 2x2 grid, 5-9 use a 3x3 grid.
/// A count of 0 (no cameras yet) yields 1 column defensively; the
/// face itself hides from the chooser until cameras exist.
int gridColumnsFor(int count) {
  if (count <= 1) return 1;
  if (count <= 4) return 2;
  return 3;
}

/// Tap-to-enlarge state, mirroring the old renderer: tapping a tile
/// expands it, tapping it again collapses it, and an expanded feed
/// that disappears from the camera list collapses on its own.
class CameraSelection {
  const CameraSelection({this.expandedId});

  final String? expandedId;

  bool get isExpanded => expandedId != null;

  CameraSelection toggle(String entityId, List<CameraEntity> cameras) {
    if (!cameras.any((camera) => camera.entityId == entityId)) {
      return const CameraSelection();
    }
    return CameraSelection(
      expandedId: expandedId == entityId ? null : entityId,
    );
  }

  CameraSelection prune(List<CameraEntity> cameras) {
    if (expandedId != null &&
        cameras.any((camera) => camera.entityId == expandedId)) {
      return this;
    }
    return const CameraSelection();
  }
}
