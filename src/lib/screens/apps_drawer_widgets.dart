part of 'apps_drawer_screen.dart';

/// Drawer background layer, item, and icon widgets, split out of the drawer screen file.
class _BackgroundLayer extends StatelessWidget {
  const _BackgroundLayer({
    super.key,
    required this.background,
    required this.mode,
    required this.builtInImageId,
    required this.albumPhoto,
    required this.brightness,
  });

  final AppsDrawerBackground background;
  final DrawerBackgroundMode mode;
  final String? builtInImageId;
  final Uint8List? albumPhoto;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    // The layer sits inside an AnimatedSwitcher, which hands
    // its child loose constraints: a bare Image would size to
    // its own aspect (a square wallpaper would leave black bars
    // on a wide screen). Pin both images to the full size so
    // BoxFit.cover fills the drawer, whatever the asset is.
    if (mode == DrawerBackgroundMode.builtin) {
      final image = DrawerBuiltInImage.fromId(builtInImageId);
      return Image.asset(
        image.assetFor(brightness),
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        // A bundled image that fails to load falls back to the
        // pastel, never a broken image.
        errorBuilder: (_, _, _) => _pastel(),
      );
    }
    if (mode == DrawerBackgroundMode.album && albumPhoto != null) {
      return Image.memory(
        albumPhoto!,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        // A thumbnail that fails to decode falls back to the
        // pastel, never a broken image.
        errorBuilder: (_, _, _) => _pastel(),
      );
    }
    return _pastel();
  }

  Widget _pastel() => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: background.colorsFor(brightness),
          ),
        ),
      );
}

class _DrawerItem {
  const _DrawerItem({
    required this.key,
    required this.id,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final ValueKey<String> key;
  final String id;
  final IconData icon;
  final String label;
  final void Function() onTap;
}

/// Launcher-style icon colour, by app id. Look only: the colour
/// is fixed per app so the grid reads like the HomeView launcher's
/// colourful icons, and every glyph stays white on it.
const _defaultIconColor = Color(0xFF616161);

Color _iconColor(String id) {
  switch (id) {
    case 'ha':
      return const Color(0xFF1565C0);
    case 'settings':
      return _defaultIconColor;
    case 'timer':
      return const Color(0xFFEF6C00);
    case 'weather':
      return const Color(0xFF0288D1);
    case 'calendar':
      return const Color(0xFFD32F2F);
    case 'home-modular':
      return const Color(0xFF2E7D32);
    case 'home-camera':
      return const Color(0xFF37474F);
    case 'media':
      return const Color(0xFFE91E63);
    case 'reminders':
      return const Color(0xFFF57C00);
    case 'alarms':
      return const Color(0xFFC62828);
    case 'world-clock':
      return const Color(0xFF283593);
    case 'photos':
      return const Color(0xFF8E24AA);
    case 'find-my':
      return const Color(0xFF43A047);
    default:
      return _defaultIconColor;
  }
}

class _AppIcon extends StatelessWidget {
  const _AppIcon({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    required this.labelColor,
  });

  final IconData icon;
  final String label;
  final Color color;
  final void Function() onTap;

  /// Header/label text colour for this drawer: palette text on
  /// the pastel, white over a photo background (Roadmap 5).
  /// The white glyph on the saturated tile stays white (rule 4).
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    // Roadmap 6: app labels follow the palette — dark slate on
    // the light pastels, near-white on the darkened counterparts.
    // Roadmap 5: white over a photo background, under the scrim.
    final textColor = labelColor;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Icon(icon, size: 48, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textColor,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
