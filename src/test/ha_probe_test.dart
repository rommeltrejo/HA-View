import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/ha_probe.dart';

void main() {
  group('validateHaUrl', () {
    test('accepts http and https URLs', () {
      expect(validateHaUrl('http://homeassistant.local:8123').scheme, 'http');
      expect(validateHaUrl('https://ha.example.com/').scheme, 'https');
    });

    test('rejects empty input', () {
      expect(
        () => validateHaUrl('   '),
        throwsA(isA<UrlValidationError>()),
      );
    });

    test('rejects scheme-less input', () {
      expect(
        () => validateHaUrl('homeassistant.local:8123'),
        throwsA(isA<UrlValidationError>()),
      );
    });

    test('rejects non-http schemes and embedded credentials', () {
      expect(
        () => validateHaUrl('ftp://example.com'),
        throwsA(isA<UrlValidationError>()),
      );
      expect(
        () => validateHaUrl('http://user:pass@example.com'),
        throwsA(isA<UrlValidationError>()),
      );
    });

    test('normalizeHaBase strips trailing slashes', () {
      expect(
        normalizeHaBase(validateHaUrl('http://ha.local:8123///')),
        'http://ha.local:8123',
      );
    });
  });

  group('probe', () {
    late HttpServer haServer;

    setUp(() async {
      haServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      haServer.listen((request) async {
        if (request.uri.path == '/manifest.json') {
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            '{"name":"Home Assistant","short_name":"HA",'
            '"version":"2026.1.0"}',
          );
        } else {
          request.response.headers.contentType = ContentType.html;
          request.response.write(
            '<html><head><title>Home Assistant</title></head></html>',
          );
        }
        await request.response.close();
      });
    });

    tearDown(() => haServer.close(force: true));

    test('reports ok for a Home Assistant manifest', () async {
      final result = await HaProbe().probe(
        'http://127.0.0.1:${haServer.port}',
        allowedHosts: {},
      );
      expect(result.status, ProbeStatus.ok);
    });

    test('reports ok from the frontend root when the manifest is absent',
        () async {
      final rootOnly = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      rootOnly.listen((request) async {
        if (request.uri.path == '/manifest.json') {
          request.response.statusCode = HttpStatus.notFound;
        } else {
          request.response.headers.contentType = ContentType.html;
          request.response.write(
            '<html><head><title>Home Assistant</title></head></html>',
          );
        }
        await request.response.close();
      });
      addTearDown(() => rootOnly.close(force: true));
      final result = await HaProbe().probe(
        'http://127.0.0.1:${rootOnly.port}',
        allowedHosts: {},
      );
      expect(result.status, ProbeStatus.ok);
    });

    test('reports notHomeAssistant when neither fingerprint matches',
        () async {
      final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      other.listen((request) async {
        request.response.write('hello, not home automation');
        await request.response.close();
      });
      addTearDown(() => other.close(force: true));
      final result = await HaProbe().probe(
        'http://127.0.0.1:${other.port}',
        allowedHosts: {},
      );
      expect(result.status, ProbeStatus.notHomeAssistant);
    });

    test('reports unreachable for a closed port', () async {
      final result = await HaProbe(
        timeout: const Duration(seconds: 2),
      ).probe('http://127.0.0.1:1', allowedHosts: {});
      expect(result.status, ProbeStatus.unreachable);
    });
  });
}
