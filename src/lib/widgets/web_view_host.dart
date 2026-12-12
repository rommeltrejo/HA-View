import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../services/settings_store.dart';
import 'ha_webview.dart';

/// The one WebView host for every fullscreen web UI (Home
/// Assistant, Hermes, OpenClaw): owns the load lifecycle —
/// loading state, the no-answer watchdog, the first-load
/// error screen, retry, and the certificate allow dialog —
/// so the faces only supply their page bridges and error
/// actions.
///
/// The WebView stays mounted under the error overlay: a load
/// error can be a redirect hop that aborted on its way to a
/// page that then arrives, and onLoadStop clears the error.
/// Unmounting on the first error would kill that recovery.
/// Only a failed first load is an app failure; errors after
/// a page has loaded are not.
class WebViewHost extends StatefulWidget {
  const WebViewHost({
    super.key,
    required this.url,
    required this.title,
    required this.settings,
    required this.onWebViewCreated,
    required this.onLoadStop,
    required this.errorActions,
    this.showLoading = true,
    this.active = true,
    this.onClose,
  });

  final String url;

  /// App name for the loading and error screens
  /// ('Home Assistant', 'Hermes', 'OpenClaw').
  final String title;

  /// Owns the persisted per-host certificate allow list.
  final SettingsStore settings;

  final void Function(InAppWebViewController controller) onWebViewCreated;

  /// Extra work on every full page load (bridge installs).
  /// The host updates its own load state around this call.
  final void Function(InAppWebViewController controller, WebUri? url)
  onLoadStop;

  /// Buttons under the error message; [retry] reloads.
  final List<Widget> Function(VoidCallback retry) errorActions;

  /// Show a loading screen until the first page finishes
  /// (web apps). The HA dashboard shows its own splash, so
  /// the HA face leaves this off.
  final bool showLoading;

  /// Whether this web view is the uncovered destination.
  /// On Windows the WebView is a real child window above
  /// Flutter, so an inactive host hides it explicitly.
  final bool active;

  /// Dismisses the sheet (back to wherever it was opened
  /// from). Null hides the sheet header.
  final VoidCallback? onClose;

  @override
  State<WebViewHost> createState() => _WebViewHostState();
}

class _WebViewHostState extends State<WebViewHost> {
  Set<String> _allowedHosts = {};
  bool _hasLoaded = false;
  String? _loadError;
  bool _loading = true;
  bool _trustDialogOpen = false;
  int _retryNonce = 0;

  /// Fires when a load never answers (a dropped connection
  /// raises no error event), so a dead address lands on the
  /// error screen instead of hanging black forever.
  Timer? _loadWatchdog;

  static const _loadTimeout = Duration(seconds: 25);

  @override
  void initState() {
    super.initState();
    _loadAllowedHosts();
    _armLoadWatchdog();
  }

  @override
  void didUpdateWidget(WebViewHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _hasLoaded = false;
      _loadError = null;
      _loading = true;
      _armLoadWatchdog();
    }
  }

  @override
  void dispose() {
    _loadWatchdog?.cancel();
    super.dispose();
  }

  void _armLoadWatchdog() {
    _loadWatchdog?.cancel();
    _loadWatchdog = Timer(_loadTimeout, () {
      if (mounted && !_hasLoaded && _loadError == null) {
        setState(() {
          _loading = false;
          _loadError =
              'No answer from ${widget.url}. Check '
              'the address, and that ${widget.title} is '
              'running.';
        });
      }
    });
  }

  Future<void> _loadAllowedHosts() async {
    final hosts = await widget.settings.getAllowedHosts();
    if (mounted) {
      setState(() => _allowedHosts = hosts);
    }
  }

  Future<ServerTrustAuthResponse?> _onTrustChallenge(
    InAppWebViewController controller,
    URLAuthenticationChallenge challenge,
  ) async {
    final host = challenge.protectionSpace.host;
    if (_allowedHosts.contains(host)) {
      return ServerTrustAuthResponse(
        action: ServerTrustAuthResponseAction.PROCEED,
      );
    }
    if (!mounted || _trustDialogOpen) {
      return ServerTrustAuthResponse(
        action: ServerTrustAuthResponseAction.CANCEL,
      );
    }
    _trustDialogOpen = true;
    final allow = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Certificate not trusted'),
        content: Text(
          'The certificate for $host is not trusted. Allow this host?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Allow'),
          ),
        ],
      ),
    );
    _trustDialogOpen = false;
    if (!mounted) {
      return ServerTrustAuthResponse(
        action: ServerTrustAuthResponseAction.CANCEL,
      );
    }
    if (allow == true) {
      await widget.settings.addAllowedHost(host);
      if (mounted) {
        setState(() => _allowedHosts = {..._allowedHosts, host});
      }
      return ServerTrustAuthResponse(
        action: ServerTrustAuthResponseAction.PROCEED,
      );
    }
    return ServerTrustAuthResponse(
      action: ServerTrustAuthResponseAction.CANCEL,
    );
  }

  void _onLoadError(
    InAppWebViewController controller,
    WebUri? url,
    String description,
  ) {
    if (!_hasLoaded && mounted) {
      _loadWatchdog?.cancel();
      setState(() {
        _loading = false;
        _loadError = description;
      });
    }
  }

  void _retry() {
    setState(() {
      _loadError = null;
      _hasLoaded = false;
      _loading = true;
      _retryNonce++;
    });
    _armLoadWatchdog();
  }

  bool get _overlayShowing =>
      (widget.showLoading && _loading) ||
      (_loadError != null && !_hasLoaded) ||
      _trustDialogOpen;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(
        children: [
          if (widget.onClose != null)
            WebSheetHeader(title: widget.title, onClose: widget.onClose!),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return Stack(
        children: [
          HaWebView(
            visible: widget.active && !_overlayShowing,
            // A new key per URL (and per retry) forces a fresh
            // WebView after an address change or a failed load.
            key: ValueKey('${widget.url}#$_retryNonce'),
            initialUrl: widget.url,
            onWebViewCreated: widget.onWebViewCreated,
            onLoadStart: (controller, startedUrl) {
              if (mounted && !_hasLoaded) {
                setState(() => _loading = true);
              }
            },
            onLoadStop: (controller, loadedUrl) {
              widget.onLoadStop(controller, loadedUrl);
              _loadWatchdog?.cancel();
              if (mounted) {
                setState(() {
                  _hasLoaded = true;
                  _loading = false;
                  _loadError = null;
                });
              }
            },
            onLoadError: _onLoadError,
            onTrustChallenge: _onTrustChallenge,
          ),
          if (widget.showLoading && _loading)
            ColoredBox(
              color: Colors.black,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Colors.white),
                    const SizedBox(height: 16),
                    Text(
                      'Loading ${widget.title}…',
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.url,
                      style: const TextStyle(color: Colors.white54),
                    ),
                  ],
                ),
              ),
            ),
          if (_loadError != null && !_hasLoaded)
            ColoredBox(
              color: Colors.black,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.cloud_off,
                        color: Colors.white70,
                        size: 48,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "Couldn't load ${widget.title}",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _loadError!,
                        style: const TextStyle(color: Colors.white70),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                    ...widget.errorActions(_retry),
                    ],
                  ),
                ),
              ),
            ),
        ],
    );
  }
}

/// The sheet header over a web destination, Apple-style: a
/// grabber handle, the app name, and a circular close button.
/// Dragging the header down dismisses the sheet, like an iOS
/// sheet. The header is Flutter-painted and the web window
/// sits below it, so the close button is always reachable
/// even though the web window paints above Flutter content.
class WebSheetHeader extends StatefulWidget {
  const WebSheetHeader({super.key, required this.title, required this.onClose});

  final String title;
  final VoidCallback onClose;

  @override
  State<WebSheetHeader> createState() => _WebSheetHeaderState();
}

class _WebSheetHeaderState extends State<WebSheetHeader> {
  double _dragDistance = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) => _dragDistance = 0,
      onVerticalDragUpdate: (details) {
        _dragDistance += details.delta.dy;
        if (_dragDistance > 56) widget.onClose();
      },
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) > 250) widget.onClose();
      },
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.black,
          border: Border(
            bottom: BorderSide(color: Colors.white12),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2.5),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Semantics(
                  container: true,
                  button: true,
                  label: 'Close ${widget.title}',
                  child: Material(
                    color: Colors.white10,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: widget.onClose,
                      child: const SizedBox(
                        width: 36,
                        height: 36,
                        child: Icon(
                          Icons.close,
                          size: 19,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
