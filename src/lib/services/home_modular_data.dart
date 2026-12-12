import 'dart:convert';
import 'app_log.dart';

/// Home Modular normalization, mirroring the old desktop home-data.
/// Pure functions, unit-testable. No data is synthesized: a tile
/// shows only what Home Assistant actually reports.

const accessoryDomains = {'light', 'fan', 'lock'};
const accessoryLimit = 6;

bool _isNumber(dynamic value) => value is num && value.isFinite;

double? _asDouble(dynamic value) =>
    _isNumber(value) ? (value as num).toDouble() : null;

String _asString(dynamic value) => value is String ? value : '';

String _domainOf(String entityId) => entityId.split('.').first;

class ClimateEntity {
  const ClimateEntity({
    required this.entityId,
    required this.name,
    required this.state,
    required this.currentTemperature,
    required this.targetTemperature,
    required this.minTemperature,
    required this.maxTemperature,
    required this.temperatureUnit,
  });

  final String entityId;
  final String name;
  final String state;
  final double? currentTemperature;
  final double? targetTemperature;
  final double? minTemperature;
  final double? maxTemperature;
  final String temperatureUnit;

  ClimateEntity copyWith({double? targetTemperature}) => ClimateEntity(
        entityId: entityId,
        name: name,
        state: state,
        currentTemperature: currentTemperature,
        targetTemperature: targetTemperature ?? this.targetTemperature,
        minTemperature: minTemperature,
        maxTemperature: maxTemperature,
        temperatureUnit: temperatureUnit,
      );
}

class AccessoryEntity {
  const AccessoryEntity({
    required this.entityId,
    required this.domain,
    required this.name,
    required this.state,
    required this.stateLabel,
  });

  final String entityId;
  final String domain;
  final String name;
  final String state;
  final String stateLabel;

  AccessoryEntity copyWith({String? state, String? stateLabel}) =>
      AccessoryEntity(
        entityId: entityId,
        domain: domain,
        name: name,
        state: state ?? this.state,
        stateLabel: stateLabel ?? this.stateLabel,
      );
}

class CameraTileEntity {
  const CameraTileEntity({
    required this.entityId,
    required this.name,
    required this.state,
    required this.entityPicture,
  });

  final String entityId;
  final String name;
  final String state;
  final String? entityPicture;
}

class SceneEntity {
  const SceneEntity({required this.entityId, required this.name});

  final String entityId;
  final String name;
}

class CoverEntity {
  const CoverEntity({
    required this.entityId,
    required this.name,
    required this.state,
    this.currentPosition,
    this.deviceClass,
  });

  final String entityId;
  final String name;
  final String state;
  final double? currentPosition;
  final String? deviceClass;

  bool get isOpen => state == 'open';
  bool get isClosed => state == 'closed';
  bool get isMoving => state == 'opening' || state == 'closing';

  CoverEntity copyWith({String? state}) => CoverEntity(
        entityId: entityId,
        name: name,
        state: state ?? this.state,
        currentPosition: currentPosition,
        deviceClass: deviceClass,
      );
}

class ModularSnapshot {
  const ModularSnapshot({
    required this.climate,
    required this.accessories,
    required this.camera,
    this.scenes = const [],
    this.covers = const [],
  });

  final ClimateEntity? climate;
  final List<AccessoryEntity> accessories;
  final CameraTileEntity? camera;
  final List<SceneEntity> scenes;
  final List<CoverEntity> covers;

  static const empty = ModularSnapshot(
    climate: null,
    accessories: [],
    camera: null,
  );

  /// The face is available (shown in the chooser) when at least one
  /// tile has real data.
  bool get available =>
      climate != null ||
      accessories.isNotEmpty ||
      camera != null ||
      scenes.isNotEmpty ||
      covers.isNotEmpty;
}

/// One validated control action, handed to the HA face WebView.
class ModularControl {
  const ModularControl({
    required this.domain,
    required this.service,
    required this.entityId,
    this.temperature,
  });

  final String domain;
  final String service;
  final String entityId;
  final double? temperature;
}

String stateLabelFor(String state) {
  const labels = {
    'on': 'On',
    'off': 'Off',
    'locked': 'Locked',
    'unlocked': 'Unlocked',
    'locking': 'Locking…',
    'unlocking': 'Unlocking…',
    'jammed': 'Jammed',
  };
  final label = labels[state];
  if (label != null) return label;
  if (state.isEmpty) return state;
  return state[0].toUpperCase() + state.substring(1);
}

ClimateEntity? normalizeClimate(Map<String, dynamic> entity) {
  final entityId = entity['entity_id'];
  final state = entity['state'];
  if (entityId is! String ||
      !RegExp(r'^climate\.[a-z0-9_]+$').hasMatch(entityId) ||
      state is! String) {
    return null;
  }
  final attributes = entity['attributes'];
  final attrs = attributes is Map<String, dynamic> ? attributes : {};
  final current = _asDouble(attrs['current_temperature']);
  final target = _asDouble(attrs['temperature']);
  if (current == null && target == null) return null;
  final name = _asString(attrs['friendly_name']);
  return ClimateEntity(
    entityId: entityId,
    name: name.isNotEmpty ? name : entityId,
    state: state,
    currentTemperature: current,
    targetTemperature: target,
    minTemperature: _asDouble(attrs['min_temp']),
    maxTemperature: _asDouble(attrs['max_temp']),
    temperatureUnit: _asString(attrs['temperature_unit']),
  );
}

AccessoryEntity? normalizeAccessory(Map<String, dynamic> entity) {
  final entityId = entity['entity_id'];
  final state = entity['state'];
  if (entityId is! String ||
      state is! String ||
      state.isEmpty ||
      !accessoryDomains.contains(_domainOf(entityId)) ||
      !RegExp(r'^(light|fan|lock)\.[a-z0-9_]+$').hasMatch(entityId)) {
    return null;
  }
  final attributes = entity['attributes'];
  final attrs = attributes is Map<String, dynamic> ? attributes : {};
  final name = _asString(attrs['friendly_name']);
  return AccessoryEntity(
    entityId: entityId,
    domain: _domainOf(entityId),
    name: name.isNotEmpty ? name : entityId,
    state: state,
    stateLabel: stateLabelFor(state),
  );
}

CameraTileEntity? normalizeCamera(Map<String, dynamic> entity) {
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
  return CameraTileEntity(
    entityId: entityId,
    name: name.isNotEmpty ? name : entityId,
    state: state,
    entityPicture: picture.isNotEmpty ? picture : null,
  );
}

ClimateEntity? selectClimate(List<ClimateEntity> entities) {
  if (entities.isEmpty) return null;
  final sorted = List<ClimateEntity>.of(entities)
  ..sort((a, b) => a.entityId.compareTo(b.entityId));
  return sorted.first;
}

List<AccessoryEntity> selectAccessories(List<AccessoryEntity> entities) {
  final sorted = List<AccessoryEntity>.of(entities)
  ..sort((a, b) => a.entityId.compareTo(b.entityId));
  return sorted.take(accessoryLimit).toList();
}

SceneEntity? normalizeScene(Map<String, dynamic> entity) {
  final entityId = entity['entity_id'];
  final state = entity['state'];
  if (entityId is! String ||
      !RegExp(r'^scene\.[a-z0-9_]+$').hasMatch(entityId) ||
      state is! String) {
    return null;
  }
  final attributes = entity['attributes'];
  final attrs = attributes is Map<String, dynamic> ? attributes : {};
  final name = _asString(attrs['friendly_name']);
  return SceneEntity(
    entityId: entityId,
    name: name.isNotEmpty ? name : entityId,
  );
}

CoverEntity? normalizeCover(Map<String, dynamic> entity) {
  final entityId = entity['entity_id'];
  final state = entity['state'];
  if (entityId is! String ||
      !RegExp(r'^cover\.[a-z0-9_]+$').hasMatch(entityId) ||
      state is! String ||
      state.isEmpty) {
    return null;
  }
  final attributes = entity['attributes'];
  final attrs = attributes is Map<String, dynamic> ? attributes : {};
  final name = _asString(attrs['friendly_name']);
  final deviceClass = _asString(attrs['device_class']);
  return CoverEntity(
    entityId: entityId,
    name: name.isNotEmpty ? name : entityId,
    state: state,
    currentPosition: _asDouble(attrs['current_position']),
    deviceClass: deviceClass.isEmpty ? null : deviceClass,
  );
}

List<SceneEntity> selectScenes(List<SceneEntity> entities) {
  final sorted = List<SceneEntity>.of(entities)
  ..sort((a, b) => a.entityId.compareTo(b.entityId));
  return sorted.take(6).toList();
}

List<CoverEntity> selectCovers(List<CoverEntity> entities) {
  final sorted = List<CoverEntity>.of(entities)
  ..sort((a, b) => a.entityId.compareTo(b.entityId));
  return sorted.take(6).toList();
}

CameraTileEntity? selectCamera(List<CameraTileEntity> entities) {
  if (entities.isEmpty) return null;
  final sorted = List<CameraTileEntity>.of(entities)
  ..sort((a, b) => a.entityId.compareTo(b.entityId));
  return sorted.first;
}

ModularSnapshot normalizeModular(List<Map<String, dynamic>> states) {
  final climates = <ClimateEntity>[];
  final accessories = <AccessoryEntity>[];
  final cameras = <CameraTileEntity>[];
  final scenes = <SceneEntity>[];
  final covers = <CoverEntity>[];
  for (final entity in states) {
    final climate = normalizeClimate(entity);
    if (climate != null) {
      climates.add(climate);
      continue;
    }
    final accessory = normalizeAccessory(entity);
    if (accessory != null) {
      accessories.add(accessory);
      continue;
    }
    final camera = normalizeCamera(entity);
    if (camera != null) {
      cameras.add(camera);
      continue;
    }
    final scene = normalizeScene(entity);
    if (scene != null) {
      scenes.add(scene);
      continue;
    }
    final cover = normalizeCover(entity);
    if (cover != null) covers.add(cover);
  }
  return ModularSnapshot(
    climate: selectClimate(climates),
    accessories: selectAccessories(accessories),
    camera: selectCamera(cameras),
    scenes: selectScenes(scenes),
    covers: selectCovers(covers),
  );
}

/// Parses the adapter's JSON string into a snapshot. Bad input yields
/// the empty snapshot, never a throw.
ModularSnapshot parseModularStates(dynamic value) {
  if (value is! String) return ModularSnapshot.empty;
  try {
    final decoded = jsonDecode(value);
    if (decoded is! List) return ModularSnapshot.empty;
    return normalizeModular(decoded.whereType<Map<String, dynamic>>().toList());
  } catch (e) {
    AppLog.warn('modular', 'modular states parse failed', e);
    return ModularSnapshot.empty;
  }
}

/// Thermostat step: 1°F, 0.5°C — matching the old face's up/down.
double temperatureStep(String temperatureUnit) =>
    temperatureUnit == '°F' ? 1.0 : 0.5;

/// Steps the target up or down, clamped to the entity's min/max when
/// reported, else the old face's fallback ranges. Returns null when
/// there is no target to step from.
double? steppedTarget(ClimateEntity climate, {required bool up}) {
  final target = climate.targetTemperature;
  if (target == null) return null;
  final step = temperatureStep(climate.temperatureUnit);
  var next = target + (up ? step : -step);
  // Avoid float dust from 0.5 steps (e.g. 21.499999).
  next = double.parse(next.toStringAsFixed(1));
  final min = climate.minTemperature;
  final max = climate.maxTemperature;
  if (min != null && max != null) {
    return next.clamp(min, max);
  }
  if (climate.temperatureUnit == '°F') {
    return next.clamp(40, 95);
  }
  return next.clamp(5, 35);
}

/// The toggle/lock control for an accessory, or null for a domain
/// with no control. Locks lock when unlocked and unlock when locked;
/// lights and fans toggle.
ModularControl? toggleControl(AccessoryEntity accessory) {
  switch (accessory.domain) {
    case 'light':
    case 'fan':
      return ModularControl(
        domain: accessory.domain,
        service: 'toggle',
        entityId: accessory.entityId,
      );
    case 'lock':
      return ModularControl(
        domain: 'lock',
        service: accessory.state == 'locked' ? 'unlock' : 'lock',
        entityId: accessory.entityId,
      );
    default:
      return null;
  }
}

/// Activating a scene is a single service call; scenes have no
/// toggle state to track.
ModularControl sceneControl(SceneEntity scene) => ModularControl(
      domain: 'scene',
      service: 'turn_on',
      entityId: scene.entityId,
    );

/// Open / close / stop for a cover. A moving cover gets a stop
/// control; a closed cover opens; anything else closes.
ModularControl coverControl(CoverEntity cover, String service) =>
    ModularControl(
      domain: 'cover',
      service: service,
      entityId: cover.entityId,
    );

ModularControl toggleCoverControl(CoverEntity cover) =>
    coverControl(cover, cover.isClosed ? 'open_cover' : 'close_cover');

/// The set_temperature control for a stepped target, or null when
/// the target is outside the entity's range.
ModularControl? temperatureControl(ClimateEntity climate, double target) {
  final min = climate.minTemperature;
  final max = climate.maxTemperature;
  if (min != null && max != null) {
    if (target < min || target > max) return null;
  } else if (climate.temperatureUnit == '°F') {
    if (target < 40 || target > 95) return null;
  } else {
    if (target < 5 || target > 35) return null;
  }
  return ModularControl(
    domain: 'climate',
    service: 'set_temperature',
    entityId: climate.entityId,
    temperature: target,
  );
}
