import 'app_log.dart';

/// Camera dashboard shortcut, mirroring the old desktop
/// camera-config.js: a saved path of an existing Home Assistant
/// camera dashboard. Opening it navigates the HA face WebView to
/// that dashboard — the app never invents a dashboard, and it only
/// ever opens a path on the configured Home Assistant origin.
///
/// Validation mirrors resolveDashboard(): a root-relative path or
/// an explicit HTTP(S) URL on the configured origin, no query
/// string, no credentials, no backslashes or control characters,
/// at most 2048 characters. Empty input clears the shortcut.
class CameraDashboardConfig {
  const CameraDashboardConfig({required this.path, required this.origin});

  static const empty = CameraDashboardConfig(path: '', origin: '');

  /// The stored path (pathname + hash), or '' when unconfigured.
  final String path;

  /// The origin the path was saved against. A path saved for a
  /// different backend must be saved again — the old configured()
  /// throws "Backend changed" in that case.
  final String origin;

  bool get isConfigured => path.isNotEmpty;

  bool matchesOrigin(String baseUrl) {
    if (!isConfigured) return false;
    try {
      return Uri.parse(baseUrl).origin == origin;
    } catch (e) {
      AppLog.warn('camera', 'camera dashboard origin parse failed', e);
      return false;
    }
  }

  Map<String, dynamic> toJson() => {'path': path, 'origin': origin};

  static CameraDashboardConfig fromJson(dynamic json) {
    if (json is Map<String, dynamic> &&
        json['path'] is String &&
        json['origin'] is String) {
      return CameraDashboardConfig(
        path: json['path'] as String,
        origin: json['origin'] as String,
      );
    }
    return empty;
  }
}

/// Validates a user-entered dashboard path against [baseUrl] and
/// returns the stored config. Returns [CameraDashboardConfig.empty]
/// for blank input (clearing the shortcut). Throws ArgumentError
/// with a plain message for anything else, mirroring the old
/// resolveDashboard() error.
CameraDashboardConfig resolveCameraDashboardPath(
  String input,
  String baseUrl,
) {
  if (input.length > 2048) {
    throw ArgumentError(
      'Enter a dashboard path on the configured Home Assistant backend.',
    );
  }
  final value = input.trim();
  if (value.isEmpty) return CameraDashboardConfig.empty;
  Uri base;
  Uri url;
  try {
    base = Uri.parse(baseUrl);
    if (!['http', 'https'].contains(base.scheme) ||
        base.userInfo.isNotEmpty) {
      throw const FormatException();
    }
    if (RegExp(r'[\\\u0000-\u0020\u007f]').hasMatch(value) ||
        value.startsWith('//') ||
        (!value.startsWith('/') &&
            !RegExp(r'^https?://', caseSensitive: false)
              .hasMatch(value))) {
      throw const FormatException();
    }
    url = Uri.parse(value).isAbsolute
        ? Uri.parse(value)
        : base.resolve(value);
    if (url.origin != base.origin ||
        url.userInfo.isNotEmpty ||
        !['http', 'https'].contains(url.scheme)) {
      throw const FormatException();
    }
    if (url.hasQuery ||
        RegExp(r'%00|%0a|%0d|%5c', caseSensitive: false)
          .hasMatch(url.path)) {
      throw const FormatException();
    }
  } catch (e) {
    AppLog.warn('camera', 'camera dashboard path rejected', e);
    throw ArgumentError(
      'Use a path or HTTP(S) URL on the configured Home Assistant '
      'origin, without credentials or query parameters.',
    );
  }
  return CameraDashboardConfig(
    path: url.path + (url.hasFragment ? '#${url.fragment}' : ''),
    origin: url.origin,
  );
}

/// Carries a camera-dashboard navigation request from an idle face
/// to the HA face WebView. The WebView only exists while the HA face
/// is shown, so a request made from a camera face is held as a
/// pending path until the HA face binds its controller; if the HA
/// face is already bound, the request goes straight through.
class CameraDashboardNavigator {
  String? pendingPath;
  void Function(String path)? _navigate;

  void bind(void Function(String path) navigate) {
    _navigate = navigate;
    final pending = pendingPath;
    if (pending != null) {
      pendingPath = null;
      navigate(pending);
    }
  }

  void unbind() {
    _navigate = null;
  }

  void request(String path) {
    pendingPath = path;
    _navigate?.call(path);
  }
}
