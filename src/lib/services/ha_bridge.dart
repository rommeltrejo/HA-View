import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'app_log.dart';
import 'ha_states_store.dart';

/// How the bridge reaches the page. The production transport
/// wraps the HA WebView controller; tests use a fake that
/// records scripts and injects bridge messages.
abstract class HaBridgeTransport {
  Future<void> evaluate(String script);
  void setMessageHandler(void Function(String json) handler);
}

class WebViewBridgeTransport implements HaBridgeTransport {
  WebViewBridgeTransport(this._controller);

  final InAppWebViewController _controller;

  @override
  Future<void> evaluate(String script) async {
    await _controller.evaluateJavascript(source: script);
  }

  @override
  void setMessageHandler(void Function(String json) handler) {
    _controller.addJavaScriptHandler(
      handlerName: 'haViewBridge',
      callback: (args) {
        if (args.isNotEmpty && args.first is String) {
          handler(args.first as String);
        }
      },
    );
  }
}

/// A bridge request failed: HA not connected, HA returned an
/// error, or the request timed out. Callers keep their last
/// good data on this — it is a no-answer, never an empty answer.
class HaBridgeException implements Exception {
  HaBridgeException(this.message);

  final String message;

  @override
  String toString() => 'HaBridgeException: $message';
}

/// The Dart side of `assets/ha_bridge.js`: one bridge per HA
/// WebView session. Feeds [HaStatesStore] from snapshot +
/// `state_changed` pushes and carries requests (callWS,
/// callApi, callService, subscriptions, camera snapshots) back
/// over the same signed-in frontend session.
class HaBridge {
  HaBridge({
    required this.store,
    required this.transport,
    Future<String> Function()? scriptLoader,
    this.requestTimeout = const Duration(seconds: 30),
  }) : _scriptLoader =
           scriptLoader ?? (() => rootBundle.loadString('assets/ha_bridge.js'));

  final HaStatesStore store;
  final HaBridgeTransport transport;
  final Duration requestTimeout;
  final Future<String> Function() _scriptLoader;

  int _nextId = 1;
  final Map<int, Completer<dynamic>> _pending = {};
  final Map<int, StreamController<dynamic>> _subscriptions = {};
  bool _detached = false;

  /// Registers the message handler and injects the bridge
  /// script. Safe before the page finishes loading: the script
  /// retries internally until the signed-in frontend appears.
  Future<void> attach() async {
    transport.setMessageHandler(_onMessage);
    await _inject();
  }

  /// Re-injects after a full page load (the script guards
  /// against double-install within one document).
  Future<void> onPageLoaded() => _inject();

  Future<void> _inject() async {
    if (_detached) return;
    try {
      final script = await _scriptLoader();
      await transport.evaluate(script);
    } catch (e) {
      AppLog.error('ha-bridge', 'bridge injection failed', e);
    }
  }

  void detach() {
    _detached = true;
    for (final completer in _pending.values) {
      if (!completer.isCompleted) {
        completer.completeError(HaBridgeException('detached'));
      }
    }
    _pending.clear();
    for (final controller in _subscriptions.values) {
      controller.close();
    }
    _subscriptions.clear();
    unawaited(
      transport
        .evaluate('window.__haViewBridge && window.__haViewBridge.detach();')
        .catchError((Object e) {
            AppLog.warn('ha-bridge', 'detach evaluate failed', e);
          }),
    );
    store.markDisconnected();
  }

  /// HA WebSocket request (`hass.connection.sendMessagePromise`),
  /// e.g. `{type: 'todo/item/list', entity_id: ...}`.
  Future<dynamic> request(Map<String, dynamic> message) {
    return _call('request', [_nextId, jsonEncode(jsonEncode(message))]);
  }

  /// HA REST request through the frontend session
  /// (`hass.callApi`), e.g. `callApi('GET', 'calendars')`.
  Future<dynamic> callApi(String method, String path, [Object? data]) {
    return _call('callApi', [
      _nextId,
      jsonEncode(method),
      jsonEncode(path),
      jsonEncode(data == null ? null : jsonEncode(data)),
    ]);
  }

  /// HA service call (`hass.callService`). With
  /// [returnResponse], resolves to the service response.
  Future<dynamic> callService(
    String domain,
    String service, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? target,
    bool returnResponse = false,
  }) {
    return _call('callService', [
      _nextId,
      jsonEncode(domain),
      jsonEncode(service),
      jsonEncode(jsonEncode(data ?? const {})),
      jsonEncode(target == null ? null : jsonEncode(target)),
      returnResponse ? 'true' : 'false',
    ]);
  }

  /// HA WebSocket subscription (`hass.connection.subscribeMessage`),
  /// e.g. weather forecasts. Cancelling the stream unsubscribes.
  Stream<dynamic> subscribe(Map<String, dynamic> message) {
    final id = _nextId++;
    late StreamController<dynamic> controller;
    controller = StreamController<dynamic>.broadcast(
      onCancel: () {
        _subscriptions.remove(id);
        unawaited(
          transport
            .evaluate('window.__haViewBridge.unsubscribe($id);')
            .catchError((Object e) {
                AppLog.warn('ha-bridge', 'unsubscribe failed', e);
              }),
        );
      },
    );
    _subscriptions[id] = controller;
    unawaited(
      transport
        .evaluate(
            'window.__haViewBridge.subscribe($id, '
            '${jsonEncode(jsonEncode(message))});',
          )
        .catchError((Object e) {
            AppLog.warn('ha-bridge', 'subscribe evaluate failed', e);
            if (!controller.isClosed) {
              controller.addError(HaBridgeException('subscribe failed'));
            }
          }),
    );
    return controller.stream;
  }

  /// Fetches a camera thumbnail inside the page (same-origin
  /// session), downscaled to a JPEG data URL. Null when the
  /// fetch fails; callers keep the last good thumbnail.
  Future<String?> fetchSnapshot(String pictureUrl) async {
    try {
      final result = await _call('snapshot', [
        _nextId,
        jsonEncode(pictureUrl),
      ]);
      return result is String ? result : null;
    } on HaBridgeException catch (e) {
      AppLog.warn('ha-bridge', 'snapshot fetch failed', e);
      return null;
    }
  }

  Future<dynamic> _call(String fn, List<Object> args) {
    final id = args.first as int;
    _nextId++;
    final completer = Completer<dynamic>();
    _pending[id] = completer;
    final script =
        'window.__haViewBridge.$fn(${args.join(', ')});';
    unawaited(
      transport.evaluate(script).catchError((Object e) {
        _pending.remove(id);
        if (!completer.isCompleted) {
          completer.completeError(HaBridgeException('evaluate failed: $e'));
        }
      }),
    );
    return completer.future.timeout(
      requestTimeout,
      onTimeout: () {
        _pending.remove(id);
        throw HaBridgeException('request timed out');
      },
    );
  }

  void _onMessage(String json) {
    Map<String, dynamic> message;
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map) return;
      message = decoded.cast<String, dynamic>();
    } catch (e) {
      AppLog.warn('ha-bridge', 'unparseable bridge message', e);
      return;
    }
    switch (message['type']) {
      case 'snapshot':
        final states = message['states'];
        store.applySnapshot(
          states is List ? states : const [],
          darkMode: message['darkMode'] is bool
              ? message['darkMode'] as bool
              : null,
        );
      case 'state_changed':
        final entityId = message['entityId'];
        if (entityId is String) {
          final newState = message['newState'];
          store.applyStateChanged(
            entityId,
            newState is Map ? newState.cast<String, dynamic>() : null,
          );
        }
      case 'meta':
        store.applyMeta(
          connected: message['connected'] == true,
          darkMode: message['darkMode'] is bool
              ? message['darkMode'] as bool
              : null,
        );
      case 'response':
        final id = message['id'];
        if (id is int) {
          final completer = _pending.remove(id);
          if (completer == null || completer.isCompleted) return;
          final error = message['error'];
          if (error != null) {
            completer.completeError(HaBridgeException('$error'));
          } else {
            completer.complete(message['result']);
          }
        }
      case 'subscription':
        final id = message['id'];
        if (id is int) {
          _subscriptions[id]?.add(message['message']);
        }
      case 'subscription_error':
        final id = message['id'];
        if (id is int) {
          _subscriptions[id]?.addError(
            HaBridgeException('${message['error']}'),
          );
        }
      case 'log':
        AppLog.warn('ha-bridge-js', '${message['message']}');
    }
  }
}
