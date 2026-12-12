import 'home_camera_data.dart';

/// Match terms for a photo-feed camera, matched case-insensitively
/// against the entity id or the friendly name. Covers Album
/// Slideshow (HACS), Immich Picture, and similar album feeds; a
/// Synology DSM album feed also surfaces as a camera entity, so
/// 'synology' is included too.
///
/// This is a NAME HEURISTIC, not a registry lookup: HA has no
/// registry marking a camera as an album feed, so a camera is
/// treated as a photo feed purely because its id or name mentions
/// one of these terms. A security camera that happens to be named
/// e.g. "Photo Studio" will match; that is the known trade-off of
/// the heuristic, and the Photos face shows only the first match.
const photoCameraTerms = ['slideshow', 'immich', 'album', 'photo', 'synology'];

bool isPhotoCamera(String entityId, String name) {
  final haystack = '${entityId.toLowerCase()} ${name.toLowerCase()}';
  return photoCameraTerms.any(haystack.contains);
}

/// The first matching camera in list order, or null when none
/// matches. The Photos face shows this one camera fullscreen.
CameraEntity? photoCamera(List<CameraEntity> cameras) {
  for (final camera in cameras) {
    if (isPhotoCamera(camera.entityId, camera.name)) return camera;
  }
  return null;
}
