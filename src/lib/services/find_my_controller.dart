import 'package:flutter/material.dart';

import 'find_my_data.dart';

/// Holds the latest Find My snapshot, normalized from HA states.
/// Notifies listeners (the Find My face and the availability gating)
/// on every snapshot. No person is synthesized: only entities that
/// normalize survive, sorted by name.
class FindMyController extends ChangeNotifier {
  List<FindMyPerson> _people = [];

  List<FindMyPerson> get people => List.unmodifiable(_people);

  bool get available => _people.isNotEmpty;

  void setStates(List<Map<String, dynamic>> states) {
    final next = <FindMyPerson>[];
    for (final state in states) {
      final person = normalizeFindMy(state);
      if (person != null) next.add(person);
    }
    next.sort((a, b) {
      final byName = a.name.compareTo(b.name);
      if (byName != 0) return byName;
      return a.entityId.compareTo(b.entityId);
    });
    _people = next;
    notifyListeners();
  }
}
