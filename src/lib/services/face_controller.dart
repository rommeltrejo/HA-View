import 'package:flutter/material.dart';

import 'face_schedule.dart';

/// Face-settings storage, implemented by SettingsStore in the app
/// and by an in-memory fake in tests (SharedPreferencesAsync needs
/// a platform mock that flutter_test does not provide).
abstract class FaceSettings {
  Future<FaceSchedule> getFaceSchedule(List<String> knownFaceIds);
  Future<void> setFaceSchedule(FaceSchedule schedule);
  Future<Set<String>> getHiddenFaces();
  Future<void> setHiddenFaces(Set<String> faceIds);
}

/// One idle face descriptor. The HA face is not in this list — it is
/// the dashboard, handled separately, and is excluded from rotation.
class IdleFaceInfo {
  const IdleFaceInfo({required this.id, required this.title});

  final String id;
  final String title;
}

/// Face navigation state: current face, pin, hidden faces, and the
/// (stored, navigation-inert since the navigation rework) face schedule.
/// Pure logic, no widgets, so it is unit-testable.
///
/// The schedule mirrors the old desktop day-schedule: enabled,
/// rotation strategy, idle 2 minutes, rotation 5 minutes, rotation
/// faces are all idle faces except weather, in registry order, and
/// the pinned face stops rotation and shows immediately.
///
/// The HA id is 'ha'. It is never a Home face, never pinnable,
/// and never hidden — since the navigation rework it is an app in the Apps
/// Drawer, not a face, and it is not reachable by double-tap.
class FaceController extends ChangeNotifier {
  FaceController({
    required this.settings,
    required List<IdleFaceInfo> idleFaces,
  }) : _idleFaces = List.unmodifiable(idleFaces);

  final FaceSettings settings;
  final List<IdleFaceInfo> _idleFaces;

  List<IdleFaceInfo> get idleFaces => _idleFaces;

  /// Whether a face id currently has matching entities (ungated
  /// faces are always available). Face/app pairs use this for the
  /// Apps Drawer: an app is listed exactly when its face's data
  /// exists, independent of whether the face is hidden from Home
  /// swipe order.
  bool isAvailable(String id) => !_unavailable.contains(id);

  List<String> get _knownIds =>
      _idleFaces.map((face) => face.id).toList();

  FaceSchedule _schedule = const FaceSchedule(
    enabled: true,
    strategy: ScheduleStrategy.rotation,
    rules: [],
    idleMs: 120000,
    rotationMs: 300000,
    rotationFaces: [],
    pinnedFace: null,
  );

  /// Idle and rotation times come from the schedule, not from
  /// hardcoded values, so Face Settings changes take effect.
  int get idleMs => _schedule.idleMs;
  int get rotationMs => _schedule.rotationMs;

  /// Gated faces start unavailable and hide from Home until
  /// matching entities exist. Clock, Flow, and Home Modular are
  /// always available — desktop never gates Home Modular, its
  /// sections render greyed out when no device exists.
  /// Timer is gated on a timer helper existing at all (desktop:
  /// "hides from the chooser until a timer helper exists").
  /// Whether it auto-shows is separate: only a live timer
  /// (active or paused) seizes the face, via TimerSeize.
  // 'upcoming' is gone from this set — Upcoming is
  // the Calendar app's Agenda tab, not a face, so it has no
  // availability gating anymore.
  // 'find-my' stays in this set but is no longer a
  // Home face — it is an Apps Drawer app, and this gating is
  // what lists (or withholds) it in the drawer. It never
  // appears in homeFaces because it is not in [_idleFaces].
  static const gatedFaceIds = {
    'weather',
    'home-camera',
    'calendar',
    'timer',
    'find-my',
    'doorbell',
    'safety',
    'photos',
  };

  final Set<String> _unavailable = {...gatedFaceIds};

  /// Faces eligible for rotation: the schedule's ordered rotation
  /// faces, minus hidden ones, minus gated faces with no entities.
  /// The schedule default is all idle faces except weather, in
  /// registry order — the old default.
  List<IdleFaceInfo> get rotationFaces {
    final byId = {for (final face in _idleFaces) face.id: face};
    return _schedule.rotationFaces
      .where(
          (id) =>
              byId.containsKey(id) &&
              !_hidden.contains(id) &&
              !_unavailable.contains(id),
        )
      .map((id) => byId[id]!)
      .toList();
  }

  /// Home swipe order, as edited in the Settings app Faces
  /// list . No new storage key: the order reuses
  /// the stored schedule's rotation-faces list, but only when
  /// that list covers every current face exactly once — that is
  /// what [setHomeOrder] always writes. Any older stored list
  /// (the old default excluded weather, a custom list may miss
  /// faces added since) falls back to registry order, so a fresh
  /// or upgraded install swipes in the intended order and the
  /// first reorder in Settings then persists exactly.
  List<String> get homeOrder {
    final known = _knownIds;
    final stored = _schedule.rotationFaces;
    if (stored.length == known.length &&
        stored.toSet().length == known.length &&
        stored.toSet().containsAll(known)) {
      return List.of(stored);
    }
    return List.of(known);
  }

  /// Every idle face, in Home swipe order, including hidden and
  /// gated faces: this is the Settings app Faces list. Hidden
  /// faces stay here to be turned back on; gated faces stay here
  /// with their "no matching devices yet" note, distinct from
  /// being hidden by the user.
  List<IdleFaceInfo> get orderedIdleFaces {
    final byId = {for (final face in _idleFaces) face.id: face};
    return homeOrder.map((id) => byId[id]!).toList();
  }

  /// Replaces the Home swipe order (Settings app Faces list,
  /// Up/Down buttons). Unknown and duplicate ids are dropped and
  /// any known face missing from [ids] is appended in registry
  /// order, so the stored order always covers every face and
  /// [homeOrder] keeps returning it on the next load.
  Future<void> setHomeOrder(List<String> ids) async {
    final ordered = <String>[];
    for (final id in ids) {
      if (_knownIds.contains(id) && !ordered.contains(id)) {
        ordered.add(id);
      }
    }
    for (final id in _knownIds) {
      if (!ordered.contains(id)) ordered.add(id);
    }
    _schedule = FaceSchedule.validate(
      _schedule.copyWith(rotationFaces: ordered),
      _knownIds,
    );
    await settings.setFaceSchedule(_schedule);
    notifyListeners();
  }

  /// Faces in Home swipe order: all idle faces, in [homeOrder],
  /// minus hidden faces and minus gated faces with no matching
  /// entities yet. Since the chooser was removed, swipe
  /// is the only way to reach a face, so a face that exists must
  /// be swipe-reachable. Find My is not here at all since
  /// It is a drawer app, not a Home face.
  List<IdleFaceInfo> get homeFaces {
    final byId = {for (final face in _idleFaces) face.id: face};
    return homeOrder
      .where(
          (id) =>
              byId.containsKey(id) &&
              !_hidden.contains(id) &&
              !_unavailable.contains(id),
        )
      .map((id) => byId[id]!)
      .toList();
  }

  /// Marks a gated face available or unavailable. If the current face
  /// becomes unavailable, fall back to the first Home face.
  void setAvailable(String id, bool available) {
    if (!gatedFaceIds.contains(id)) return;
    if (available) {
      if (_unavailable.remove(id)) notifyListeners();
    } else {
      if (_unavailable.add(id)) {
        if (_currentId == id) {
          final faces = homeFaces;
          _currentId = faces.isNotEmpty ? faces.first.id : 'ha';
        }
        notifyListeners();
      }
    }
  }

  String? _currentId;
  String? get currentId => _currentId;

  String? get pinnedId => _schedule.pinnedFace;
  bool get isPinned => _schedule.pinnedFace != null;

  Set<String> _hidden = {};
  Set<String> get hidden => Set.unmodifiable(_hidden);

  Future<void> load() async {
    _schedule = await settings.getFaceSchedule(_knownIds);
    // A pinned face that no longer exists is dropped, not kept.
    if (_schedule.pinnedFace != null &&
        !_idleFaces.any((face) => face.id == _schedule.pinnedFace)) {
      _schedule = _schedule.copyWith(clearPinnedFace: true);
      await settings.setFaceSchedule(_schedule);
    }
    _hidden = await settings.getHiddenFaces();
    _hidden = _hidden
      .where((id) => _idleFaces.any((face) => face.id == id))
      .toSet();
    notifyListeners();
  }

  /// Show the HA app. HA is an app in the Apps Drawer,
  /// not a face. The 'ha' id is kept as the controller's sentinel
  /// for "HA, not a face" so existing callers (TimerSeize's return
  /// path, tests) keep compiling; the app shell tracks the open
  /// HA app separately and does not route through this id.
  void goToHa() {
    _currentId = 'ha';
    notifyListeners();
  }

  /// Show an idle face directly (swipe, pin).
  void goToFace(String id) {
    if (!_idleFaces.any((face) => face.id == id)) return;
    _currentId = id;
    notifyListeners();
  }

  /// Step to the next/previous Home face. With a pinned face,
  /// stepping does nothing (a pin is an explicit lock).
  /// Returns the face stepped to, or null when stepping is stopped
  /// or there are no Home faces.
  String? step({required bool forward}) {
    if (isPinned) return null;
    final faces = homeFaces;
    if (faces.isEmpty) return null;
    final currentIndex = faces.indexWhere((face) => face.id == _currentId);
    final nextIndex = currentIndex < 0
        ? (forward ? 0 : faces.length - 1)
        : (currentIndex + (forward ? 1 : -1) + faces.length) %
            faces.length;
    final next = faces[nextIndex].id;
    goToFace(next);
    return next;
  }

  /// Sets the pinned face directly (Face Settings dropdown).
  /// Pinning shows the face immediately and stops rotation;
  /// unpinning (null) resumes rotation (None in Face Settings).
  Future<void> setPinned(String? id) async {
    if (id != null && !_idleFaces.any((face) => face.id == id)) return;
    _schedule = _schedule.copyWith(
      pinnedFace: id,
      clearPinnedFace: id == null,
    );
    if (id != null) goToFace(id);
    await settings.setFaceSchedule(_schedule);
    notifyListeners();
  }

  /// Toggle hidden for a face. Hidden faces leave rotation but stay
  /// in the chooser. The HA face cannot be hidden (it is not an idle face).
  Future<void> toggleHidden(String id) async {
    if (!_idleFaces.any((face) => face.id == id)) return;
    if (_hidden.contains(id)) {
      _hidden = {..._hidden}..remove(id);
    } else {
      _hidden = {..._hidden, id};
    }
    await settings.setHiddenFaces(_hidden);
    notifyListeners();
  }
}
