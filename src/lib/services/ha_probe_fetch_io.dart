import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'ha_probe_types.dart';

/// Native fetcher: HttpClient, with the per-host certificate allow list.
Future<ProbeFetchOutcome> probeFetch(
  String target,
  Set<String> allowedHosts,
  Duration timeout,
) async {
  final client = HttpClient();
  client.connectionTimeout = timeout;
  client.badCertificateCallback =
      (X509Certificate cert, String host, int port) =>
          allowedHosts.contains(host);
  try {
    final request = await client.getUrl(Uri.parse(target));
    final response = await request.close().timeout(timeout);
    final bytes = <int>[];
    await for (final chunk in response) {
      bytes.addAll(chunk);
      if (bytes.length >= 256 * 1024) break;
    }
    return ProbeFetchOutcome.response(
      ProbeFetchResponse(
        response.statusCode,
        utf8.decode(bytes, allowMalformed: true),
      ),
    );
  } on HandshakeException {
    final host = Uri.parse(target).host;
    if (allowedHosts.contains(host)) {
      return const ProbeFetchOutcome.networkFailure();
    }
    return ProbeFetchOutcome.certFailure(host);
  } on TimeoutException {
    return const ProbeFetchOutcome.networkFailure();
  } on SocketException {
    return const ProbeFetchOutcome.networkFailure();
  } on HttpException {
    return const ProbeFetchOutcome.networkFailure();
  } finally {
    client.close(force: true);
  }
}
