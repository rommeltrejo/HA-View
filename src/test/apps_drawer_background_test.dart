import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/screens/apps_drawer_screen.dart';
import 'package:ha_view/services/settings_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test('drawer pastels: five options, mint default, unknown falls back', () {
    expect(AppsDrawerBackground.options.length, 5);
    expect(
      AppsDrawerBackground.options.map((o) => o.id).toSet(),
      {'mint', 'pink', 'blue', 'lavender', 'peach'},
    );
    expect(AppsDrawerBackground.defaultId, 'mint');
    expect(AppsDrawerBackground.fromId(null).id, 'mint');
    expect(AppsDrawerBackground.fromId('bogus').id, 'mint');
    expect(AppsDrawerBackground.fromId('pink').label, 'Pink');
    // All pastels are light: dark text stays readable on them.
    for (final option in AppsDrawerBackground.options) {
      expect((option.top.r * 255).round(), greaterThan(180));
      expect((option.top.g * 255).round(), greaterThan(180));
      expect((option.top.b * 255).round(), greaterThan(180));
    }
  });

  test('drawer background: the one new key round-trips in SettingsStore',
      () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = SettingsStore();
    expect(
      await settings.getAppsDrawerBackgroundColor(),
      'mint',
    );
    await settings.setAppsDrawerBackgroundColor('lavender');
    expect(
      await settings.getAppsDrawerBackgroundColor(),
      'lavender',
    );
    await settings.setAppsDrawerBackgroundColor('bogus');
    expect(
      await settings.getAppsDrawerBackgroundColor(),
      'mint',
    );
  });

  testWidgets('drawer default is mint pastel, not dark green',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppsDrawerScreen(
          onOpenHa: () {},
          onOpenSettings: () {},
          onBackToHome: () {},
        ),
      ),
    );
    await tester.pump();
    final containers = tester.widgetList<Container>(find.byType(Container));
    var sawMint = false;
    var sawDarkGreen = false;
    for (final container in containers) {
      final decoration = container.decoration;
      if (decoration is BoxDecoration &&
          decoration.gradient is LinearGradient) {
        final colors =
            (decoration.gradient as LinearGradient).colors;
        if (colors.contains(const Color(0xFFD9F2E3))) sawMint = true;
        if (colors.contains(const Color(0xFF1E4D33))) {
          sawDarkGreen = true;
        }
      }
    }
    expect(sawMint, isTrue);
    expect(sawDarkGreen, isFalse);
    // Grid, labels and header are unchanged by the background fix.
    expect(find.text('Home Assistant'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  test('drawer grid: the one new key round-trips, invalid falls back',
      () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = SettingsStore();
    expect(await settings.getAppsDrawerGridColumns(), 5);
    await settings.setAppsDrawerGridColumns(4);
    expect(await settings.getAppsDrawerGridColumns(), 4);
    await settings.setAppsDrawerGridColumns(3);
    expect(await settings.getAppsDrawerGridColumns(), 5);
  });

  testWidgets('drawer default grid is 5 columns wide',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppsDrawerScreen(
          onOpenHa: () {},
          onOpenSettings: () {},
          onBackToHome: () {},
          apps: [
            for (var i = 0; i < 10; i++)
              AppDrawerEntry(
                id: 'app-$i',
                label: 'App $i',
                icon: Icons.apps,
                onTap: () {},
              ),
          ],
        ),
      ),
    );
    await tester.pump();
    // 12 entries in a 5-column grid = 3 rows, each 5 Expanded
    // wide (the last row pads its 3 empty slots with spacers,
    // so only 2 of its 5 slots hold a tile).
    final rows = tester.widgetList<Row>(find.byType(Row));
    final tileRows = rows
        .where((row) => row.children.every((c) => c is Expanded))
        .map((row) => row.children.length)
        .toList();
    expect(tileRows, [5, 5, 5]);
    expect(find.text('App 9'), findsOneWidget);
  });

  testWidgets('drawer 4-column option lays out 4-wide rows',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppsDrawerScreen(
          onOpenHa: () {},
          onOpenSettings: () {},
          onBackToHome: () {},
          gridColumns: 4,
          apps: [
            for (var i = 0; i < 10; i++)
              AppDrawerEntry(
                id: 'app-$i',
                label: 'App $i',
                icon: Icons.apps,
                onTap: () {},
              ),
          ],
        ),
      ),
    );
    await tester.pump();
    final rows = tester.widgetList<Row>(find.byType(Row));
    final tileRows = rows
        .where((row) => row.children.every((c) => c is Expanded))
        .map((row) => row.children.length)
        .toList();
    expect(tileRows, [4, 4, 4]);
  });

  testWidgets('drawer pink option uses the pink pastel',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppsDrawerScreen(
          onOpenHa: () {},
          onOpenSettings: () {},
          onBackToHome: () {},
          backgroundId: 'pink',
        ),
      ),
    );
    await tester.pump();
    final containers = tester.widgetList<Container>(find.byType(Container));
    var sawPink = false;
    for (final container in containers) {
      final decoration = container.decoration;
      if (decoration is BoxDecoration &&
          decoration.gradient is LinearGradient) {
        final colors =
            (decoration.gradient as LinearGradient).colors;
        if (colors.contains(const Color(0xFFFDE7EC))) sawPink = true;
      }
    }
    expect(sawPink, isTrue);
  });
}
