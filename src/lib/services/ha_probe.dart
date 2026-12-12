import 'dart:async';
import 'dart:convert';
import 'ha_probe_fetch_io.dart';
import 'ha_probe_types.dart';

/// URL validation, mirroring the old desktop `validateURL` semantics
/// (ha.view/initial-settings.js): non-empty, absolute, http/https only,
/// host required, no embedded credentials.
class UrlValidationError implements Exception {
  UrlValidationError(this.message);

  final String message;

  @override
  String toString() => message;
}

Uri validateHaUrl(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw UrlValidationError('Enter a Home Assistant URL.');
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
    throw UrlValidationError('Use an HTTP or HTTPS URL without credentials.');
  }
  return parsed;
}

/// The candidate address with trailing slashes stripped, as the old probe
/// did before appending `/manifest.json` and `/`.
String normalizeHaBase(Uri url) {
  return url.toString().replaceAll(RegExp(r'/+$'), '');
}

enum ProbeStatus {
  ok,
  unreachable,
  notHomeAssistant,
  certificateUntrusted,
}

class ProbeResult {
  const ProbeResult(this.status, {this.host});

  final ProbeStatus status;

  /// The host whose certificate was not trusted (only for
  /// [ProbeStatus.certificateUntrusted]).
  final String? host;
}

/// Probes a candidate Home Assistant address before setup saves it.
///
/// Shape mirrors the old desktop/Android probes: GET `/manifest.json`
/// and GET `/` in parallel; the manifest name is the primary fingerprint
/// and the frontend root is the fallback; any HTTP response counts as
/// reachable, even an error page. Plain-language outcomes only — the
/// probe never saves anything.
///
/// One deliberate difference from the old probes: they accepted any
/// certificate, and the per-host allow prompt lived only in the
/// dashboard WebView. Here a TLS handshake failure for a host that is
/// not in [allowedHosts] is reported as
/// [ProbeStatus.certificateUntrusted] so setup can ask the user to allow
/// that host explicitly (mirroring the old Android per-host cert dialog
/// wording) and persist the allow before saving.
/// Probes a candidate Home Assistant address before setup saves it.
/// Shape mirrors the old desktop/Android probes: GET `/manifest.json`
/// and GET `/` in parallel; the manifest name is the primary fingerprint
/// and the frontend root is the fallback; any HTTP response counts as
/// reachable, even an error page. Plain-language outcomes only — the
/// probe never saves anything.
///
/// The fetcher uses HttpClient, so a TLS handshake failure for a host
/// that is not in [allowedHosts] is reported as certificateUntrusted
/// (mirroring the old Android per-host cert dialog wording).
class HaProbe {
  HaProbe({this.timeout = const Duration(seconds: 10)});

  final Duration timeout;

  Future<ProbeResult> probe(
    String baseUrl, {
    required Set<String> allowedHosts,
  }) async {
    final outcomes = await Future.wait([
      probeFetch('$baseUrl/manifest.json', allowedHosts, timeout),
      probeFetch('$baseUrl/', allowedHosts, timeout),
    ]);
    ProbeFetchResponse? manifest;
    ProbeFetchResponse? root;
    String? certHost;
    for (var i = 0; i < outcomes.length; i++) {
      final outcome = outcomes[i];
      if (outcome.response != null) {
        if (i == 0) {
          manifest = outcome.response;
        } else {
          root = outcome.response;
        }
      } else if (outcome.isCertFailure) {
        certHost ??= outcome.certHost;
      }
    }
    if (manifest == null && root == null) {
      if (certHost != null) {
        return ProbeResult(
          ProbeStatus.certificateUntrusted,
          host: certHost,
        );
      }
      return const ProbeResult(ProbeStatus.unreachable);
    }
    if (manifest != null && _isManifestHa(manifest)) {
      return const ProbeResult(ProbeStatus.ok);
    }
    if (root != null && _isRootHa(root)) {
      return const ProbeResult(ProbeStatus.ok);
    }
    return const ProbeResult(ProbeStatus.notHomeAssistant);
  }

  bool _isManifestHa(ProbeFetchResponse response) {
    if (response.statusCode != 200) return false;
    try {
      final json = jsonDecode(response.body);
      if (json is! Map<String, dynamic>) return false;
      final name = '${json['name'] ?? ''} ${json['short_name'] ?? ''}';
      return RegExp('home assistant', caseSensitive: false).hasMatch(name);
    } on FormatException {
      return false;
    }
  }

  bool _isRootHa(ProbeFetchResponse response) {
    if (response.statusCode != 200) return false;
    final body = response.body;
    return RegExp('home assistant', caseSensitive: false).hasMatch(body) ||
        body.contains('/frontend_') ||
        body.contains('home-assistant');
  }
}
