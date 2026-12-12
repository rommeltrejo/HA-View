import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/home_modular_data.dart';

const sampleJson = '''
[
  {"entity_id":"climate.living_room","state":"heat","attributes":{
    "friendly_name":"Living Room","current_temperature":20.4,
    "temperature":21,"min_temp":15,"max_temp":25,
    "temperature_unit":"°C"}},
  {"entity_id":"climate.bedroom","state":"off","attributes":{
    "friendly_name":"Bedroom","current_temperature":18,
    "temperature":18,"temperature_unit":"°C"}},
  {"entity_id":"light.kitchen","state":"on","attributes":{
    "friendly_name":"Kitchen"}},
  {"entity_id":"lock.front_door","state":"locked","attributes":{
    "friendly_name":"Front Door"}},
  {"entity_id":"fan.office","state":"off","attributes":{
    "friendly_name":"Office"}},
  {"entity_id":"camera.front_door","state":"streaming","attributes":{
    "friendly_name":"Front Door","entity_picture":"/api/camera_proxy/1"}},
  {"entity_id":"camera.backyard","state":"idle","attributes":{
    "friendly_name":"Backyard"}},
  {"entity_id":"sensor.temperature","state":"20","attributes":{}},
  {"entity_id":"light.bad id","state":"on","attributes":{}},
  {"entity_id":"climate.no_temp","state":"heat","attributes":{}}
]
''';

void main() {
  test('parse selects first climate, sorted accessories, first camera', () {
    final snapshot = parseModularStates(sampleJson);
    expect(snapshot.available, isTrue);
    // Bedroom sorts before living room by entity id.
    expect(snapshot.climate?.entityId, 'climate.bedroom');
    expect(
      snapshot.accessories.map((a) => a.entityId),
      ['fan.office', 'light.kitchen', 'lock.front_door'],
    );
    expect(snapshot.camera?.entityId, 'camera.backyard');
    expect(snapshot.camera?.entityPicture, isNull);
  });

  test('parse drops invalid entities and bad input yields empty', () {
    final snapshot = parseModularStates(sampleJson);
    expect(
      snapshot.accessories.any((a) => a.entityId == 'light.bad id'),
      isFalse,
    );
    expect(snapshot.climate?.entityId, isNot('climate.no_temp'));
    expect(parseModularStates(null).available, isFalse);
    expect(parseModularStates('not json').available, isFalse);
    expect(parseModularStates('[]').available, isFalse);
  });

  test('accessories are capped at six, sorted by id', () {
    final states = List.generate(
      8,
      (i) => {
        'entity_id': 'light.room$i',
        'state': 'on',
        'attributes': <String, dynamic>{'friendly_name': 'Room $i'},
      },
    );
    final snapshot = normalizeModular(states);
    expect(snapshot.accessories.length, 6);
    expect(snapshot.accessories.first.entityId, 'light.room0');
  });

  test('state labels cover on/off and lock states', () {
    expect(stateLabelFor('on'), 'On');
    expect(stateLabelFor('off'), 'Off');
    expect(stateLabelFor('locked'), 'Locked');
    expect(stateLabelFor('unlocked'), 'Unlocked');
    expect(stateLabelFor('locking'), 'Locking…');
    expect(stateLabelFor('jammed'), 'Jammed');
    expect(stateLabelFor('streaming'), 'Streaming');
  });

  test('thermostat step is 0.5C and 1F, clamped to min/max', () {
    const celsius = ClimateEntity(
      entityId: 'climate.living_room',
      name: 'Living Room',
      state: 'heat',
      currentTemperature: 20,
      targetTemperature: 21,
      minTemperature: 15,
      maxTemperature: 25,
      temperatureUnit: '°C',
    );
    expect(steppedTarget(celsius, up: true), 21.5);
    expect(steppedTarget(celsius, up: false), 20.5);
    const atMax = ClimateEntity(
      entityId: 'climate.living_room',
      name: 'Living Room',
      state: 'heat',
      currentTemperature: 20,
      targetTemperature: 25,
      minTemperature: 15,
      maxTemperature: 25,
      temperatureUnit: '°C',
    );
    expect(steppedTarget(atMax, up: true), 25);
    const fahrenheit = ClimateEntity(
      entityId: 'climate.living_room',
      name: 'Living Room',
      state: 'heat',
      currentTemperature: 70,
      targetTemperature: 72,
      minTemperature: null,
      maxTemperature: null,
      temperatureUnit: '°F',
    );
    expect(steppedTarget(fahrenheit, up: true), 73);
    expect(steppedTarget(fahrenheit, up: false), 71);
    const fahrenheitAtFloor = ClimateEntity(
      entityId: 'climate.living_room',
      name: 'Living Room',
      state: 'heat',
      currentTemperature: 40,
      targetTemperature: 40,
      minTemperature: null,
      maxTemperature: null,
      temperatureUnit: '°F',
    );
    expect(steppedTarget(fahrenheitAtFloor, up: false), 40);
    const noTarget = ClimateEntity(
      entityId: 'climate.living_room',
      name: 'Living Room',
      state: 'heat',
      currentTemperature: 20,
      targetTemperature: null,
      minTemperature: null,
      maxTemperature: null,
      temperatureUnit: '°C',
    );
    expect(steppedTarget(noTarget, up: true), isNull);
  });

  test('toggle controls: lights/fans toggle, locks flip by state', () {
    const light = AccessoryEntity(
      entityId: 'light.kitchen',
      domain: 'light',
      name: 'Kitchen',
      state: 'on',
      stateLabel: 'On',
    );
    expect(toggleControl(light)?.service, 'toggle');
    const locked = AccessoryEntity(
      entityId: 'lock.front_door',
      domain: 'lock',
      name: 'Front Door',
      state: 'locked',
      stateLabel: 'Locked',
    );
    expect(toggleControl(locked)?.service, 'unlock');
    const unlocked = AccessoryEntity(
      entityId: 'lock.front_door',
      domain: 'lock',
      name: 'Front Door',
      state: 'unlocked',
      stateLabel: 'Unlocked',
    );
    expect(toggleControl(unlocked)?.service, 'lock');
  });

  test('temperature control rejects out-of-range targets', () {
    const climate = ClimateEntity(
      entityId: 'climate.living_room',
      name: 'Living Room',
      state: 'heat',
      currentTemperature: 20,
      targetTemperature: 21,
      minTemperature: 15,
      maxTemperature: 25,
      temperatureUnit: '°C',
    );
    expect(temperatureControl(climate, 22)?.temperature, 22);
    expect(temperatureControl(climate, 26), isNull);
    expect(temperatureControl(climate, 14), isNull);
  });
}
