import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/domain/book_picture.dart';
import 'package:paisabook/ui/scene_art.dart';

/// Draws the pictures that come with the app into `build/screens/scenes.png`: large,
/// and as small as they are used. Not a test. Run it with
///
///     flutter test tool/scenes_test.dart
void main() {
  testWidgets('scenes', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1240, 860);
    addTearDown(tester.view.reset);
    final frame = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: frame,
          child: ColoredBox(
            color: const Color(0xFF1E2327),
            child: Wrap(
              spacing: 10,
              runSpacing: 12,
              children: [
                for (final scene in Scene.values)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SceneArt(scene, size: 196),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SceneArt(scene, size: 64),
                          const SizedBox(width: 10),
                          SceneArt(scene, size: 38),
                        ],
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final boundary =
          frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/screens').createSync(recursive: true);
      File('build/screens/scenes.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
