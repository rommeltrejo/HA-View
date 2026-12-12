import 'package:flutter/widgets.dart';

/// A face: one full-screen view in the face list. The HA face is first;
/// later faces (Clock, Weather, ...) plug in by appending to the
/// registry. Faces are full-screen swaps, never overlays.
abstract class Face {
  /// Stable id, e.g. 'ha'.
  String get id;

  /// Plain-language name, e.g. 'Home Assistant'.
  String get title;

  Widget buildWidget(BuildContext context);
}
