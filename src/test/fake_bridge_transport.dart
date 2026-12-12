import 'dart:convert';

import 'package:ha_view/services/ha_bridge.dart';
import 'package:ha_view/services/ha_states_store.dart';

/// A [HaBridgeTransport] fake: records evaluated scripts and
/// lets tests inject bridge messages (snapshots, deltas,
/// responses, subscription events) exactly as the page would.
class FakeBridgeTransport implements HaBridgeTransport {
  final List<String> scripts = [];
  void Function(String json)? _handler;

  @override
  Future<void> evaluate(String script) async {
    scripts.add(script);
  }

  @override
  void setMessageHandler(void Function(String json) handler) {
    _handler = handler;
  }

  void inject(Map<String, dynamic> message) {
    _handler!(jsonEncode(message));
  }

  void injectSnapshot(
    List<Map<String, dynamic>> states, {
    bool? darkMode,
  }) {
    inject({'type': 'snapshot', 'states': states, 'darkMode': darkMode});
  }

  void injectStateChanged(String entityId, Map<String, dynamic>? newState) {
    inject({
      'type': 'state_changed',
      'entityId': entityId,
      'newState': newState,
    });
  }

  void injectMeta({required bool connected, bool? darkMode}) {
    inject({'type': 'meta', 'connected': connected, 'darkMode': darkMode});
  }

  /// The id of the most recent bridge call to [fn]
  /// (`request`, `callApi`, `callService`, `snapshot`,
  /// `subscribe`).
  int lastRequestId(String fn) {
    final pattern = RegExp('__haViewBridge\\.$fn\\((\\d+)');
    for (final script in scripts.reversed) {
      final match = pattern.firstMatch(script);
      if (match != null) return int.parse(match.group(1)!);
    }
    throw StateError('no $fn call recorded');
  }

  void respond(int id, Object? result) {
    inject({'type': 'response', 'id': id, 'result': result});
  }

  void respondError(int id, String error) {
    inject({'type': 'response', 'id': id, 'error': error});
  }

  void respondLast(String fn, Object? result) {
    respond(lastRequestId(fn), result);
  }

  void failLast(String fn, String error) {
    respondError(lastRequestId(fn), error);
  }

  void subscriptionMessage(int id, Object? message) {
    inject({'type': 'subscription', 'id': id, 'message': message});
  }

  void subscriptionError(int id, String error) {
    inject({'type': 'subscription_error', 'id': id, 'error': error});
  }

  String scriptContaining(String needle) {
    return scripts.lastWhere(
      (s) => s.contains(needle),
      orElse: () => '',
    );
  }

  int countScripts(String needle) {
    return scripts.where((s) => s.contains(needle)).length;
  }
}

/// A bridge wired to a fake transport with a stub script.
Future<HaBridge> testBridge(
  FakeBridgeTransport transport,
  HaStatesStore store, {
  Duration requestTimeout = const Duration(seconds: 5),
}) async {
  final bridge = HaBridge(
    store: store,
    transport: transport,
    scriptLoader: () async => '// test bridge script',
    requestTimeout: requestTimeout,
  );
  await bridge.attach();
  return bridge;
}

/// One HA state map in bridge shape.
Map<String, dynamic> haState(
  String entityId,
  String state, [
  Map<String, dynamic> attributes = const {},
]) {
  return {
    'entity_id': entityId,
    'state': state,
    'attributes': attributes,
    'last_changed': '2030-01-01T00:00:00+00:00',
    'last_updated': '2030-01-01T00:00:00+00:00',
  };
}
