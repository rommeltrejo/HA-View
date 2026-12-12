import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/media_face.dart';
import 'package:ha_view/services/media_controller.dart';
import 'package:ha_view/services/media_data.dart';

MediaController _controller() {
  final controller = MediaController();
  controller.setPlayers([
    const MediaPlayerEntity(
      entityId: 'media_player.living_room',
      name: 'Living Room',
      state: 'playing',
      mediaTitle: 'Sample Song',
      mediaArtist: 'Sample Artist',
      mediaDuration: 240,
      mediaPosition: 109,
      volumeLevel: 0.5,
      sourceList: [],
    ),
  ]);
  return controller;
}

void main() {
  testWidgets('no art shows the default gradient + music note, not black',
      (tester) async {
    final controller = _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 900,
            child: MediaView(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.music_note), findsWidgets);
    // At least one background/art container carries the
    // default gradient (background + art tile).
    var foundGradient = false;
    for (final element in find.byType(Container).evaluate()) {
      final widget = element.widget as Container;
      final decoration = widget.decoration;
      if (decoration is BoxDecoration && decoration.gradient != null) {
        foundGradient = true;
        break;
      }
    }
    expect(foundGradient, isTrue);
  });
}
