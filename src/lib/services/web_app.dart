import 'ha_probe.dart';

/// A web app: a full-screen WebView app beside Home Assistant,
/// showing another local web UI (Hermes, OpenClaw). Web apps
/// are app-only — they live in the Apps Drawer, never in Home
/// swipe — and each is opt-in: Settings carries an enable
/// switch and an address field per app, and the drawer entry
/// exists only while the app is enabled.
///
/// Sign-in happens on the web UI's own page inside the WebView,
/// exactly like Home Assistant; the app stores no credentials,
/// only the address. The platform cookie store keeps the
/// session across restarts.
class WebAppSpec {
  const WebAppSpec({
    required this.id,
    required this.title,
    required this.enabledKey,
    required this.urlKey,
    required this.hintUrl,
    required this.defaultUrl,
    required this.addressHelp,
  });

  /// Drawer/navigation id ('hermes', 'openclaw').
  final String id;

  /// Display name ('Hermes', 'OpenClaw').
  final String title;

  /// SharedPreferences keys (owned by SettingsStore's key list).
  final String enabledKey;
  final String urlKey;

  /// Example address shown in the setup field.
  final String hintUrl;

  /// Real text prefilled in the address field while no
  /// address is saved, so only the host part needs editing —
  /// the same-computer form, editable in place.
  final String defaultUrl;

  /// One-line address guidance under the Settings field:
  /// the UI's usual port, and the same-computer form.
  final String addressHelp;
}

const WebAppSpec hermesWebApp = WebAppSpec(
  id: 'hermes',
  title: 'Hermes',
  enabledKey: 'hermesEnabled',
  urlKey: 'hermesUrl',
  hintUrl: 'http://192.168.1.10:9119',
  defaultUrl: 'http://127.0.0.1:9119',
  addressHelp: 'The Hermes web UI usually runs on port 9119. '
      'On the same computer as HA View, use '
      'http://127.0.0.1:9119.',
);

const WebAppSpec openClawWebApp = WebAppSpec(
  id: 'openclaw',
  title: 'OpenClaw',
  enabledKey: 'openclawEnabled',
  urlKey: 'openclawUrl',
  hintUrl: 'http://192.168.1.10:18789',
  defaultUrl: 'http://127.0.0.1:18789',
  addressHelp: 'The OpenClaw Control UI usually runs on '
      'port 18789. On the same computer as HA View, use '
      'http://127.0.0.1:18789.',
);

/// Every web app, in drawer order.
const List<WebAppSpec> webAppSpecs = [hermesWebApp, openClawWebApp];

WebAppSpec? webAppSpecById(String id) {
  for (final spec in webAppSpecs) {
    if (spec.id == id) return spec;
  }
  return null;
}

/// A web app's saved configuration.
class WebAppConfig {
  const WebAppConfig({required this.enabled, required this.url});

  final bool enabled;

  /// The saved address, or null when none is saved yet.
  final String? url;

  bool get hasUrl => url != null && url!.isNotEmpty;
}

/// Validates a web app address: an HTTP or HTTPS URL with a
/// host and no embedded credentials (same rules as the Home
/// Assistant address; sign-in belongs on the page itself).
/// Throws [UrlValidationError] with a plain-language message.
Uri validateWebAppUrl(String value, {required String title}) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw UrlValidationError('Enter a $title URL.');
  }
  if (!trimmed.contains('://')) {
    throw UrlValidationError('Enter a valid HTTP or HTTPS URL.');
  }
  late final Uri parsed;
  try {
    parsed = Uri.parse(trimmed);
  } on FormatException {
    throw UrlValidationError('Enter a valid HTTP or HTTPS URL.');
  }
  if ((parsed.scheme != 'http' && parsed.scheme != 'https') ||
      parsed.host.isEmpty ||
      parsed.userInfo.isNotEmpty) {
    throw UrlValidationError(
      'Use an HTTP or HTTPS URL without credentials.',
    );
  }
  return parsed;
}

/// The address with trailing slashes stripped, so the stored
/// form is one canonical string (paths are kept — a web UI
/// may live under one).
String normalizeWebAppUrl(Uri url) {
  return url.toString().replaceAll(RegExp(r'/+$'), '');
}

/// What Save does with a typed address. Saving never refuses:
/// a bare host like `192.168.1.10:9119` gets `http://`
/// prepended, a valid address is stored normalized, and
/// anything else is stored as typed with a [warning] so the
/// user can fix it and save again — the app's load-error
/// screen reports what the address actually does. An empty
/// field clears the address ([saved] is empty).
({String saved, String? warning}) prepareWebAppUrl(
  String input, {
  required String title,
}) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return (saved: '', warning: null);
  final withScheme =
      trimmed.contains('://') ? trimmed : 'http://$trimmed';
  if (trimmed.contains(RegExp(r'\s'))) {
    // Uri.parse would silently percent-encode the spaces
    // into a host that looks valid; keep the text as typed
    // and warn instead.
    return (
      saved: withScheme,
      warning: "Saved, but this doesn't look like a complete "
          'address yet. Fix it and save again.',
    );
  }
  try {
    final url = validateWebAppUrl(withScheme, title: title);
    return (saved: normalizeWebAppUrl(url), warning: null);
  } on UrlValidationError {
    return (
      saved: withScheme,
      warning: "Saved, but this doesn't look like a complete "
          'address yet. Fix it and save again.',
    );
  }
}
