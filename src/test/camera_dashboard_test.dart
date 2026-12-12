import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/camera_dashboard.dart';

const base = 'http://homeassistant.local:8123';

void main() {
  test('a root-relative path resolves against the configured origin',
      () {
    final config =
        resolveCameraDashboardPath('/dashboard-cameras/overview', base);
    expect(config.path, '/dashboard-cameras/overview');
    expect(config.origin, 'http://homeassistant.local:8123');
    expect(config.isConfigured, isTrue);
    expect(config.matchesOrigin(base), isTrue);
    expect(
      config.matchesOrigin('http://other.local:8123'),
      isFalse,
    );
  });

  test('a same-origin URL resolves; other origins are rejected', () {
    final config = resolveCameraDashboardPath(
      'http://homeassistant.local:8123/cameras#view',
      base,
    );
    expect(config.path, '/cameras#view');
    expect(
      () => resolveCameraDashboardPath('http://evil.local/cameras', base),
      throwsArgumentError,
    );
  });

  test('blank input clears the shortcut', () {
    expect(
      resolveCameraDashboardPath('   ', base),
      CameraDashboardConfig.empty,
    );
  });

  test('queries, credentials, backslashes, and host-relative paths '
      'are rejected', () {
    expect(
      () => resolveCameraDashboardPath('/cameras?token=abc', base),
      throwsArgumentError,
    );
    expect(
      () => resolveCameraDashboardPath(
        'http://user:pass@homeassistant.local:8123/cameras',
        base,
      ),
      throwsArgumentError,
    );
    expect(
      () => resolveCameraDashboardPath(r'/cameras\view', base),
      throwsArgumentError,
    );
    expect(
      () => resolveCameraDashboardPath('//evil.local/cameras', base),
      throwsArgumentError,
    );
    expect(
      () => resolveCameraDashboardPath('cameras', base),
      throwsArgumentError,
    );
  });

  test('overlong input is rejected', () {
    final long = '/${'a' * 2048}';
    expect(
      () => resolveCameraDashboardPath(long, base),
      throwsArgumentError,
    );
  });

  test('navigator holds a request until the HA face binds', () {
    final navigator = CameraDashboardNavigator();
    navigator.request('/cameras');
    expect(navigator.pendingPath, '/cameras');
    String? loaded;
    navigator.bind((path) => loaded = path);
    expect(loaded, '/cameras');
    expect(navigator.pendingPath, isNull);
    navigator.request('/other');
    expect(loaded, '/other');
    navigator.unbind();
    navigator.request('/third');
    expect(loaded, '/other');
    expect(navigator.pendingPath, '/third');
  });
}
