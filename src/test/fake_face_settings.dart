import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/services/face_schedule.dart';

/// In-memory [FaceSettings] for tests: stores the schedule and the
/// hidden-face set, so tests can seed state and read it back.
class FakeFaceSettings implements FaceSettings {
  FakeFaceSettings({this.pinned, this.hidden = const {}}) : schedule = null;

  FakeFaceSettings.withSchedule(this.schedule, {this.hidden = const {}});

  FaceSchedule? schedule;
  String? pinned;
  Set<String> hidden;

  FaceSchedule get savedSchedule => schedule!;

  @override
  Future<FaceSchedule> getFaceSchedule(List<String> knownFaceIds) async {
    final base = schedule ?? FaceSchedule.defaults(knownFaceIds);
    if (pinned != null && knownFaceIds.contains(pinned)) {
      return base.copyWith(pinnedFace: pinned);
    }
    return base;
  }

  @override
  Future<void> setFaceSchedule(FaceSchedule schedule) async {
    this.schedule = schedule;
    pinned = schedule.pinnedFace;
  }

  @override
  Future<Set<String>> getHiddenFaces() async => hidden;

  @override
  Future<void> setHiddenFaces(Set<String> faceIds) async {
    hidden = faceIds;
  }
}
