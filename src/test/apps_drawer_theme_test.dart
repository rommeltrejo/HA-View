import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/screens/apps_drawer_screen.dart';
import 'package:ha_view/services/app_theme.dart';

void main() {
  group('Apps Drawer theme', () {
    Future<void> pumpDrawer(
      WidgetTester tester,
      ThemeMode mode, {
      String? backgroundId,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: AppsDrawerScreen(
            onOpenHa: () {},
            onOpenSettings: () {},
            onBackToHome: () {},
            backgroundId: backgroundId,
          ),
        ),
      );
      // 300ms lets AnimatedTheme finish the 200ms light/dark
      // transition when the mode changes between pumps in the
      // same test, so Theme.of reads the new mode.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    ThemeData themeSeen(WidgetTester tester) {
      final ctx = tester.element(find.byType(AppsDrawerScreen));
      return Theme.of(ctx);
    }

    List<Color> gradientSeen(WidgetTester tester) {
      final containers = tester.widgetList<Container>(find.byType(Container));
      for (final container in containers) {
        final decoration = container.decoration;
        if (decoration is BoxDecoration &&
            decoration.gradient is LinearGradient) {
          return (decoration.gradient as LinearGradient).colors;
        }
      }
      fail('no gradient background found');
    }

    Color labelColorSeen(WidgetTester tester, String label) {
      final text = tester.widget<Text>(find.text(label));
      return text.style!.color!;
    }

    void expectFullPalette(WidgetTester tester, AppPalette palette) {
      final theme = themeSeen(tester);
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    test('dark counterparts are dark and light pastels stay light', () {
      for (final option in AppsDrawerBackground.options) {
        expect(option.top.computeLuminance(), greaterThan(0.7));
        expect(option.bottom.computeLuminance(), greaterThan(0.6));
        expect(option.darkTop.computeLuminance(), lessThan(0.12));
        expect(option.darkBottom.computeLuminance(), lessThan(0.12));
      }
    });

    testWidgets('Drawer is fully light on the mint pastel in Light mode',
        (tester) async {
      await pumpDrawer(tester, ThemeMode.light);
      expectFullPalette(tester, AppPalette.light);
      expect(
        gradientSeen(tester),
        [const Color(0xFFD9F2E3), const Color(0xFFBFE8CF)],
      );
      expect(labelColorSeen(tester, 'Home Assistant'), AppPalette.light.text);
      expect(labelColorSeen(tester, 'Settings'), AppPalette.light.text);
      expect(find.text('Home Assistant'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('Drawer is fully dark on the darkened mint in Dark mode',
        (tester) async {
      await pumpDrawer(tester, ThemeMode.dark);
      expectFullPalette(tester, AppPalette.dark);
      expect(
        gradientSeen(tester),
        [const Color(0xFF1E4534), const Color(0xFF153326)],
      );
      expect(labelColorSeen(tester, 'Home Assistant'), AppPalette.dark.text);
      expect(labelColorSeen(tester, 'Settings'), AppPalette.dark.text);
      expect(find.text('Home Assistant'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('Drawer pink pastel swaps to its dark counterpart',
        (tester) async {
      await pumpDrawer(tester, ThemeMode.light, backgroundId: 'pink');
      expectFullPalette(tester, AppPalette.light);
      expect(
        gradientSeen(tester),
        [const Color(0xFFFDE7EC), const Color(0xFFFACBD6)],
      );
      expect(labelColorSeen(tester, 'Home Assistant'), AppPalette.light.text);

      await pumpDrawer(tester, ThemeMode.dark, backgroundId: 'pink');
      // The background layer crossfades (300ms) on a theme
      // switch, so the outgoing light pastel is still in the
      // tree until the transition finishes — settle first, then
      // the dark counterpart is the only gradient left.
      await tester.pumpAndSettle();
      expectFullPalette(tester, AppPalette.dark);
      expect(
        gradientSeen(tester),
        [const Color(0xFF4A2432), const Color(0xFF371A25)],
      );
      expect(labelColorSeen(tester, 'Home Assistant'), AppPalette.dark.text);
      expect(find.text('Home Assistant'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('tile glyphs stay white on their coloured tiles',
        (tester) async {
      await pumpDrawer(tester, ThemeMode.dark);
      final icons = tester.widgetList<Icon>(find.byType(Icon));
      expect(icons, isNotEmpty);
      for (final icon in icons) {
        expect(icon.color, Colors.white);
      }
    });
  });
}
