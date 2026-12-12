import 'package:flutter/material.dart';

import 'doorbell_data.dart';

/// Holds the latest doorbell / motion sensor snapshot from HA.
/// Notifies listeners (the Doorbell face and the availability
/// gating) on every snapshot. No events are synthesized.
class DoorbellController extends ChangeNotifier {
  List<DoorbellSensor> _sensors = [];

  List<DoorbellSensor> get sensors => List.unmodifiable(_sensors);
  bool get available => _sensors.isNotEmpty;
  bool get hasActive => _sensors.any((sensor) => sensor.isActive);

  void setStates(List<Map<String, dynamic>> states) {
    final sensors = states
      .map(normalizeDoorbell)
      .whereType<DoorbellSensor>()
      .toList();
    sensors.sort((a, b) {
      final byName = a.name.compareTo(b.name);
      return byName != 0 ? byName : a.entityId.compareTo(b.entityId);
    });
    _sensors = sensors;
    notifyListeners();
  }
}
