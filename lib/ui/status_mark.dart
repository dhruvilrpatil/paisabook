import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

enum Mark { idle, working, done, waiting, offline, attention }

/// A small sign for how something is going. It changes from a ring to an arc, a
/// check, a clock or an exclamation mark without jumping. After React Bits'
/// Status Mark.
///
/// Always stands beside words that say the same, so it is silent for screen
/// readers.
class StatusMark extends StatefulWidget {
  const StatusMark(this.mark, {super.key, this.size = 20, this.color});

  final Mark mark;
  final double size;

  /// Replaces the usual colour of the mark, for coloured backgrounds.
  final Color? color;

  @override
  State<StatusMark> createState() => _StatusMarkState();
}

class _StatusMarkState extends State<StatusMark> with TickerProviderStateMixin {
  late final _change = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    value: 1,
  );
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late _Shape _from = _Shape.of(widget.mark);

  _Shape get _now => _Shape.lerp(
    _from,
    _Shape.of(widget.mark),
    Curves.easeInOutCubic.transform(_change.value),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _keepTurning();
  }

  @override
  void didUpdateWidget(StatusMark old) {
    super.didUpdateWidget(old);
    if (old.mark == widget.mark) return;
    _from = _Shape.lerp(
      _from,
      _Shape.of(old.mark),
      Curves.easeInOutCubic.transform(_change.value),
    );
    isStill(context) ? _change.value = 1 : _change.forward(from: 0);
    _keepTurning();
  }

  void _keepTurning() {
    if (widget.mark == Mark.working && !isStill(context)) {
      if (!_turn.isAnimating) _turn.repeat();
    } else {
      // It stays where it is while the ring closes.
      _turn.stop();
    }
  }

  @override
  void dispose() {
    _change.dispose();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final color =
        widget.color ??
        switch (widget.mark) {
          Mark.idle || Mark.offline => colors.muted,
          Mark.working => colors.brand,
          Mark.done => colors.brand,
          Mark.waiting => colors.waiting,
          Mark.attention => colors.attention,
        };
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_change, _turn]),
          builder: (_, _) => CustomPaint(
            size: Size.square(widget.size),
            painter: _MarkPainter(_now, _turn.value, color),
          ),
        ),
      ),
    );
  }
}

/// How much of each part is drawn, from 0 to 1.
@immutable
class _Shape {
  const _Shape({
    this.ring = 1,
    this.track = 0,
    this.check = 0,
    this.bang = 0,
    this.hands = 0,
    this.slash = 0,
  });

  factory _Shape.of(Mark mark) => switch (mark) {
    Mark.idle => const _Shape(),
    Mark.working => const _Shape(ring: 0.28, track: 1),
    Mark.done => const _Shape(check: 1),
    Mark.waiting => const _Shape(hands: 1),
    Mark.offline => const _Shape(slash: 1),
    Mark.attention => const _Shape(bang: 1),
  };

  factory _Shape.lerp(_Shape a, _Shape b, double t) {
    double mix(double from, double to) => from + (to - from) * t;
    return _Shape(
      ring: mix(a.ring, b.ring),
      track: mix(a.track, b.track),
      check: mix(a.check, b.check),
      bang: mix(a.bang, b.bang),
      hands: mix(a.hands, b.hands),
      slash: mix(a.slash, b.slash),
    );
  }

  final double ring;
  final double track;
  final double check;
  final double bang;
  final double hands;
  final double slash;

  @override
  bool operator ==(Object other) =>
      other is _Shape &&
      other.ring == ring &&
      other.track == track &&
      other.check == check &&
      other.bang == bang &&
      other.hands == hands &&
      other.slash == slash;

  @override
  int get hashCode => Object.hash(ring, track, check, bang, hands, slash);
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.shape, this.turn, this.color);

  final _Shape shape;
  final double turn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(s * 0.09, 1.5)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final ring = Rect.fromCircle(
      center: Offset(s / 2, s / 2),
      radius: s / 2 - stroke.strokeWidth / 2,
    );
    if (shape.track > 0) {
      canvas.drawOval(
        ring,
        Paint()
          ..color = color.withValues(alpha: 0.25 * shape.track)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke.strokeWidth,
      );
    }
    canvas.drawArc(
      ring,
      -pi / 2 + turn * 2 * pi,
      2 * pi * shape.ring,
      false,
      stroke,
    );
    void line(List<Offset> points, double amount) {
      if (amount <= 0) return;
      final path = Path()..moveTo(points.first.dx * s, points.first.dy * s);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx * s, point.dy * s);
      }
      final metric = path.computeMetrics().first;
      canvas.drawPath(metric.extractPath(0, metric.length * amount), stroke);
    }

    line(const [
      Offset(0.30, 0.52),
      Offset(0.44, 0.66),
      Offset(0.70, 0.37),
    ], shape.check);
    line(const [Offset(0.5, 0.28), Offset(0.5, 0.54)], shape.bang);
    if (shape.bang > 0.5) {
      canvas.drawCircle(
        Offset(s * 0.5, s * 0.71),
        stroke.strokeWidth * 0.62,
        Paint()..color = color,
      );
    }
    line(const [
      Offset(0.5, 0.27),
      Offset(0.5, 0.52),
      Offset(0.66, 0.60),
    ], shape.hands);
    line(const [Offset(0.32, 0.68), Offset(0.68, 0.32)], shape.slash);
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.shape != shape || old.turn != turn || old.color != color;
}
