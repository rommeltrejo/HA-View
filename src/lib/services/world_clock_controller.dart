import 'package:flutter/material.dart';

import 'world_clock_data.dart';

/// Holds the World Clock face's zone list. Local to the kiosk;
/// no HA data is involved.
///
/// Persistence is the parent's job: the parent loads the saved
/// list with setZones and saves it whenever this notifies. This
/// controller itself stores nothing to disk.
///
/// Default zones: ['UTC'] — the neutral default. The parent is
/// expected to replace it with the device's local zone once it
/// knows that zone's IANA id; this controller cannot discover
/// the device zone's IANA name from the Dart SDK alone.
class WorldClockController extends ChangeNotifier {
  List<String> _zones = const ['UTC'];

  /// The zones in the order the user added them. Unmodifiable.
  List<String> get zones => List.unmodifiable(_zones);

  /// Replaces the list, keeping only valid zone ids, in order,
  /// with duplicates removed. Notifies only if the effective
  /// list changed.
  void setZones(List<String> zones) {
    final next = <String>[];
    for (final zone in zones) {
      if (isValidZone(zone) && !next.contains(zone)) next.add(zone);
    }
    if (!_same(next)) {
      _zones = next;
      notifyListeners();
    }
  }

  /// Adds one zone. Invalid ids and duplicates are ignored
  /// (no throw, no notify) — the view shows the validation
  /// error for invalid input before calling this.
  void addZone(String zone) {
    if (!isValidZone(zone) || _zones.contains(zone)) return;
    _zones = [..._zones, zone];
    notifyListeners();
  }

  /// Removes one zone. A no-op (no notify) when absent.
  void removeZone(String zone) {
    if (!_zones.contains(zone)) return;
    _zones = _zones.where((candidate) => candidate != zone).toList();
    notifyListeners();
  }

  /// Moves a zone from [oldIndex] to [newIndex] (
  /// World Clock screen reorder). Out-of-range indices and a
  /// no-op move are ignored (no notify).
  void moveZone(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= _zones.length ||
        newIndex < 0 ||
        newIndex >= _zones.length ||
        oldIndex == newIndex) {
      return;
    }
    final next = List<String>.of(_zones);
    final zone = next.removeAt(oldIndex);
    next.insert(newIndex, zone);
    _zones = next;
    notifyListeners();
  }

  bool _same(List<String> next) {
    if (next.length != _zones.length) return false;
    for (var i = 0; i < next.length; i++) {
      if (next[i] != _zones[i]) return false;
    }
    return true;
  }
}
