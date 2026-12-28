import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The same number for the same text on every device.
int seedOf(String text) {
  var hash = 7;
  for (final unit in text.codeUnits) {
    // Small enough to stay exact in a browser as well.
    hash = (hash * 31 + unit) & 0x1fffffff;
  }
  return hash;
}

/// A rosette drawn from an ID, so every book and member has its own. It helps
/// people recognise something at a glance; the words beside it say what it is.
class Seal extends StatelessWidget {
  const Seal(this.id, {super.key, this.size = 52, this.faded = false});

  final String id;
  final double size;
  final bool faded;

  static Color inkOf(String id, PaisaColors colors) =>
      colors.inks[seedOf(id) % colors.inks.length];

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          painter: _SealPainter(
            seedOf(id),
            faded ? colors.muted : inkOf(id, colors),
            colors.raised,
          ),
        ),
      ),
    );
  }
}

class _SealPainter extends CustomPainter {
  _SealPainter(this.seed, this.ink, this.ground);

  final int seed;
  final Color ink;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    final centre = size.center(Offset.zero);
    canvas.drawCircle(centre, radius, Paint()..color = ground);
    final petals = 5 + (seed ~/ 7) % 5;
    final folds = 2 + (seed ~/ 41) % 3;
    final tilt = (seed ~/ 211) % 360 * pi / 180;
    final paint = Paint()
      ..color = ink.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(radius / 30, 0.7)
      ..isAntiAlias = true;
    const rings = 7;
    const steps = 150;
    final points = Float32List((steps + 1) * 2);
    for (var ring = 0; ring < rings; ring++) {
      final shift = ring * 2 * pi / rings;
      for (var step = 0; step <= steps; step++) {
        final angle = step / steps * 2 * pi;
        final r =
            radius *
            (0.54 +
                0.24 * cos(petals * angle + shift) +
                0.13 * cos(folds * angle - shift));
        points[step * 2] = centre.dx + r * cos(angle + tilt);
        points[step * 2 + 1] = centre.dy + r * sin(angle + tilt);
      }
      canvas.drawRawPoints(PointMode.polygon, points, paint);
    }
  }

  @override
  bool shouldRepaint(_SealPainter old) =>
      old.seed != seed || old.ink != ink || old.ground != ground;
}
