import 'package:flutter/material.dart';

import 'safety_data.dart';

/// Holds the latest smoke / gas / CO sensor snapshot from HA.
/// Notifies listeners (the Safety face and the availability
/// gating) on every snapshot. No alerts are synthesized.
class SafetyController extends ChangeNotifier {
  List<SafetySensor> _sensors = [];

  List<SafetySensor> get sensors => List.unmodifiable(_sensors);
  bool get available => _sensors.isNotEmpty;
  bool get hasAlert => _sensors.any((sensor) => sensor.isAlert);

  void setStates(List<Map<String, dynamic>> states) {
    final sensors = states
      .map(normalizeSafety)
      .whereType<SafetySensor>()
      .toList();
    sensors.sort((a, b) {
      final byName = a.name.compareTo(b.name);
      return byName != 0 ? byName : a.entityId.compareTo(b.entityId);
    });
    _sensors = sensors;
    notifyListeners();
  }
}
