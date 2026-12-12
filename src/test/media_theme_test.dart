import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/media_face.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/media_controller.dart';
import 'package:ha_view/services/media_data.dart';

MediaPlayerEntity _player({bool withArt = false}) =>
    MediaPlayerEntity(
      entityId: 'media_player.living_room',
      name: 'Living Room',
      state: 'playing',
      mediaTitle: 'Sample Song',
      mediaArtist: 'Sample Artist',
      mediaImageUrl: withArt ? 'https://example.invalid/art.jpg' : null,
      mediaDuration: 240,
      mediaPosition: 109,
      volumeLevel: 0.5,
      sourceList: const [],
    );

MediaController _controller({bool withArt = false, bool empty = false}) {
  final controller = MediaController();
  if (!empty) controller.setPlayers([_player(withArt: withArt)]);
  return controller;
}

void main() {
  group('Media theme', () {
    Future<void> pumpMediaApp(
      WidgetTester tester,
      ThemeMode mode, {
      bool withArt = false,
      bool empty = false,
    }) async {
      tester.view.physicalSize = const Size(800, 4000);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 900,
              child: MediaView(
                controller: _controller(withArt: withArt, empty: empty),
              ),
            ),
          ),
        ),
      );
      // No pumpAndSettle: MediaView runs a 1s ticker while
      // playing, which never settles. 300ms (not 100ms) lets
      // AnimatedTheme finish the 200ms light/dark transition
      // when the mode changes between pumps in the same test.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> pumpGlance(
      WidgetTester tester,
      ThemeMode mode, {
      bool empty = false,
    }) async {
      tester.view.physicalSize = const Size(800, 4000);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: mode,
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 900,
              child: MediaFaceView(
                controller: _controller(empty: empty),
                onOpenApp: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      // 300ms lets AnimatedTheme finish the 200ms light/dark
      // transition when the mode changes between pumps in the
      // same test, so Theme.of reads the new mode.
      await tester.pump(const Duration(milliseconds: 300));
    }

    ThemeData themeSeen(WidgetTester tester, Type type) {
      final ctx = tester.element(find.byType(type));
      return Theme.of(ctx);
    }

    void expectFullPalette(ThemeData theme, AppPalette palette) {
      expect(theme.brightness, palette.brightness);
      expect(theme.scaffoldBackgroundColor, palette.ground);
      expect(theme.colorScheme.surface, palette.surface);
      expect(theme.colorScheme.onSurface, palette.text);
    }

    bool hasGradientWith(WidgetTester tester, Color color) {
      for (final element in find.byType(Container).evaluate()) {
        final widget = element.widget as Container;
        final decoration = widget.decoration;
        if (decoration is BoxDecoration &&
            decoration.gradient is LinearGradient) {
          if ((decoration.gradient as LinearGradient).colors.contains(
            color,
          )) {
            return true;
          }
        }
      }
      return false;
    }

    bool hasContainerColor(WidgetTester tester, Color color) {
      for (final element in find.byType(Container).evaluate()) {
        if ((element.widget as Container).color == color) return true;
      }
      return false;
    }

    testWidgets('Media app, no art, is fully light in Light mode', (
      tester,
    ) async {
      await pumpMediaApp(tester, ThemeMode.light);
      expectFullPalette(themeSeen(tester, MediaView), AppPalette.light);
      // Now-playing title renders in palette text, artist in secondary.
      final title = tester.widget<Text>(find.text('Sample Song').first);
      expect(title.style?.color, AppPalette.light.text);
      final subtitle = tester.widget<Text>(find.text('Sample Artist').first);
      expect(subtitle.style?.color, AppPalette.light.secondary);
      // No-art fallback: music note + light blue-grey gradient.
      expect(find.byIcon(Icons.music_note), findsWidgets);
      expect(hasGradientWith(tester, const Color(0xFFD6E0EA)), isTrue);
      expect(hasGradientWith(tester, const Color(0xFF232E3D)), isFalse);
      // Controls render: transport + volume sliders. The player
      // is playing, so the transport shows the pause glyph.
      expect(find.byType(Slider), findsWidgets);
      expect(find.byIcon(Icons.pause_circle), findsOneWidget);
    });

    testWidgets('Media app, no art, is fully dark in Dark mode', (
      tester,
    ) async {
      await pumpMediaApp(tester, ThemeMode.dark);
      expectFullPalette(themeSeen(tester, MediaView), AppPalette.dark);
      final title = tester.widget<Text>(find.text('Sample Song').first);
      expect(title.style?.color, AppPalette.dark.text);
      final subtitle = tester.widget<Text>(find.text('Sample Artist').first);
      expect(subtitle.style?.color, AppPalette.dark.secondary);
      expect(find.byIcon(Icons.music_note), findsWidgets);
      expect(hasGradientWith(tester, const Color(0xFF232E3D)), isTrue);
      expect(hasGradientWith(tester, const Color(0xFFD6E0EA)), isFalse);
      expect(find.byType(Slider), findsWidgets);
      expect(find.byIcon(Icons.pause_circle), findsOneWidget);
    });

    testWidgets('Media app, with art, is fully light in Light mode', (
      tester,
    ) async {
      await pumpMediaApp(tester, ThemeMode.light, withArt: true);
      expectFullPalette(themeSeen(tester, MediaView), AppPalette.light);
      // Art is content: the blurred-art images render, and the
      // tint over them is the light one, not the dark one.
      expect(find.byType(Image), findsWidgets);
      expect(
        hasContainerColor(tester, Colors.white.withValues(alpha: 0.60)),
        isTrue,
      );
      expect(
        hasContainerColor(tester, Colors.black.withValues(alpha: 0.45)),
        isFalse,
      );
      expect(find.text('Sample Song'), findsWidgets);
    });

    testWidgets('Media app, with art, is fully dark in Dark mode', (
      tester,
    ) async {
      await pumpMediaApp(tester, ThemeMode.dark, withArt: true);
      expectFullPalette(themeSeen(tester, MediaView), AppPalette.dark);
      expect(find.byType(Image), findsWidgets);
      expect(
        hasContainerColor(tester, Colors.black.withValues(alpha: 0.45)),
        isTrue,
      );
      expect(
        hasContainerColor(tester, Colors.white.withValues(alpha: 0.60)),
        isFalse,
      );
      expect(find.text('Sample Song'), findsWidgets);
    });

    testWidgets('Media app empty state follows the palette', (tester) async {
      await pumpMediaApp(tester, ThemeMode.light, empty: true);
      expectFullPalette(themeSeen(tester, MediaView), AppPalette.light);
      final lightText = tester.widget<Text>(
        find.text('No media players found'),
      );
      expect(lightText.style?.color, AppPalette.light.text);

      await pumpMediaApp(tester, ThemeMode.dark, empty: true);
      expectFullPalette(themeSeen(tester, MediaView), AppPalette.dark);
      final darkText = tester.widget<Text>(
        find.text('No media players found'),
      );
      expect(darkText.style?.color, AppPalette.dark.text);
    });

    testWidgets('Media glance face is fully light in Light mode', (
      tester,
    ) async {
      await pumpGlance(tester, ThemeMode.light);
      expectFullPalette(themeSeen(tester, MediaFaceView), AppPalette.light);
      final title = tester.widget<Text>(find.text('Sample Song'));
      expect(title.style?.color, AppPalette.light.text);
      final subtitle = tester.widget<Text>(find.text('Sample Artist'));
      expect(subtitle.style?.color, AppPalette.light.secondary);
      expect(find.text('Living Room'), findsOneWidget);
    });

    testWidgets('Media glance face is fully dark in Dark mode', (
      tester,
    ) async {
      await pumpGlance(tester, ThemeMode.dark);
      expectFullPalette(themeSeen(tester, MediaFaceView), AppPalette.dark);
      final title = tester.widget<Text>(find.text('Sample Song'));
      expect(title.style?.color, AppPalette.dark.text);
      final subtitle = tester.widget<Text>(find.text('Sample Artist'));
      expect(subtitle.style?.color, AppPalette.dark.secondary);
      expect(find.text('Living Room'), findsOneWidget);
    });

    testWidgets('Media glance empty state follows the palette', (
      tester,
    ) async {
      await pumpGlance(tester, ThemeMode.light, empty: true);
      final lightText = tester.widget<Text>(find.text('Nothing playing'));
      expect(lightText.style?.color, AppPalette.light.text);

      await pumpGlance(tester, ThemeMode.dark, empty: true);
      final darkText = tester.widget<Text>(find.text('Nothing playing'));
      expect(darkText.style?.color, AppPalette.dark.text);
    });
  });
}
