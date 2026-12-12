import 'package:flutter/material.dart';

import '../services/app_theme.dart';

/// HomeView glass surface, HomeView restyle.
///
/// Language taken from the existing Home Modular face, not
/// invented from a phone UI: a translucent tile on a dark
/// background, white at 12% opacity, a white 18% border,
/// and a large rounded corner. It is a look only — it never
/// changes data, taps, or navigation, and it never wraps a
/// control in a way that would make it look tappable when
/// it is not.
///
/// Roadmap 6: the fill/border follow the palette. In Dark
/// mode the tile keeps its white-12% fill / white-18%
/// border over the dark ground. In Light mode a white-12%
/// fill would be invisible on the pale ground, so the tile
/// becomes a palette-surface card with a palette-divider
/// border — the same treatment as the World Clock app's
/// palette row, which replaced these rows for exactly that
/// reason. Same shape, same API, same padding and radii;
/// only the colours change. Inner content already uses
/// palette text/secondary (Media, Reminders glance), so it
/// stays readable on the light card.
class HomeViewGlass extends StatelessWidget {
  const HomeViewGlass({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final dark = palette.brightness == Brightness.dark;
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withValues(alpha: 0.12)
            : palette.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: dark
              ? Colors.white.withValues(alpha: 0.18)
              : palette.divider,
        ),
      ),
      child: child,
    );
  }
}

/// A single row inside a glass list: same translucent fill,
/// a slightly smaller corner, so a list reads as a stack of
/// tiles rather than a flat list with dividers.
class HomeViewGlassRow extends StatelessWidget {
  const HomeViewGlassRow({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofContext(context);
    final dark = palette.brightness == Brightness.dark;
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withValues(alpha: 0.12)
            : palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: dark
              ? Colors.white.withValues(alpha: 0.18)
              : palette.divider,
        ),
      ),
      child: child,
    );
  }
}

/// Small grey section label, shared across the restyled
/// views so the hierarchy reads the same everywhere:
/// large white primary type for the thing that matters,
/// white54 secondary type for context.
///
/// Roadmap 6 (sweep): intentionally left white54 in both
/// modes. Its only usages sit inside Weather's saturated
/// blue glass panels, which are blue in both modes with
/// white text (rule 4: white text on saturated coloured
/// tiles stays white). No usage places it on a light glass
/// tile, so a palette-secondary grey would only lower its
/// contrast on the blue glass.
class HomeViewSectionLabel extends StatelessWidget {
  const HomeViewSectionLabel({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: Colors.white54,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
