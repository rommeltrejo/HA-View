import 'package:flutter/material.dart';

/// A glance tile that taps through to a working destination.
///
/// A face tile that shows data is a
/// complication, and a complication always taps to somewhere that
/// already works (its face's existing full view, the HA app, or
/// the Apps Drawer). This widget is the enforcement point: the
/// tap destination is required, so a tile built with it can never
/// be a dead tap.
///
/// The converse rule lives with the caller: if no working
/// destination exists yet for a piece of glance data, do NOT wrap
/// it in this widget — render it as plain, non-tappable content
/// (like the Clock faces' time, or a World Clock reading), or
/// remove the tile entirely. A tap affordance without a
/// destination must never be left on a face.
class ComplicationTile extends StatelessWidget {
  const ComplicationTile({
    super.key,
    required this.onTap,
    required this.child,
  });

  /// The working destination. Required: no destination, no tile.
  final void Function() onTap;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: child,
    );
  }
}
