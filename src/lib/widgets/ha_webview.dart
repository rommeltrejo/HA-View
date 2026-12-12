import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// The app's single WebView, behind one widget so a future Linux
/// implementation can plug in here without touching the faces.
///
/// Today this is flutter_inappwebview (Android, Windows WebView2, macOS,
/// iOS). Linux has no flutter_inappwebview implementation yet, so a
/// Linux build is explicitly out of 0.0.1; when one lands (e.g. a
/// WPE-based implementation), it slots in behind this widget and the
/// faces stay untouched.
class HaWebView extends StatefulWidget {
  const HaWebView({
    super.key,
    required this.initialUrl,
    this.visible = true,
    this.onWebViewCreated,
    this.onLoadStart,
    this.onLoadStop,
    this.onLoadError,
    this.onTrustChallenge,
  });

  final String initialUrl;

  /// Whether the web content is on stage. On Windows the
  /// WebView is a real child window that paints above
  /// Flutter, so hiding is explicit: the host sets this
  /// false whenever a Flutter screen (loading, error,
  /// dialog, another destination) covers the WebView. On
  /// other platforms the platform view follows the widget
  /// tree and this is a no-op.
  final bool visible;

  final void Function(InAppWebViewController controller)? onWebViewCreated;

  final void Function(InAppWebViewController controller, WebUri? url)?
  onLoadStart;

  final void Function(InAppWebViewController controller, WebUri? url)?
  onLoadStop;

  /// Fired for main-frame load errors only, with a plain-language
  /// description (see [describeLoadError]). Subresource errors —
  /// a failed image, a dropped socket, an aborted redirect hop —
  /// are not load failures and never reach this callback: a page
  /// whose main document arrives is a loaded page, whatever its
  /// subresources do.
  final void Function(
    InAppWebViewController controller,
    WebUri? url,
    String description,
  )?
  onLoadError;

  /// Server-trust (certificate) challenges. The challenge arrives as
  /// a [URLAuthenticationChallenge] (the concrete runtime type is its
  /// [ServerTrustChallenge] subclass). Return PROCEED for allowed
  /// hosts, CANCEL otherwise. The caller owns the allow dialog and the
  /// persisted per-host allow list.
  final Future<ServerTrustAuthResponse?> Function(
    InAppWebViewController controller,
    URLAuthenticationChallenge challenge,
  )?
  onTrustChallenge;

  @override
  State<HaWebView> createState() => _HaWebViewState();
}

class _HaWebViewState extends State<HaWebView> {
  InAppWebViewController? _controller;
  bool? _appliedVisible;

  void _applyVisible() {
    if (defaultTargetPlatform != TargetPlatform.windows) return;
    final controller = _controller;
    if (controller == null) return;
    final visible = widget.visible;
    if (_appliedVisible == visible) return;
    _appliedVisible = visible;
    final viewId = controller.getViewId();
    if (viewId == null) return;
    unawaited(
      MethodChannel(
        'com.pichillilorenzo/custom_platform_view_$viewId',
      ).invokeMethod<void>('setVisible', visible).catchError((_) {}),
    );
  }

  @override
  void didUpdateWidget(HaWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _applyVisible();
  }

  @override
  Widget build(BuildContext context) {
    return InAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(widget.initialUrl)),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        // The HA frontend needs DOM storage, and camera feeds need
        // media playback without an extra tap.
        domStorageEnabled: true,
        mediaPlaybackRequiresUserGesture: false,
      ),
      onWebViewCreated: (controller) {
        _controller = controller;
        _appliedVisible = null;
        _applyVisible();
        widget.onWebViewCreated?.call(controller);
      },
      onLoadStart: widget.onLoadStart,
      onLoadStop: widget.onLoadStop,
      onReceivedError: (controller, request, error) {
        // Only the main document's failure is a load failure.
        // Subresource errors fire here too (and aborted redirect
        // hops report as errors before the real page arrives);
        // forwarding those would kill pages that are loading fine.
        if (request.isForMainFrame ?? false) {
          widget.onLoadError?.call(
            controller,
            request.url,
            describeLoadError(error.description),
          );
        }
      },
      onReceivedHttpError: (controller, request, errorResponse) {
        // A main-frame HTTP error (404, 500…) is a load
        // failure too — without this the page renders blank
        // and nothing says why.
        final status = errorResponse.statusCode ?? 0;
        if ((request.isForMainFrame ?? false) && status >= 400) {
          widget.onLoadError?.call(
            controller,
            request.url,
            'The page answered with error $status.',
          );
        }
      },
      onReceivedServerTrustAuthRequest: widget.onTrustChallenge,
    );
  }
}

/// Turns a WebView network error (`net::ERR_…`) into a sentence a
/// person can act on, keeping the raw code for diagnosis.
String describeLoadError(String description) {
  final code = description.trim();
  final plain = switch (code) {
    'net::ERR_CONNECTION_REFUSED' =>
      'The server refused the connection. Check it is running and '
          'listening on this address (not only on its own computer).',
    'net::ERR_NAME_NOT_RESOLVED' =>
      'That host name could not be found. Check the address.',
    'net::ERR_CONNECTION_TIMED_OUT' || 'net::ERR_TIMED_OUT' =>
      'The connection timed out. Check the address and that the '
          'server is reachable from this computer.',
    'net::ERR_ADDRESS_UNREACHABLE' || 'net::ERR_NETWORK_UNREACHABLE' =>
      'That address is unreachable from this computer.',
    'net::ERR_CONNECTION_RESET' ||
    'net::ERR_CONNECTION_CLOSED' => 'The server closed the connection.',
    'net::ERR_ABORTED' => 'The load was interrupted.',
    _ => null,
  };
  if (plain == null) return code;
  return '$plain ($code)';
}
