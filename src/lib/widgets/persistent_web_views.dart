import 'package:flutter/material.dart';

/// The persistent web-view stack: the Home Assistant WebView
/// plus one WebView per enabled web app (Hermes, OpenClaw),
/// all kept mounted for the whole session so returning to one
/// is instant and its sign-in stays alive.
///
/// Exactly one web view is visible at a time — [activeId]:
/// `'ha'` for Home Assistant, a web app id (`'hermes'`,
/// `'openclaw'`), or null when a foreground screen (Home, the
/// Apps Drawer, Settings) covers the stack. Inactive web apps
/// are [Offstage] and pointer-transparent: mounted WebViews
/// later in a plain [Stack] paint above earlier ones, so
/// without this the last-mounted web app covered Home
/// Assistant whenever HA was opened after it (reported
/// 2026-12-07: open Hermes, close it, Home Assistant shows
/// the Hermes site).
class PersistentWebViews extends StatelessWidget {
  const PersistentWebViews({
    super.key,
    required this.haChild,
    required this.webApps,
    required this.activeId,
    required this.foreground,
  });

  /// The Home Assistant WebView, or null before an HA address
  /// exists. Always the stack's first child; the foreground
  /// covers it whenever another screen is on top.
  final Widget? haChild;

  /// Mounted web app views, keyed by web app id.
  final List<({String id, Widget child})> webApps;

  /// `'ha'`, a web app id, or null when [foreground] covers
  /// the stack.
  final String? activeId;

  /// The covering foreground (backdrop + current screen), or
  /// null when the active web view is uncovered.
  final Widget? foreground;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ?haChild,
        for (final webApp in webApps)
          Offstage(
            key: ValueKey('persistent-webview-${webApp.id}'),
            offstage: webApp.id != activeId,
            child: IgnorePointer(
              ignoring: webApp.id != activeId,
              child: webApp.child,
            ),
          ),
        if (foreground != null) Positioned.fill(child: foreground!),
      ],
    );
  }
}
