import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/web_app_face.dart';
import 'package:ha_view/services/ha_probe.dart';
import 'package:ha_view/services/settings_store.dart';
import 'package:ha_view/services/web_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Web apps (Hermes, OpenClaw): opt-in in Settings, address
/// validation, and the no-address setup state.
void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('web app settings', () {
    test('both web apps start disabled with no address', () async {
      final store = SettingsStore();
      for (final spec in webAppSpecs) {
        final config = await store.getWebAppConfig(spec);
        expect(config.enabled, isFalse);
        expect(config.url, isNull);
        expect(config.hasUrl, isFalse);
      }
    });

    test('enable switch and address round-trip per app', () async {
      final store = SettingsStore();
      await store.setWebAppEnabled(hermesWebApp, true);
      await store.setWebAppUrl(hermesWebApp, 'http://192.168.1.10:8642');
      await store.setWebAppEnabled(openClawWebApp, true);
      await store.setWebAppUrl(openClawWebApp, 'https://claw.local/ui');

      final hermes = await store.getWebAppConfig(hermesWebApp);
      expect(hermes.enabled, isTrue);
      expect(hermes.url, 'http://192.168.1.10:8642');
      expect(hermes.hasUrl, isTrue);

      final openClaw = await store.getWebAppConfig(openClawWebApp);
      expect(openClaw.enabled, isTrue);
      expect(openClaw.url, 'https://claw.local/ui');

      await store.clearWebAppUrl(hermesWebApp);
      final cleared = await store.getWebAppConfig(hermesWebApp);
      expect(cleared.enabled, isTrue);
      expect(cleared.url, isNull);
    });

    test('web app keys are stored and backed up', () {
      for (final spec in webAppSpecs) {
        expect(SettingsStore.allStoredKeys, contains(spec.enabledKey));
        expect(SettingsStore.allStoredKeys, contains(spec.urlKey));
      }
    });
  });

  group('web app address validation', () {
    test('accepts http and https addresses with paths', () {
      expect(
        validateWebAppUrl('http://192.168.1.10:8642', title: 'Hermes')
            .host,
        '192.168.1.10',
      );
      expect(
        validateWebAppUrl('https://claw.local/ui/', title: 'OpenClaw')
            .path,
        '/ui/',
      );
    });

    test('rejects empty, schemeless, and credentialed addresses', () {
      expect(
        () => validateWebAppUrl('', title: 'Hermes'),
        throwsA(isA<UrlValidationError>()),
      );
      expect(
        () => validateWebAppUrl('192.168.1.10:8642', title: 'Hermes'),
        throwsA(isA<UrlValidationError>()),
      );
      expect(
        () => validateWebAppUrl(
          'http://user:pass@192.168.1.10:8642',
          title: 'Hermes',
        ),
        throwsA(isA<UrlValidationError>()),
      );
      expect(
        () => validateWebAppUrl('ftp://192.168.1.10', title: 'Hermes'),
        throwsA(isA<UrlValidationError>()),
      );
    });

    test('prepare: saving never refuses', () {
      expect(
        prepareWebAppUrl('192.168.1.10:9119', title: 'Hermes'),
        (saved: 'http://192.168.1.10:9119', warning: null),
      );
      expect(
        prepareWebAppUrl('http://host:9119/', title: 'Hermes'),
        (saved: 'http://host:9119', warning: null),
      );
      final junk = prepareWebAppUrl('not a url', title: 'Hermes');
      expect(junk.saved, 'http://not a url');
      expect(junk.warning, isNotNull);
      expect(
        prepareWebAppUrl('  ', title: 'Hermes'),
        (saved: '', warning: null),
      );
    });

    test('normalizes trailing slashes away, keeps the path', () {
      expect(
        normalizeWebAppUrl(Uri.parse('http://host:8642/')),
        'http://host:8642',
      );
      expect(
        normalizeWebAppUrl(Uri.parse('https://host/ui//')),
        'https://host/ui',
      );
    });
  });

  group('web app setup state', () {
    Future<void> pumpSetup(
      WidgetTester tester, {
      void Function(String url)? onSaved,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WebAppView(
            spec: hermesWebApp,
            url: null,
            settings: SettingsStore(),
            onBack: () {},
            onActivity: () {},
            onUrlSaved: onSaved ?? (_) {},
            onEditAddress: () {},
            onSettings: () {},
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('no address shows setup, not a WebView', (tester) async {
      await pumpSetup(tester);
      expect(find.text('Connect to Hermes'), findsOneWidget);
      expect(find.text('Save and continue'), findsOneWidget);
    });

    testWidgets('the field starts filled with the editable default',
        (tester) async {
      String? saved;
      await pumpSetup(tester, onSaved: (url) => saved = url);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'http://127.0.0.1:9119');
      await tester.tap(find.text('Save and continue'));
      await tester.pump();
      expect(saved, 'http://127.0.0.1:9119');
    });

    testWidgets('saving a valid address stores it and reports it',
        (tester) async {
      String? saved;
      await pumpSetup(tester, onSaved: (url) => saved = url);
      await tester.enterText(
        find.byType(TextField),
        'http://192.168.1.10:8642/',
      );
      await tester.tap(find.text('Save and continue'));
      await tester.pump();
      expect(saved, 'http://192.168.1.10:8642');
      final config =
          await SettingsStore().getWebAppConfig(hermesWebApp);
      expect(config.url, 'http://192.168.1.10:8642');
    });

    testWidgets('saving never refuses: a bare host gets http://',
        (tester) async {
      String? saved;
      await pumpSetup(tester, onSaved: (url) => saved = url);
      await tester.enterText(
        find.byType(TextField),
        '192.168.1.10:9119',
      );
      await tester.tap(find.text('Save and continue'));
      await tester.pump();
      expect(saved, 'http://192.168.1.10:9119');
    });

    testWidgets('saving never refuses: junk is saved as typed',
        (tester) async {
      String? saved;
      await pumpSetup(tester, onSaved: (url) => saved = url);
      await tester.enterText(find.byType(TextField), 'not a url');
      await tester.tap(find.text('Save and continue'));
      await tester.pump();
      expect(saved, 'http://not a url');
    });

    testWidgets('an empty field asks for an address', (tester) async {
      String? saved;
      await pumpSetup(tester, onSaved: (url) => saved = url);
      await tester.enterText(find.byType(TextField), '');
      await tester.tap(find.text('Save and continue'));
      await tester.pump();
      expect(saved, isNull);
      expect(find.text('Enter a Hermes URL.'), findsOneWidget);
    });
  });
}
