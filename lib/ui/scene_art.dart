import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../domain/book_picture.dart';

/// Draws a [Scene] as a round picture. All of them are our own.
class SceneArt extends StatelessWidget {
  const SceneArt(this.scene, {super.key, required this.size});

  final Scene scene;
  final double size;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _ScenePainter(scene),
      ),
    ),
  );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.scene);

  final Scene scene;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(size.width / 100, size.height / 100);
    final brush = _Brush(canvas);
    switch (scene) {
      case Scene.beach:
        _beach(brush);
      case Scene.hills:
        _hills(brush);
      case Scene.house:
        _house(brush);
      case Scene.city:
        _city(brush);
      case Scene.shop:
        _shop(brush);
      case Scene.thali:
        _thali(brush);
      case Scene.car:
        _car(brush);
      case Scene.savings:
        _savings(brush);
      case Scene.lamps:
        _lamps(brush);
      case Scene.balloons:
        _balloons(brush);
      case Scene.books:
        _books(brush);
      case Scene.fields:
        _fields(brush);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.scene != scene;

  static void _beach(_Brush b) {
    b
      ..wash(0, 60, [0xFF46307F, 0xFFE4617F, 0xFFFFC57D])
      ..disc(60, 54, 14, 0xFFFFF0BE)
      ..wash(58, 100, [0xFF35B9B4, 0xFF0B6C88]);
    for (final (y, half) in [(63.0, 13.0), (68.0, 9.0), (73.0, 5.0)]) {
      b.line([60 - half, y, 60 + half, y], 0xCCFFF0BE, 1.8);
    }
    b
      ..path(
        (p) => p
          ..moveTo(0, 86)
          ..quadraticBezierTo(38, 76, 100, 84)
          ..lineTo(100, 100)
          ..lineTo(0, 100),
        0xFFF8E0B2,
      )
      ..curve(
        (p) => p
          ..moveTo(27, 90)
          ..quadraticBezierTo(27, 62, 35, 41),
        0xFF43263F,
        4,
      );
    for (final (x, y, bend) in [
      (11.0, 45.0, -10.0),
      (14.0, 28.0, -9.0),
      (33.0, 17.0, -7.0),
      (54.0, 26.0, 8.0),
      (60.0, 44.0, 11.0),
    ]) {
      b.leaf(35, 41, x, y, bend, 0xFF1D4A45);
    }
  }

  static void _hills(_Brush b) {
    b
      ..wash(0, 80, [0xFF4AA3DF, 0xFFD5EEF8])
      ..disc(74, 25, 9, 0xFFFFF2C2)
      ..area([
        -5,
        78,
        32,
        27,
        52,
        56,
        68,
        36,
        106,
        80,
        106,
        100,
        -5,
        100,
      ], 0xFF7F9CBB)
      ..area([32, 27, 21, 42, 27, 40, 32, 46, 37, 40, 43, 43], 0xFFFFFFFF)
      ..area([68, 36, 59, 47, 65, 45.5, 69, 50, 73, 45.5, 79, 48.5], 0xFFFFFFFF)
      ..path(
        (p) => p
          ..moveTo(0, 72)
          ..quadraticBezierTo(26, 56, 54, 72)
          ..quadraticBezierTo(78, 84, 100, 66)
          ..lineTo(100, 100)
          ..lineTo(0, 100),
        0xFF46877B,
      )
      ..path(
        (p) => p
          ..moveTo(0, 86)
          ..quadraticBezierTo(48, 72, 100, 88)
          ..lineTo(100, 100)
          ..lineTo(0, 100),
        0xFF27614E,
      );
    for (final (x, y, h) in [
      (24.0, 84.0, 17.0),
      (34.0, 87.0, 21.0),
      (70.0, 87.0, 18.0),
    ]) {
      b
        ..area([x, y - h, x - 6, y - 5, x + 6, y - 5], 0xFF143F34)
        ..area([x, y - h + 6, x - 7, y, x + 7, y], 0xFF143F34);
    }
  }

  static void _house(_Brush b) {
    b.wash(0, 80, [0xFF27336E, 0xFFA9558C, 0xFFFFB27D]);
    for (final (x, y) in [(25.0, 25.0), (40.0, 13.0), (72.0, 19.0)]) {
      b.disc(x, y, 1.2, 0xFFFFF6DC);
    }
    b
      ..path(
        (p) => p
          ..moveTo(0, 80)
          ..quadraticBezierTo(50, 71, 100, 80)
          ..lineTo(100, 100)
          ..lineTo(0, 100),
        0xFF2E6A50,
      )
      ..box(80.5, 64, 84.5, 80, 0xFF5A3A2C)
      ..disc(82.5, 57, 10.5, 0xFF3D8A63)
      ..disc(79, 54, 5, 0xFF54A277)
      ..box(60, 29, 67, 44, 0xFF9B3A2A)
      ..box(27, 48, 70, 81, 0xFFFFF0DB)
      ..area([20, 51, 48.5, 25, 77, 51], 0xFFD2503A)
      ..box(43, 60, 54, 81, 0xFF7A4B31, 1.5)
      ..disc(51.5, 71, 1.1, 0xFFFFD25E)
      ..disc(48.5, 41, 4.5, 0xFFFFD25E);
    for (final x in [30.5, 57.5]) {
      b
        ..box(x, 58, x + 9.5, 68, 0xFFFFD25E, 1)
        ..line([x + 4.75, 58, x + 4.75, 68], 0xFFFFF0DB, 1.2)
        ..line([x, 63, x + 9.5, 63], 0xFFFFF0DB, 1.2);
    }
  }

  static void _city(_Brush b) {
    b
      ..wash(0, 80, [0xFF191F50, 0xFF6B3A8D, 0xFFF38C80])
      ..disc(73, 24, 7, 0xFFFFF3D6);
    for (final (x, top, w) in [
      (8.0, 50.0, 14.0),
      (30.0, 40.0, 12.0),
      (44.0, 46.0, 12.0),
      (68.0, 38.0, 12.0),
      (82.0, 48.0, 14.0),
    ]) {
      b.box(x, top, x + w, 80, 0xFF6A4D9B);
    }
    for (final (x, top, w) in [
      (0.0, 60.0, 14.0),
      (15.0, 46.0, 13.0),
      (36.0, 56.0, 11.0),
      (48.0, 32.0, 14.0),
      (63.0, 54.0, 12.0),
      (76.0, 58.0, 24.0),
    ]) {
      b.box(x, top, x + w, 80, 0xFF221D4C);
      for (var row = 0; top + 4 + row * 6 < 76; row++) {
        for (var i = 0; 2.5 + i * 4 < w - 3; i++) {
          // Not everybody is at home.
          if ((x.toInt() * 5 + row * 7 + i * 3) % 5 < 2) continue;
          final (left, y) = (x + 2.5 + i * 4, top + 4 + row * 6);
          b.box(left, y, left + 2, y + 3, 0xFFFFD98A);
        }
      }
    }
    b
      ..line([55, 32, 55, 22], 0xFF221D4C, 1.6)
      ..disc(55, 21.5, 1.4, 0xFFFF6B6B)
      ..wash(80, 100, [0xFF46357C, 0xFF15163D])
      ..line([24, 86, 42, 86], 0x99FFD98A, 1.4)
      ..line([52, 90, 70, 90], 0x99FFD98A, 1.4);
  }

  static void _shop(_Brush b) {
    b
      ..wash(0, 84, [0xFF6FD3C8, 0xFFDDF7EE])
      ..box(0, 83, 100, 100, 0xFFBFA994)
      ..box(17, 32, 83, 84, 0xFFF9E6CC)
      ..box(24, 20, 76, 33, 0xFF28455F, 3)
      ..line([34, 26.5, 66, 26.5], 0xFFF9E6CC, 3)
      ..box(23, 58, 57, 79, 0xFFBDE7F3, 1.5)
      ..box(62, 56, 77, 84, 0xFF8A5638, 1.5)
      ..box(65, 60, 74, 72, 0xFFBDE7F3, 1)
      ..disc(65.5, 76, 1, 0xFFFFD25E)
      ..box(26, 73, 54, 79, 0xFFB87A4B);
    for (final (x, ink) in [
      (30.0, 0xFFF08A24),
      (36.0, 0xFFF08A24),
      (42.0, 0xFFD8392B),
      (48.0, 0xFF6DAE43),
      (52.0, 0xFF6DAE43),
    ]) {
      b.disc(x, 71.5, 3.2, ink);
    }
    for (var i = 0; i < 7; i++) {
      final left = 13.0 + i * 74 / 7;
      final ink = i.isEven ? 0xFFE4492E : 0xFFFFF8EC;
      b
        ..box(left, 38, left + 74 / 7, 51, ink)
        ..disc(left + 37 / 7, 51, 37 / 7, ink);
    }
  }

  static void _thali(_Brush b) {
    b.wash(0, 100, [0xFF8C4A30, 0xFF5E2D20]);
    for (final y in [18.0, 39.0, 60.0, 81.0]) {
      b.line([0, y, 100, y], 0x33200C06, 1);
    }
    b
      ..disc(50, 52, 43, 0x44200C06)
      ..disc(50, 50, 42, 0xFFF4F7F9)
      ..disc(50, 50, 38, 0xFFC9D2D9);
    for (final (x, y, r, ink, light) in [
      (32.0, 37.0, 11.0, 0xFFF0B02C, 0xFFFFD36B),
      (54.0, 27.0, 10.5, 0xFF4F9440, 0xFF7DBE63),
      (74.0, 42.0, 10.5, 0xFFCF4229, 0xFFF07B52),
    ]) {
      b
        ..disc(x, y, r, 0xFFF4F7F9)
        ..disc(x, y, r - 1.8, ink)
        ..disc(x - 2.5, y - 2, 1.8, light)
        ..disc(x + 3, y + 2.5, 1.3, light);
    }
    b
      ..disc(66, 67, 14, 0xFFE9BE7C)
      ..disc(61, 63, 2.2, 0xFFB97A3C)
      ..disc(69, 62, 1.5, 0xFFB97A3C)
      ..disc(70, 71, 2.4, 0xFFB97A3C)
      ..disc(62, 73, 1.6, 0xFFB97A3C)
      ..disc(36, 65, 12.5, 0xFFFFFFFF)
      ..disc(33, 61, 5, 0xFFF1EEE4)
      ..disc(40, 67, 5, 0xFFF1EEE4)
      ..line([33, 70, 36, 72], 0xFF4F9440, 1.4)
      ..line([38, 61, 41, 60], 0xFF4F9440, 1.4);
  }

  static void _car(_Brush b) {
    b
      ..wash(0, 74, [0xFF58B4EC, 0xFFFFF0D0])
      ..disc(27, 28, 8, 0xFFFFE08A)
      ..path(
        (p) => p
          ..moveTo(0, 62)
          ..quadraticBezierTo(22, 46, 48, 60)
          ..quadraticBezierTo(74, 44, 100, 58)
          ..lineTo(100, 76)
          ..lineTo(0, 76),
        0xFF7DBB7F,
      )
      ..box(0, 72, 100, 100, 0xFF454A58);
    for (final x in [8.0, 34.0, 60.0, 86.0]) {
      b.line([x, 88, x + 12, 88], 0xFFFFE08A, 2.4);
    }
    b
      ..box(40, 28, 61, 36, 0xFF8A5638, 1.5)
      ..line([46, 28, 46, 36], 0xFFE9BE7C, 1.5)
      ..line([55, 28, 55, 36], 0xFFE9BE7C, 1.5)
      ..path(
        (p) => p
          ..moveTo(27, 54)
          ..lineTo(36, 38)
          ..quadraticBezierTo(37, 36, 40, 36)
          ..lineTo(60, 36)
          ..quadraticBezierTo(63, 36, 65, 38)
          ..lineTo(76, 53)
          ..quadraticBezierTo(86, 54, 86, 60)
          ..lineTo(86, 70)
          ..quadraticBezierTo(86, 72, 84, 72)
          ..lineTo(17, 72)
          ..quadraticBezierTo(15, 72, 15, 70)
          ..lineTo(15, 58)
          ..quadraticBezierTo(15, 54, 20, 54),
        0xFFE8502F,
      )
      ..area([33, 53, 39.5, 41, 49, 41, 49, 53], 0xFFD0F0FB)
      ..area([53, 53, 53, 41, 60, 41, 69, 53], 0xFFD0F0FB)
      ..line([51, 56, 51, 70], 0xFFB93A20, 1)
      ..disc(83, 60, 2.6, 0xFFFFE9A8);
    for (final x in [32.0, 69.0]) {
      b
        ..disc(x, 72, 8, 0xFF1D2129)
        ..disc(x, 72, 3.6, 0xFFCBD2DA);
    }
  }

  static void _savings(_Brush b) {
    b
      ..wash(0, 100, [0xFFBDF3D4, 0xFF4FBF9E])
      ..oval(50, 86, 30, 5, 0x33063B2C)
      ..disc(48, 22, 10, 0xFFE59A12)
      ..disc(48, 22, 7.6, 0xFFFFC93C)
      ..line([44.5, 19, 51.5, 19], 0xFFE59A12, 1.5)
      ..line([44.5, 22, 51.5, 22], 0xFFE59A12, 1.5)
      ..line([46, 22, 50.5, 26.5], 0xFFE59A12, 1.5)
      ..curve(
        (p) => p
          ..moveTo(23, 56)
          ..cubicTo(16, 54, 14, 46, 19, 45)
          ..cubicTo(23, 45, 21, 51, 17, 50),
        0xFFF0748F,
        2.2,
      )
      ..box(33, 70, 41, 85, 0xFFF0748F, 3)
      ..box(58, 70, 66, 85, 0xFFF0748F, 3)
      ..oval(48, 58, 28, 20, 0xFFFFA1B6)
      ..oval(68, 54, 14, 13, 0xFFFFA1B6)
      ..area([59, 45, 64, 32, 73, 43], 0xFFF0748F)
      ..oval(81, 56, 5.5, 6.5, 0xFFF0748F)
      ..disc(80, 54.5, 1.1, 0xFF8E3049)
      ..disc(82.5, 57.5, 1.1, 0xFF8E3049)
      ..disc(70, 50, 2, 0xFF3A2230)
      ..line([41, 39.5, 55, 39.5], 0xFFB74A68, 2.4);
  }

  static void _lamps(_Brush b) {
    b.glow(50, 48, 62, [0xFF7A2A6B, 0xFF1C0A30]);
    for (final (x, y, r) in [
      (17.0, 34.0, 5.0),
      (28.0, 18.0, 3.5),
      (76.0, 20.0, 5.0),
      (85.0, 40.0, 3.5),
      (66.0, 11.0, 2.5),
    ]) {
      b.disc(x, y, r, 0x66FFC163);
    }
    b
      ..glow(50, 42, 30, [0xCCFFC45A, 0x00FFC45A])
      ..path(
        (p) => p
          ..moveTo(50, 19)
          ..cubicTo(66, 40, 62, 60, 50, 61)
          ..cubicTo(38, 60, 34, 40, 50, 19),
        0xFFFF9B21,
      )
      ..path(
        (p) => p
          ..moveTo(50, 33)
          ..cubicTo(58, 46, 56, 59, 50, 60)
          ..cubicTo(44, 59, 42, 46, 50, 33),
        0xFFFFF4BE,
      )
      ..path(
        (p) => p
          ..moveTo(17, 63)
          ..cubicTo(20, 84, 36, 90, 50, 90)
          ..cubicTo(64, 90, 80, 84, 83, 63),
        0xFFC8562B,
      )
      ..oval(50, 63, 33, 7, 0xFFF08C4A)
      ..oval(50, 63.5, 28, 4.8, 0xFF7B2C16)
      ..line([50, 56, 50, 64], 0xFF4A1A0E, 2);
    for (var i = 0; i < 5; i++) {
      final x = 30.0 + i * 10;
      b.disc(x, 76.5 + 3.5 * cos((i - 2) * 0.55), 2, 0xFFFFD25E);
    }
  }

  static void _balloons(_Brush b) {
    b.wash(0, 100, [0xFF9CC9FF, 0xFFFFD6E6]);
    for (final (x, y, ink) in [
      (18.0, 62.0, 0xFF5B6BF0),
      (26.0, 74.0, 0xFFFFB627),
      (77.0, 66.0, 0xFFF0527A),
      (84.0, 54.0, 0xFF35B88A),
      (72.0, 80.0, 0xFF5B6BF0),
      (31.0, 86.0, 0xFF35B88A),
      (14.0, 44.0, 0xFFF0527A),
    ]) {
      b.box(x, y, x + 3.4, y + 2, ink, 0.6);
    }
    for (final (x, y, ink) in [
      (33.0, 38.0, 0xFFF0527A),
      (65.0, 34.0, 0xFFFFB627),
      (50.0, 50.0, 0xFF5B6BF0),
    ]) {
      b
        ..curve(
          (p) => p
            ..moveTo(x, y + 18)
            ..quadraticBezierTo(x, y + 34, 50, 96),
          0xFF7F6F93,
          1,
        )
        ..area([x, y + 16, x - 2.6, y + 21, x + 2.6, y + 21], ink)
        ..oval(x, y, 15, 18, ink)
        ..oval(x - 5, y - 7, 3, 5, 0x88FFFFFF);
    }
  }

  static void _books(_Brush b) {
    b
      ..wash(0, 80, [0xFFFFE7B8, 0xFFF7AE72])
      ..box(0, 80, 100, 100, 0xFF80502F);
    for (final (left, top, right, height, ink) in [
      (20.0, 67.0, 80.0, 13.0, 0xFF2F55A8),
      (26.0, 56.0, 76.0, 11.0, 0xFFD54747),
      (23.0, 44.0, 71.0, 12.0, 0xFF2E8D6A),
    ]) {
      b
        ..box(left, top, right, top + height, ink, 2.5)
        ..box(left + 8, top + 2.4, right, top + height - 2.4, 0xFFFFF7E6)
        ..line(
          [left + 12, top + height / 2, right, top + height / 2],
          0xFFDCCFB4,
          0.8,
        );
    }
    b
      ..path(
        (p) => p
          ..moveTo(33, 31)
          ..lineTo(33, 41)
          ..quadraticBezierTo(48, 47, 63, 41)
          ..lineTo(63, 31),
        0xFF1D1933,
      )
      ..area([48, 17, 80, 28, 48, 39, 16, 28], 0xFF2D2650)
      ..line([48, 28, 76, 30, 76, 42], 0xFFFFC93C, 1.8)
      ..area([76, 40, 73, 49, 79, 49], 0xFFFFC93C);
  }

  static void _fields(_Brush b) {
    b
      ..wash(0, 56, [0xFF66C1F0, 0xFFFFF3D0])
      ..disc(30, 31, 10, 0xFFFFD45E)
      ..path(
        (p) => p
          ..moveTo(0, 54)
          ..quadraticBezierTo(24, 42, 50, 53)
          ..quadraticBezierTo(78, 40, 100, 52)
          ..lineTo(100, 60)
          ..lineTo(0, 60),
        0xFF7FB57A,
      )
      ..box(0, 56, 100, 100, 0xFF8CC24F);
    // Furrows that meet far away.
    for (var i = -5; i <= 5; i++) {
      final x = 50.0 + i * 24;
      b.area([50.0 + i * 3, 56, x - 6, 100, x + 6, 100], 0xFF5B9E3E);
    }
    b
      ..box(65, 45, 78, 57, 0xFFF9E6CC)
      ..area([62, 46, 71.5, 37, 81, 46], 0xFFB9502F)
      ..box(69.5, 50, 73.5, 57, 0xFF7A4B31)
      ..box(86, 46, 88, 58, 0xFF5A3A2C)
      ..disc(87, 42, 7, 0xFF3D8A56);
  }
}

/// Simple shapes on a field of 100 by 100.
class _Brush {
  const _Brush(this.canvas);

  final Canvas canvas;

  void wash(double top, double bottom, List<int> inks) {
    final area = Rect.fromLTRB(0, top, 100, bottom);
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [for (final ink in inks) Color(ink)],
        ).createShader(area),
    );
  }

  void glow(double x, double y, double r, List<int> inks) {
    final area = Rect.fromCircle(center: Offset(x, y), radius: r);
    canvas.drawRect(
      inks.last >>> 24 == 0 ? area : const Rect.fromLTWH(0, 0, 100, 100),
      Paint()
        ..shader = RadialGradient(colors: [for (final ink in inks) Color(ink)])
            .createShader(area),
    );
  }

  void disc(double x, double y, double r, int ink) =>
      canvas.drawCircle(Offset(x, y), r, Paint()..color = Color(ink));

  void oval(double x, double y, double rx, double ry, int ink) =>
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
        Paint()..color = Color(ink),
      );

  void box(
    double left,
    double top,
    double right,
    double bottom,
    int ink, [
    double corner = 0,
  ]) => canvas.drawRRect(
    RRect.fromLTRBR(left, top, right, bottom, Radius.circular(corner)),
    Paint()..color = Color(ink),
  );

  /// Points as x and y, one after the other.
  void area(List<double> points, int ink) =>
      canvas.drawPath(_through(points)..close(), Paint()..color = Color(ink));

  void line(List<double> points, int ink, double width) =>
      canvas.drawPath(_through(points), _stroke(ink, width));

  void path(void Function(Path path) draw, int ink) {
    final path = Path();
    draw(path);
    canvas.drawPath(path..close(), Paint()..color = Color(ink));
  }

  void curve(void Function(Path path) draw, int ink, double width) {
    final path = Path();
    draw(path);
    canvas.drawPath(path, _stroke(ink, width));
  }

  /// From its stem to its tip, hanging down by [bend].
  void leaf(
    double x,
    double y,
    double tipX,
    double tipY,
    double bend,
    int ink,
  ) {
    final (midX, midY) = ((x + tipX) / 2, (y + tipY) / 2 - 7);
    path(
      (p) => p
        ..moveTo(x, y)
        ..quadraticBezierTo(midX, midY - 3, tipX, tipY)
        ..quadraticBezierTo(midX + bend * 0.2, midY + 5, x, y),
      ink,
    );
  }

  static Path _through(List<double> points) {
    final path = Path()..moveTo(points[0], points[1]);
    for (var i = 2; i < points.length; i += 2) {
      path.lineTo(points[i], points[i + 1]);
    }
    return path;
  }

  static Paint _stroke(int ink, double width) => Paint()
    ..color = Color(ink)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
}
