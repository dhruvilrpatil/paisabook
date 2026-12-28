import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

/// A tank that fills to a share of a whole. The surface sloshes when the level
/// changes and then settles. After React Bits' Slosh Gauge.
///
/// Drawn for the night at the top of a page, beside words that say the exact share.
/// So it is silent for screen readers.
class SloshGauge extends StatefulWidget {
  const SloshGauge({
    super.key,
    required this.percent,
    this.width = 52,
    this.height = 96,
  });

  /// May be above 100; the tank is then full and changes colour.
  final int percent;
  final double width;
  final double height;

  @override
  State<SloshGauge> createState() => _SloshGaugeState();
}

class _SloshGaugeState extends State<SloshGauge> with TickerProviderStateMixin {
  late final _level = AnimationController.unbounded(vsync: this);
  late final _slosh = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
    value: 1,
  );
  bool _started = false;

  double get _target => min(widget.percent, 100) / 100;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _go();
  }

  @override
  void didUpdateWidget(SloshGauge old) {
    super.didUpdateWidget(old);
    if (old.percent != widget.percent) _go();
  }

  void _go() {
    if (isStill(context)) {
      _level.value = _target;
      return;
    }
    unawaited(springTo(_level, _target, PaisaSprings.trailing));
    unawaited(_slosh.forward(from: 0));
  }

  @override
  void dispose() {
    _level.dispose();
    _slosh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final liquid = widget.percent > 100
        ? colors.attention
        : widget.percent >= 80
        ? colors.waiting
        : colors.brand;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_level, _slosh]),
          builder: (_, _) => CustomPaint(
            size: Size(widget.width, widget.height),
            painter: _TankPainter(
              level: _level.value.clamp(0, 1.04),
              slosh: _slosh.value,
              liquid: liquid,
            ),
          ),
        ),
      ),
    );
  }
}

class _TankPainter extends CustomPainter {
  _TankPainter({
    required this.level,
    required this.slosh,
    required this.liquid,
  });

  final double level;

  /// 0 when the level has just changed, 1 when the surface is calm.
  final double slosh;
  final Color liquid;

  @override
  void paint(Canvas canvas, Size size) {
    final tank = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(14),
    );
    canvas
      ..drawRRect(tank, Paint()..color = const Color(0x24FFFFFF))
      ..save()
      ..clipRRect(tank);
    if (level > 0) {
      final calm = 1 - slosh;
      _wave(canvas, size, calm * 7, slosh * 11 + 1.8, 0.45);
      _wave(canvas, size, calm * 6, slosh * 14, 1);
    }
    canvas.restore();
    // A scale from empty to full, with a longer line at the half.
    for (var tenth = 1; tenth < 10; tenth++) {
      final y = size.height * (1 - tenth / 10);
      final length = tenth == 5 ? 12.0 : 6.0;
      final covered = 1 - y / size.height < level;
      canvas.drawLine(
        Offset(size.width - length, y),
        Offset(size.width, y),
        Paint()
          ..color = covered ? const Color(0x59062318) : const Color(0x66FFFFFF)
          ..strokeWidth = 1,
      );
    }
  }

  void _wave(
    Canvas canvas,
    Size size,
    double height,
    double phase,
    double opacity,
  ) {
    final surface = size.height * (1 - level);
    final path = Path()..moveTo(0, size.height);
    for (var step = 0; step <= 24; step++) {
      final x = step / 24;
      path.lineTo(
        x * size.width,
        surface + height * sin(2 * pi * x * 0.9 + phase),
      );
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = liquid.withValues(alpha: liquid.a * opacity),
    );
  }

  @override
  bool shouldRepaint(_TankPainter old) =>
      old.level != level || old.slosh != slosh || old.liquid != liquid;
}
