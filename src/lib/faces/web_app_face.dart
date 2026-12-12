import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../services/app_theme.dart';
import '../services/ha_activity.dart';
import '../services/settings_store.dart';
import '../services/web_app.dart';
import '../services/web_app_double_tap.dart';
import '../widgets/app_back_gestures.dart';
import '../widgets/web_view_host.dart';

/// A web app (Hermes, OpenClaw): another local web UI,
/// fullscreen, in its own WebView — the same shape as the
/// Home Assistant app. The platform cookie store keeps the
/// session, so a restart goes straight to the UI when a
/// session exists; sign-in happens on the UI's own page.
///
/// Exit: double-tap (or double-click) on an empty area goes
/// back, via [WebAppDoubleTapBridge]; taps on the page's own
/// controls are never intercepted. Until an address is saved
/// the app shows its address setup instead of a WebView.
class WebAppView extends StatefulWidget {
  const WebAppView({
    super.key,
    required this.spec,
    required this.url,
    this.setupInitialUrl,
    required this.settings,
    required this.onBack,
    required this.onActivity,
    this.active = true,
    required this.onUrlSaved,
    required this.onEditAddress,
    required this.onSettings,
  });

  final WebAppSpec spec;

  /// The saved address, or null for the setup state.
  final String? url;

  /// Prefilled in setup when returning from Change address.
  final String? setupInitialUrl;

  final SettingsStore settings;

  /// Back to wherever the app was opened from.
  final void Function() onBack;

  /// Page interaction counts as near, like the HA dashboard.
  final void Function() onActivity;

  /// Whether this web app is the uncovered destination. The
  /// Windows WebView window hides while another screen
  /// covers it.
  final bool active;

  /// An address was saved in setup; the shell reloads the
  /// web app configuration.
  final void Function(String url) onUrlSaved;

  /// Change-address: clear the saved address and return to
  /// setup, prefilled with the old address.
  final void Function() onEditAddress;

  /// Opens Settings (from the load-error screen).
  final void Function() onSettings;

  @override
  State<WebAppView> createState() => _WebAppViewState();
}

class _WebAppViewState extends State<WebAppView> {
  late final WebAppDoubleTapDetector _doubleTapDetector;
  final HaActivityThrottler _activityThrottler = HaActivityThrottler();

  @override
  void initState() {
    super.initState();
    _doubleTapDetector = WebAppDoubleTapDetector(
      onDoubleTap: () {
        if (mounted) widget.onBack();
      },
    );
  }

  void _onWebViewCreated(InAppWebViewController controller) {
    controller.addJavaScriptHandler(
      handlerName: WebAppDoubleTapBridge.handlerName,
      callback: (args) =>
          WebAppDoubleTapBridge.handle(_doubleTapDetector, args),
    );
    controller.addJavaScriptHandler(
      handlerName: HaActivityBridge.handlerName,
      callback: (_) {
        if (mounted && _activityThrottler.shouldReport()) {
          widget.onActivity();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.url;
    if (url == null || url.isEmpty) {
      return _WebAppSetup(
        spec: widget.spec,
        initialUrl: widget.setupInitialUrl,
        settings: widget.settings,
        onSaved: widget.onUrlSaved,
        onBack: widget.onBack,
      );
    }
    return WebViewHost(
      url: url,
      title: widget.spec.title,
      settings: widget.settings,
      active: widget.active,
      onClose: widget.onBack,
      onWebViewCreated: _onWebViewCreated,
      onLoadStop: (controller, loadedUrl) {
        controller.evaluateJavascript(
          source: WebAppDoubleTapBridge.installSource,
        );
        controller.evaluateJavascript(
          source: HaActivityBridge.installSource,
        );
      },
      errorActions: (retry) => [
        FilledButton(onPressed: retry, child: const Text('Retry')),
        const SizedBox(height: 8),
        TextButton(
          onPressed: widget.onSettings,
          child: const Text('Settings'),
        ),
        TextButton(
          onPressed: widget.onEditAddress,
          child: const Text('Change address'),
        ),
        TextButton(onPressed: widget.onBack, child: const Text('Back')),
      ],
    );
  }
}

/// Address setup for a web app with no saved address yet.
/// Saving never refuses a non-empty address: a bare host gets
/// `http://` prepended, and anything else is saved as typed —
/// reachability is the WebView's own load result, reported by
/// the app's error screen, so a temporarily-offline or
/// imperfect address can still be saved and fixed later.
class _WebAppSetup extends StatefulWidget {
  const _WebAppSetup({
    required this.spec,
    this.initialUrl,
    required this.settings,
    required this.onSaved,
    required this.onBack,
  });

  final WebAppSpec spec;
  final String? initialUrl;
  final SettingsStore settings;
  final void Function(String url) onSaved;
  final void Function() onBack;

  @override
  State<_WebAppSetup> createState() => _WebAppSetupState();
}

class _WebAppSetupState extends State<_WebAppSetup> {
  late final TextEditingController _urlController;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Prefilled with the same-computer default as real,
    // editable text (or the address being changed), so
    // only the host part needs editing.
    _urlController = TextEditingController(
      text: widget.initialUrl ?? widget.spec.defaultUrl,
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final prepared = prepareWebAppUrl(
      _urlController.text,
      title: widget.spec.title,
    );
    if (prepared.saved.isEmpty) {
      setState(() => _error = 'Enter a ${widget.spec.title} URL.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.settings.setWebAppUrl(widget.spec, prepared.saved);
      if (mounted) widget.onSaved(prepared.saved);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    return Scaffold(
      backgroundColor: palette.ground,
      body: Stack(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Connect to ${widget.spec.title}',
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Enter your ${widget.spec.title} address. '
                      "You'll sign in on ${widget.spec.title}'s "
                      'page next.',
                      style: TextStyle(color: palette.secondary),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _urlController,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _save(),
                      decoration: InputDecoration(
                        labelText: '${widget.spec.title} URL',
                        hintText: widget.spec.hintUrl,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.spec.addressHelp,
                      style: TextStyle(color: palette.secondary),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Save and continue'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 8,
            left: 8,
            child: AppBackButton(onBack: widget.onBack),
          ),
        ],
      ),
    );
  }
}
