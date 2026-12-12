import 'package:flutter/material.dart';

/// Apps Drawer background choices and entry data: the
/// pastel palette, the three background modes, the built-in
/// wallpaper set, and the drawer entry model. Split out of
/// the drawer screen so Settings and storage share the data
/// without the screen.

/// Soft-pastel background for the Apps Drawer. One of
/// three modes:
/// the pastel (this class), a built-in image
/// ([DrawerBuiltInImage]), or an Album photo from HA. The
/// bottom rows are more apps, not a dock, and the grid is the
/// whole drawer.
///
/// The pastels are the light design, so header and label text
/// is dark slate in light mode. In dark mode each
/// pastel has a darkened counterpart of the same hue family
/// ([darkTop]/[darkBottom]) and the text turns near-white, so
/// the drawer is fully dark with no mixed states. Icon tiles
/// keep their saturated colours, so they still pop on either
/// ground, and their white glyphs stay white in both modes.
/// Over a photo background the header and labels
/// are white under a scrim, in both modes — the photo is
/// content, not chrome.
class AppsDrawerBackground {
  const AppsDrawerBackground({
    required this.id,
    required this.label,
    required this.top,
    required this.bottom,
    required this.darkTop,
    required this.darkBottom,
  });

  final String id;
  final String label;
  final Color top;
  final Color bottom;

  /// Dark-mode counterparts: same hue family as [top]/[bottom],
  /// darkened so near-white text stays readable on them.
  final Color darkTop;
  final Color darkBottom;

  /// The gradient stops for [brightness]: the light pastels in
  /// light mode, the darkened counterparts in dark mode.
  List<Color> colorsFor(Brightness brightness) =>
      brightness == Brightness.dark ? [darkTop, darkBottom] : [top, bottom];

  static const options = <AppsDrawerBackground>[
    AppsDrawerBackground(
      id: 'mint',
      label: 'Mint',
      top: Color(0xFFD9F2E3),
      bottom: Color(0xFFBFE8CF),
      darkTop: Color(0xFF1E4534),
      darkBottom: Color(0xFF153326),
    ),
    AppsDrawerBackground(
      id: 'pink',
      label: 'Pink',
      top: Color(0xFFFDE7EC),
      bottom: Color(0xFFFACBD6),
      darkTop: Color(0xFF4A2432),
      darkBottom: Color(0xFF371A25),
    ),
    AppsDrawerBackground(
      id: 'blue',
      label: 'Blue',
      top: Color(0xFFE3EFFA),
      bottom: Color(0xFFC5DCF5),
      darkTop: Color(0xFF1D3A56),
      darkBottom: Color(0xFF152B42),
    ),
    AppsDrawerBackground(
      id: 'lavender',
      label: 'Lavender',
      top: Color(0xFFEFE9F7),
      bottom: Color(0xFFD9CFF0),
      darkTop: Color(0xFF372C4F),
      darkBottom: Color(0xFF2A2140),
    ),
    AppsDrawerBackground(
      id: 'peach',
      label: 'Peach',
      top: Color(0xFFFDF0DC),
      bottom: Color(0xFFFADDBB),
      darkTop: Color(0xFF4A3320),
      darkBottom: Color(0xFF382613),
    ),
  ];

  static const defaultId = 'mint';

  static AppsDrawerBackground fromId(String? id) {
    for (final option in options) {
      if (option.id == id) return option;
    }
    return options.first;
  }
}

/// Roadmap 5: what sits behind the drawer grid. Color is the
/// existing pastel ([AppsDrawerBackground]); Built-in is one of
/// the bundled images ([DrawerBuiltInImage]); Album is the first
/// photo-feed camera from HA ([photoCamera]), falling back to
/// the pastel whenever there is no feed or no thumbnail yet.
/// Unknown/stale ids fall back to Color, so the drawer never
/// loses its background.
class DrawerBackgroundMode {
  const DrawerBackgroundMode._(this.id, this.label);

  final String id;
  final String label;

  static const color = DrawerBackgroundMode._('color', 'Color');
  static const builtin =
      DrawerBackgroundMode._('builtin', 'Built-in images');
  static const album = DrawerBackgroundMode._('album', 'Album');

  static const options = <DrawerBackgroundMode>[color, builtin, album];

  static const defaultId = 'color';

  static DrawerBackgroundMode fromId(String? id) {
    for (final option in options) {
      if (option.id == id) return option;
    }
    return color;
  }
}

/// Roadmap 5: the bundled drawer images — the real Apple
/// HomeView wallpapers from the HomeView 27.2 set, all 20
/// designs, each in a light and a dark variant. The drawer
/// shows the light variant in Light mode and the dark variant
/// in Dark mode, the way HomeView does. Bundled as app assets,
/// so they work offline with no HA and no network.
class DrawerBuiltInImage {
  const DrawerBuiltInImage({
    required this.id,
    required this.label,
    required this.lightAsset,
    required this.darkAsset,
  });

  final String id;
  final String label;
  final String lightAsset;
  final String darkAsset;

  /// The asset for the current theme: the dark variant in Dark
  /// mode, the light variant otherwise.
  String assetFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkAsset : lightAsset;

  static const options = <DrawerBuiltInImage>[
    DrawerBuiltInImage(
      id: 'environment1',
      label: 'Environment 1',
      lightAsset: 'assets/drawer_backgrounds/environment1-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/environment1-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'environment2',
      label: 'Environment 2',
      lightAsset: 'assets/drawer_backgrounds/environment2-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/environment2-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'environment3',
      label: 'Environment 3',
      lightAsset: 'assets/drawer_backgrounds/environment3-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/environment3-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'environment4',
      label: 'Environment 4',
      lightAsset: 'assets/drawer_backgrounds/environment4-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/environment4-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'gradient1',
      label: 'Gradient 1',
      lightAsset: 'assets/drawer_backgrounds/gradient1-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/gradient1-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'gradient2',
      label: 'Gradient 2',
      lightAsset: 'assets/drawer_backgrounds/gradient2-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/gradient2-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'gradient3',
      label: 'Gradient 3',
      lightAsset: 'assets/drawer_backgrounds/gradient3-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/gradient3-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'gradient4',
      label: 'Gradient 4',
      lightAsset: 'assets/drawer_backgrounds/gradient4-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/gradient4-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'gradient5',
      label: 'Gradient 5',
      lightAsset: 'assets/drawer_backgrounds/gradient5-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/gradient5-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'gradient6',
      label: 'Gradient 6',
      lightAsset: 'assets/drawer_backgrounds/gradient6-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/gradient6-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'gradient7',
      label: 'Gradient 7',
      lightAsset: 'assets/drawer_backgrounds/gradient7-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/gradient7-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'gradient8',
      label: 'Gradient 8',
      lightAsset: 'assets/drawer_backgrounds/gradient8-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/gradient8-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'illustrative1',
      label: 'Illustrative 1',
      lightAsset: 'assets/drawer_backgrounds/illustrative1-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/illustrative1-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'illustrative2',
      label: 'Illustrative 2',
      lightAsset: 'assets/drawer_backgrounds/illustrative2-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/illustrative2-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'illustrative3',
      label: 'Illustrative 3',
      lightAsset: 'assets/drawer_backgrounds/illustrative3-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/illustrative3-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'illustrative4',
      label: 'Illustrative 4',
      lightAsset: 'assets/drawer_backgrounds/illustrative4-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/illustrative4-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'material1',
      label: 'Material 1',
      lightAsset: 'assets/drawer_backgrounds/material1-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/material1-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'material2',
      label: 'Material 2',
      lightAsset: 'assets/drawer_backgrounds/material2-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/material2-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'material3',
      label: 'Material 3',
      lightAsset: 'assets/drawer_backgrounds/material3-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/material3-dark.jpg',
    ),
    DrawerBuiltInImage(
      id: 'material4',
      label: 'Material 4',
      lightAsset: 'assets/drawer_backgrounds/material4-light.jpg',
      darkAsset: 'assets/drawer_backgrounds/material4-dark.jpg',
    ),
  ];

  static const defaultId = 'gradient7';

  static DrawerBuiltInImage fromId(String? id) {
    for (final option in options) {
      if (option.id == id) return option;
    }
    return options.firstWhere((o) => o.id == defaultId);
  }
}

/// One working app entry in the drawer grid. The parent builds
/// this list from availability : an app is listed
/// exactly when its data exists, so no entry here is ever dead.
class AppDrawerEntry {
  const AppDrawerEntry({
    required this.id,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String id;
  final String label;
  final IconData icon;
  final void Function() onTap;
}

/// The Apps Drawer : the grid screen of apps, opened
/// by swiping up from Home.
///
/// Look (HomeView launcher, icons only — no widgets): Roadmap 2
/// matches the HomeView photo's header and layout. The ground
/// is a soft pastel by default, a built-in image, or an Album
/// photo from HA (Roadmap 5, picked in Settings) — not Apple's
/// background image and not the old dark muted-green gradient.
/// A small uppercase date line with a large time below it at
/// the top left, and a compact icon grid below. No 'Apps'
/// title: the photo's header is date + time. Each app is a
/// colourful rounded-square (squircle) icon with a white
/// Material glyph and its label underneath, in the HomeView
/// launcher's layout — not the old wide grey tiles with the
/// icon and label inside, and not copies of Apple's brand
/// artwork: the glyphs stay generic Material icons, so Music
/// is a note, not Apple's Music icon. The tiles are solid
/// opaque squircles, so a photo background stays behind the
/// grid and never bleeds through them. The bottom rows are
/// more apps, not a dock.
///
/// It contains ONLY working entries, in order:
///
/// - Home Assistant (first) — the HA dashboard app, which stays
///   alive in the background once a URL exists.
/// - Settings — the app's own settings, in the new Settings look.
/// - Face + App pairs' apps ([apps]),
///   listed only when their data exists.
///
/// No dead entries, no placeholders, no widgets. Apps that do
/// not exist yet are not listed here until they work, and no
/// app HA View does not have is invented to fill the grid.
/// The HomeView launcher's Weather and Music widgets are
/// deliberately not built: widgets are not supported in HA View.
///
/// Back: swipe down, or swipe from the left edge to the right —
/// both return to Home (the current face), via [onBackToHome].
/// The grid is built from plain rows, not a scrollable GridView,
/// so the swipe-down gesture is never swallowed by a scrollable.
