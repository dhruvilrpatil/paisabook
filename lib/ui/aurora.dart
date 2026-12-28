import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'ground_light.dart';
import 'theme.dart';

/// A calm aurora that hangs from the top of a page and drifts towards a finger or a
/// mouse. Pages move over it; it never moves with them. After React Bits' Aurora.
///
/// The light is a net of a few hundred coloured points, which costs much less than
/// working out every pixel.
class Aurora extends StatefulWidget {
  const Aurora({super.key});

  @override
  State<Aurora> createState() => _AuroraState();
}

class _AuroraState extends State<Aurora> {
  final _light = _AuroraLight();

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LivingGround(_light);
}

/// Lengths are parts of the height of the page, and `x` counts from its middle.
class _AuroraLight extends GroundLight {
  /// The `x` of a part of the width. A phone shows as many waves as a wide window,
  /// only narrower ones.
  static double _place(double across, Size page) =>
      (across - 0.5) * max(page.width / page.height, 1.2);

  /// Where somebody pointed last, as a part of the width, and how much the light has
  /// followed so far.
  double _across = 0.5;
  double _reach = 0;

  /// The same as the `x` of the page that is drawn.
  double _x = 0;

  @override
  void rest() {
    _reach = 0;
    super.rest();
  }

  @override
  void move(double step) {
    if (finger case final at?) {
      if (_reach < 0.01) _across = at.dx;
      _across += (at.dx - _across) * GroundLight.part(step, 0.6);
      _reach += (1 - _reach) * GroundLight.part(step, 0.9);
    } else {
      _reach -= _reach * GroundLight.part(step, 1.4);
    }
  }

  /// How far down it hangs. Waves of different length, so that the same shape hardly
  /// ever comes back.
  double _hem(double x) {
    final bend = sin(1.9 * x + 0.13 * time);
    final wave =
        0.7 * sin(2.6 * x + 0.9 * bend - 0.17 * time) +
        0.3 * sin(6.1 * x + 1.4 * bend + 0.29 * time);
    final hem = 0.38 + 0.13 * wave + 0.08 * _near(x);
    return -0.25 + (hem + 0.25) * shown;
  }

  double _near(double x) =>
      _reach == 0 ? 0 : _reach * exp(-pow((x - _x) / 0.38, 2));

  /// How strong it is at a point that lies [rise] above its hem.
  double _strength(double x, double y, double rise) {
    final body = pow(GroundLight.ease((rise + 0.2) / 0.53), 1.9);
    final folds = 0.88 + 0.12 * sin(3.1 * x - 0.12 * time + 1.2 * y);
    return min(body * folds * (1 + 0.2 * _near(x)), 1) * HeadColors.depth(y);
  }

  /// Which colour it has, from 0 on the left to 1 on the right of the page.
  double _tint(double across, double rise) =>
      (across + 0.07 * sin(0.09 * time) + 0.05 * max(rise, 0)).clamp(0.0, 1.0);

  static const _rows = 18;

  @override
  void paint(Canvas canvas, Size size) {
    _x = _place(_across, size);
    canvas.drawRect(Offset.zero & size, Paint()..color = HeadColors.night);
    final columns = (size.width / 14).round().clamp(20, 120);
    final count = (columns + 1) * (_rows + 1);
    final points = Float32List(count * 2);
    final colors = Int32List(count);
    var i = 0;
    for (var column = 0; column <= columns; column++) {
      final across = column / columns;
      final x = _place(across, size);
      final hem = _hem(x);
      // Above this it does not change any more, and below the other it is dark.
      final (from, to) = (max(hem - 0.33, 0.0), max(hem + 0.2, 0.0));
      for (var row = 0; row <= _rows; row++) {
        final y = row == 0 ? 0.0 : from + (to - from) * (row - 1) / (_rows - 1);
        final rise = hem - y;
        points[i * 2] = across * size.width;
        points[i * 2 + 1] = y * size.height;
        colors[i++] = _mix(_tint(across, rise), _strength(x, y, rise));
      }
    }
    drawNet(canvas, points, colors, columns, _rows);
  }

  static int _mix(double tint, double strength) {
    const lights = HeadColors.lights;
    final at = tint * (lights.length - 1);
    final i = min(at.floor(), lights.length - 2);
    final (a, b, t) = (lights[i], lights[i + 1], at - i);
    return GroundLight.mix(
      HeadColors.night,
      a.r + (b.r - a.r) * t,
      a.g + (b.g - a.g) * t,
      a.b + (b.b - a.b) * t,
      strength,
    );
  }
}

/// Fills a net of [columns] by [rows] cells. Its points come column after column, from
/// the top down, and the colours flow from one to the next.
void drawNet(
  Canvas canvas,
  Float32List points,
  Int32List colors,
  int columns,
  int rows,
) {
  final corners = Uint16List(columns * rows * 6);
  var i = 0;
  for (var column = 0; column < columns; column++) {
    for (var row = 0; row < rows; row++) {
      final here = column * (rows + 1) + row;
      final right = here + rows + 1;
      for (final corner in [
        here,
        right,
        here + 1,
        right,
        right + 1,
        here + 1,
      ]) {
        corners[i++] = corner;
      }
    }
  }
  final net = ui.Vertices.raw(
    VertexMode.triangles,
    points,
    colors: colors,
    indices: corners,
  );
  canvas.drawVertices(net, BlendMode.dst, Paint());
  net.dispose();
}
