import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/real_font.dart';
import '../test/support/tour.dart';

/// Draws every screen into `build/screens/`, to judge the design without a
/// device. Not a test: it checks nothing. Run it with
///
///     flutter test tool/screens_test.dart
void main() {
  final out = Directory('build/screens')..createSync(recursive: true);

  setUpAll(loadRealFont);

  for (final (name, phone, brightness, scale) in [
    ('phone-dark', PhoneShape.island, Brightness.dark, 1.0),
    ('phone-light', PhoneShape.gestures, Brightness.light, 1.0),
    ('phone-large-text', PhoneShape.buttons, Brightness.light, 2.0),
    ('wide-dark', PhoneShape.window, Brightness.dark, 1.0),
    ('lying-dark', PhoneShape.lying, Brightness.dark, 1.0),
  ]) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      final frame = GlobalKey();
      final tour = Tour(
        tester,
        around: (app) => RepaintBoundary(
          key: frame,
          child: Stack(
            textDirection: TextDirection.ltr,
            children: [
              app,
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _Bars(phone, brightness)),
                ),
              ),
            ],
          ),
        ),
        look: (screen) async {
          final problem = tester.takeException();
          await tester.runAsync(() async {
            final boundary =
                frame.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: 1.5);
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            image.dispose();
            File('${out.path}/$name-$screen.png')
                .writeAsBytesSync(png!.buffer.asUint8List());
          });
          if (problem != null) {
            debugPrint('$name $screen: ${'$problem'.split('\n').first}');
          }
        },
      );
      try {
        await tour.start(phone, brightness, scale);
        await tour.play();
        await tour.stop();
      } finally {
        debugDisableShadows = true;
      }
    });
  }
}

/// What the device itself draws over the app: the time, and its bar to go home.
class _Bars extends CustomPainter {
  _Bars(this.phone, this.brightness);

  final PhoneShape phone;
  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final bars = phone.bars;
    if (bars.top > 0) {
      final white = Paint()..color = const Color(0xFFFFFFFF);
      final middle = bars.top > 50 ? 33.0 : bars.top / 2;
      final time = TextPainter(
        text: const TextSpan(
          text: '9:41',
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Color(0xFFFFFFFF),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      time.paint(canvas, Offset(26, middle - time.height / 2));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(size.width - 36, middle),
            width: 24,
            height: 11,
          ),
          const Radius.circular(3),
        ),
        white,
      );
      if (bars.top > 50) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(size.width / 2, middle),
              width: 122,
              height: 36,
            ),
            const Radius.circular(18),
          ),
          Paint()..color = const Color(0xFF000000),
        );
      }
    }
    if (bars.bottom <= 0) return;
    final ink = Paint()
      ..color = brightness == Brightness.dark
          ? const Color(0xFFFFFFFF)
          : const Color(0xFF000000);
    if (bars.bottom < 40) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(size.width / 2, size.height - 10.5),
            width: 138,
            height: 5,
          ),
          const Radius.circular(3),
        ),
        ink,
      );
      return;
    }
    final line = Paint()
      ..color = ink.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final y = size.height - bars.bottom / 2;
    canvas
      ..drawCircle(Offset(size.width / 2, y), 8, line)
      ..drawPath(
        Path()..addPolygon([
          Offset(size.width / 4 + 7, y - 8),
          Offset(size.width / 4 - 7, y),
          Offset(size.width / 4 + 7, y + 8),
        ], true),
        line,
      )
      ..drawRect(
        Rect.fromCenter(
          center: Offset(size.width * 3 / 4, y),
          width: 14,
          height: 14,
        ),
        line,
      );
  }

  @override
  bool shouldRepaint(_Bars old) => false;
}
