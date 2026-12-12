import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import '_static_channel.dart';

const Map<String, SystemMouseCursor> _cursors = {
  'none': SystemMouseCursors.none,
  'basic': SystemMouseCursors.basic,
  'click': SystemMouseCursors.click,
  'forbidden': SystemMouseCursors.forbidden,
  'wait': SystemMouseCursors.wait,
  'progress': SystemMouseCursors.progress,
  'contextMenu': SystemMouseCursors.contextMenu,
  'help': SystemMouseCursors.help,
  'text': SystemMouseCursors.text,
  'verticalText': SystemMouseCursors.verticalText,
  'cell': SystemMouseCursors.cell,
  'precise': SystemMouseCursors.precise,
  'move': SystemMouseCursors.move,
  'grab': SystemMouseCursors.grab,
  'grabbing': SystemMouseCursors.grabbing,
  'noDrop': SystemMouseCursors.noDrop,
  'alias': SystemMouseCursors.alias,
  'copy': SystemMouseCursors.copy,
  'disappearing': SystemMouseCursors.disappearing,
  'allScroll': SystemMouseCursors.allScroll,
  'resizeLeftRight': SystemMouseCursors.resizeLeftRight,
  'resizeUpDown': SystemMouseCursors.resizeUpDown,
  'resizeUpLeftDownRight': SystemMouseCursors.resizeUpLeftDownRight,
  'resizeUpRightDownLeft': SystemMouseCursors.resizeUpRightDownLeft,
  'resizeUp': SystemMouseCursors.resizeUp,
  'resizeDown': SystemMouseCursors.resizeDown,
  'resizeLeft': SystemMouseCursors.resizeLeft,
  'resizeRight': SystemMouseCursors.resizeRight,
  'resizeUpLeft': SystemMouseCursors.resizeUpLeft,
  'resizeUpRight': SystemMouseCursors.resizeUpRight,
  'resizeDownLeft': SystemMouseCursors.resizeDownLeft,
  'resizeDownRight': SystemMouseCursors.resizeDownRight,
  'resizeColumn': SystemMouseCursors.resizeColumn,
  'resizeRow': SystemMouseCursors.resizeRow,
  'zoomIn': SystemMouseCursors.zoomIn,
  'zoomOut': SystemMouseCursors.zoomOut,
};

SystemMouseCursor _getCursorByName(String name) =>
    _cursors[name] ?? SystemMouseCursors.basic;

const MethodChannel _pluginChannel = IN_APP_WEBVIEW_STATIC_CHANNEL;

class CustomFlutterViewControllerValue {
  const CustomFlutterViewControllerValue({
    required this.isInitialized,
  });

  final bool isInitialized;

  CustomFlutterViewControllerValue copyWith({
    bool? isInitialized,
  }) {
    return CustomFlutterViewControllerValue(
      isInitialized: isInitialized ?? this.isInitialized,
    );
  }

  CustomFlutterViewControllerValue.uninitialized()
      : this(
          isInitialized: false,
        );
}

/// Controls a WebView and provides streams for various change events.
class CustomPlatformViewController
    extends ValueNotifier<CustomFlutterViewControllerValue> {
  Completer<void> _creatingCompleter = Completer<void>();
  int _textureId = 0;
  bool _isDisposed = false;

  Future<void> get ready => _creatingCompleter.future;

  late MethodChannel _methodChannel;
  late EventChannel _eventChannel;
  StreamSubscription? _eventStreamSubscription;

  final StreamController<SystemMouseCursor> _cursorStreamController =
      StreamController<SystemMouseCursor>.broadcast();

  /// A stream reflecting the current cursor style.
  Stream<SystemMouseCursor> get _cursor => _cursorStreamController.stream;

  // HA View patch: windowed hosting. The WebView child window
  // takes pointer input natively, so the widget's Listener
  // never sees it; the native side forwards down/up/cancel
  // for the focus timing below. Kind: 0 down, 1 up, 2 cancel.
  final StreamController<({int kind, double x, double y})>
      _pointerStreamController =
      StreamController<({int kind, double x, double y})>.broadcast();

  Stream<({int kind, double x, double y})> get _pointerEvents =>
      _pointerStreamController.stream;

  CustomPlatformViewController()
      : super(CustomFlutterViewControllerValue.uninitialized());

  /// Initializes the underlying platform view.
  Future<void> initialize(
      {Function(int id)? onPlatformViewCreated, dynamic arguments}) async {
    if (_isDisposed) {
      return;
    }
    _textureId = (await _pluginChannel.invokeMethod<int>(
        'createInAppWebView', arguments))!;

    _methodChannel =
        MethodChannel('com.pichillilorenzo/custom_platform_view_$_textureId');
    _eventChannel = EventChannel(
        'com.pichillilorenzo/custom_platform_view_${_textureId}_events');
    _eventStreamSubscription =
        _eventChannel.receiveBroadcastStream().listen((event) {
      final map = event as Map<dynamic, dynamic>;
      switch (map['type']) {
        case 'cursorChanged':
          _cursorStreamController.add(_getCursorByName(map['value']));
          break;
        case 'pointer':
          _pointerStreamController.add((
            kind: (map['kind'] as num?)?.toInt() ?? 2,
            x: (map['x'] as num?)?.toDouble() ?? 0,
            y: (map['y'] as num?)?.toDouble() ?? 0,
          ));
          break;
      }
    });

    _methodChannel.setMethodCallHandler((call) {
      throw MissingPluginException('Unknown method ${call.method}');
    });

    value = value.copyWith(isInitialized: true);

    _creatingCompleter.complete();

    onPlatformViewCreated?.call(_textureId);
  }

  @override
  Future<void> dispose() async {
    await _creatingCompleter.future;
    if (!_isDisposed) {
      _isDisposed = true;
      await _eventStreamSubscription?.cancel();
      await _pluginChannel.invokeMethod('dispose', {"id": _textureId});
    }
    super.dispose();
  }

  /// Limits the number of frames per second to the given value.
  Future<void> setFpsLimit([int? maxFps = 0]) async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    return _methodChannel.invokeMethod('setFpsLimit', maxFps);
  }





  /// Sets the surface size to the provided [size].
  Future<void> _setSize(Size size, double scaleFactor) async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    return _methodChannel
        .invokeMethod('setSize', [size.width, size.height, scaleFactor]);
  }

  /// HA View patch: move Win32 keyboard focus into the WebView
  /// (composition mode never does this on its own, so typing
  /// into web text fields went nowhere).
  Future<void> _moveFocus() async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    return _methodChannel.invokeMethod('moveFocus');
  }

  /// HA View patch: hand Win32 keyboard focus back to the
  /// Flutter view, so Flutter text fields receive keys again.
  Future<void> _releaseFocus() async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    return _methodChannel.invokeMethod('releaseFocus');
  }

  /// Sets the surface size to the provided [size].
  Future<void> _setPosition(Offset position, double scaleFactor) async {
    if (_isDisposed) {
      return;
    }
    assert(value.isInitialized);
    return _methodChannel
        .invokeMethod('setPosition', [position.dx, position.dy, scaleFactor]);
  }
}

class CustomPlatformView extends StatefulWidget {
  /// An optional scale factor. Defaults to [FlutterView.devicePixelRatio] for
  /// rendering in native resolution.
  /// Setting this to 1.0 will disable high-DPI support.
  /// This should only be needed to mimic old behavior before high-DPI support
  /// was available.
  final double? scaleFactor;

  /// The [FilterQuality] used for scaling the texture's contents.
  /// Defaults to [FilterQuality.none] as this renders in native resolution
  /// unless specifying a [scaleFactor].
  final FilterQuality filterQuality;

  final dynamic creationParams;

  final Function(int id)? onPlatformViewCreated;

  const CustomPlatformView(
      {this.creationParams,
      this.onPlatformViewCreated,
      this.scaleFactor,
      this.filterQuality = FilterQuality.none});

  @override
  _CustomPlatformViewState createState() => _CustomPlatformViewState();
}

class _CustomPlatformViewState extends State<CustomPlatformView>
    with WidgetsBindingObserver {
  final GlobalKey _key = GlobalKey();

  MouseCursor _cursor = SystemMouseCursors.basic;

  final _controller = CustomPlatformViewController();
  final _focusNode = FocusNode();

  // HA View patch: MoveFocus must not run while a pointer is
  // down. WebView2's internal window grabs Win32 focus and
  // mouse capture when focus moves mid-click, which wedges
  // the click before button-up — the field never receives
  // DOM focus and typing goes nowhere. Focus moves are
  // therefore deferred until the pointer comes up.
  bool _pointerDown = false;
  bool _moveFocusPending = false;

  // HA View patch: moving Win32 focus into the WebView makes
  // the Flutter view lose OS focus, and the framework parks
  // focus on the root scope in response -- which reports as
  // this node losing focus. Releasing Win32 focus then would
  // steal it straight back out of the WebView (on a tablet:
  // the touch keyboard appears, then immediately vanishes).
  // Track that the WebView is meant to hold the keyboard so
  // view-level focus parking does not trigger a release;
  // only a real node taking focus (a Flutter text field,
  // another WebView) releases it.
  bool _holdsKeyboard = false;

  void _moveFocusWhenPointerUp() {
    if (_pointerDown) {
      _moveFocusPending = true;
    } else {
      _holdsKeyboard = true;
      unawaited(_controller.ready.then((_) => _controller._moveFocus()));
    }
  }

  void _moveFocusNow() {
    _holdsKeyboard = true;
    unawaited(_controller._moveFocus());
  }

  StreamSubscription? _cursorSubscription;
  StreamSubscription? _pointerSubscription;

  @override
  void initState() {
    super.initState();

    _controller.initialize(
        onPlatformViewCreated: (id) {
          widget.onPlatformViewCreated?.call(id);
          setState(() {});
        },
        arguments: widget.creationParams);

    // Report initial surface size and widget position
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reportSurfaceSize();
      _reportWidgetPosition();
    });

    _cursorSubscription = _controller._cursor.listen((cursor) {
      setState(() {
        _cursor = cursor;
      });
    });

    // HA View patch: windowed hosting pointer notifications
    // drive the same focus timing as the Listener below (the
    // child window consumes the real input).
    _pointerSubscription = _controller._pointerEvents.listen((event) {
      switch (event.kind) {
        case 0:
          _onPointerDown();
        case 1:
          _onPointerUp();
        default:
          _onPointerCancel();
      }
    });

    WidgetsBinding.instance.addObserver(this);
  }

  // HA View patch: returning to the app window (alt-tab back)
  // gives Win32 focus to the Flutter view, not the WebView.
  // If this WebView still holds Flutter focus, move Win32
  // focus back into it so typing keeps working.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _holdsKeyboard) {
      unawaited(_controller.ready.then((_) => _controller._moveFocus()));
    }
  }

  // HA View patch: when the Flutter view regains OS focus
  // (alt-tab back, window activation) while the WebView is
  // meant to hold the keyboard, move Win32 focus back into
  // the WebView so typing resumes where it left off.
  @override
  void didChangeViewFocus(ViewFocusEvent event) {
    if (event.state == ViewFocusState.focused && _holdsKeyboard) {
      _moveFocusWhenPointerUp();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      focusNode: _focusNode,
      canRequestFocus: true,
      debugLabel: "flutter_inappwebview_windows_custom_platform_view",
      // HA View patch: Flutter focus alone never reaches the
      // WebView2 window in composition mode; move Win32 focus
      // with it, both ways. Gaining focus defers to pointer-up
      // (see _moveFocusWhenPointerUp); releasing is immediate.
      onFocusChange: (focused) {
        if (focused) {
          _moveFocusWhenPointerUp();
        } else {
          _moveFocusPending = false;
          // HA View patch: release only when a real node took
          // focus. When the view itself lost OS focus (because
          // MoveFocus handed it to the WebView), the framework
          // parks focus on a scope node; releasing then would
          // steal the keyboard back out of the WebView.
          final primary = FocusManager.instance.primaryFocus;
          if (primary != null && primary is! FocusScopeNode) {
            _holdsKeyboard = false;
            unawaited(
                _controller.ready.then((_) => _controller._releaseFocus()));
          }
        }
      },
      child: SizedBox.expand(key: _key, child: _buildInner()),
    );
  }

  Widget _buildInner() {
    return NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (notification) {
          _reportSurfaceSize();
          _reportWidgetPosition();
          return true;
        },
        child: SizeChangedLayoutNotifier(
            child: _controller.value.isInitialized
                ? Listener(
                    onPointerHover: (ev) {},
                    // HA View patch: windowed hosting. The
                    // WebView child window consumes pointer
                    // input natively (mouse, touch, scroll);
                    // nothing is forwarded. This Listener only
                    // remains as a fallback for the focus
                    // timing when the child window is hidden —
                    // the native pointer notifications drive it
                    // in the normal case.
                    onPointerDown: (ev) => _onPointerDown(),
                    onPointerUp: (ev) => _onPointerUp(),
                    onPointerCancel: (ev) => _onPointerCancel(),
                    child: MouseRegion(
                        cursor: _cursor,
                        // HA View patch: windowed hosting. The
                        // WebView renders in its own child
                        // window above this widget; there is no
                        // texture to paint.
                        child: const SizedBox.expand()),
                  )
                : const SizedBox()));
  }

  void _onPointerDown() {
    _pointerDown = true;
    _reportSurfaceSize();
    _reportWidgetPosition();

    if (!_focusNode.hasFocus) {
      _focusNode.requestFocus();
      Future.delayed(const Duration(milliseconds: 50), () {
        if (!_focusNode.hasFocus) {
          _focusNode.requestFocus();
        }
      });
    } else {
      // HA View patch: Flutter focus can outlive Win32 focus
      // (alt-tab, window activation); re-assert WebView
      // keyboard focus — after this tap completes, not
      // during it.
      _moveFocusPending = true;
    }
  }

  void _onPointerUp() {
    _pointerDown = false;
    // HA View patch: the click has completed; now it is safe
    // to move Win32 focus into the WebView (see
    // _moveFocusWhenPointerUp).
    if (_moveFocusPending && _focusNode.hasFocus) {
      _moveFocusPending = false;
      _moveFocusNow();
    }
  }

  void _onPointerCancel() {
    _pointerDown = false;
    if (_moveFocusPending && _focusNode.hasFocus) {
      _moveFocusPending = false;
      _moveFocusNow();
    }
  }

  void _reportSurfaceSize() async {
    final box = _key.currentContext?.findRenderObject() as RenderBox?;
    if (box != null) {
      await _controller.ready;
      unawaited(_controller._setSize(
          box.size, widget.scaleFactor ?? window.devicePixelRatio));
    }
  }

  void _reportWidgetPosition() async {
    final box = _key.currentContext?.findRenderObject() as RenderBox?;
    if (box != null) {
      await _controller.ready;
      final position = box.localToGlobal(Offset.zero);
      unawaited(_controller._setPosition(
          position, widget.scaleFactor ?? window.devicePixelRatio));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
    _cursorSubscription?.cancel();
    _pointerSubscription?.cancel();
    _controller.dispose();
    _focusNode.dispose();
  }
}
