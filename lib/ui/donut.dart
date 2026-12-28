import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

/// A ring whose parts are shares of a whole. It opens like a fan, flows into every
/// new division, and the chosen part steps out of it.
///
/// Each part has the colour of what it stands for, with names beside the ring. It is
/// silent for screen readers; the names are not.
class Donut extends StatefulWidget {
  const Donut({
    super.key,
    required this.shares,
    required this.colors,
    required this.chosen,
    required this.onChosen,
    required this.child,
    this.size = 176,
  });

  /// In ten-thousandths, largest first. Empty shows a faint ring.
  final List<int> shares;

  /// One for each of [shares].
  final List<Color> colors;
  final int? chosen;

  /// Null when the ring itself is touched beside its parts.
  final ValueChanged<int?> onChosen;

  /// Stands in the middle.
  final Widget child;
  final double size;

  /// The hole, and the ring at rest, as a part of the radius.
  static const hole = 0.5;
  static const rim = 0.91;

  @override
  State<Donut> createState() => _DonutState();
}

class _DonutState extends State<Donut> with TickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  late final _step = AnimationController.unbounded(vsync: this, value: 1);
  int? _before;

  /// The division it comes from, and the one it goes to. At first there is none.
  List<double> _from = const [];
  late List<double> _to = _partsOf(widget.shares);

  /// The colours it comes from.
  List<Color> _faded = const [];
  bool _started = false;

  double get _t => Curves.easeOutCubic.transform(_open.value);

  /// The colours at this moment, on the way to [to]. A part that closes keeps its
  /// own.
  List<Color> _blend(List<Color> to) => [
    for (var i = 0; i < max(_faded.length, to.length); i++)
      i >= to.length
          ? _faded[i]
          : i >= _faded.length
          ? to[i]
          : Color.lerp(_faded[i], to[i], _t)!,
  ];

  static List<double> _partsOf(List<int> shares) {
    final whole = shares.fold(0, (sum, share) => sum + share);
    return [for (final share in shares) share / whole];
  }

  /// The division at this moment.
  List<double> get _parts {
    final t = _t;
    double at(List<double> parts, int i) => i < parts.length ? parts[i] : 0;
    return [
      for (var i = 0; i < max(_from.length, _to.length); i++)
        at(_from, i) + (at(_to, i) - at(_from, i)) * t,
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _flow();
  }

  @override
  void didUpdateWidget(Donut old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.shares, widget.shares)) {
      _faded = _blend(old.colors);
      _from = _parts;
      _to = _partsOf(widget.shares);
      _flow();
    }
    if (old.chosen != widget.chosen) {
      _before = old.chosen;
      if (isStill(context)) {
        _step.value = 1;
      } else {
        _step.value = 0;
        unawaited(springTo(_step, 1, PaisaSprings.lively));
      }
    }
  }

  void _flow() {
    if (isStill(context)) {
      _open.value = 1;
    } else {
      unawaited(_open.forward(from: 0));
    }
  }

  void _touch(Offset at) {
    final centre = Offset(widget.size / 2, widget.size / 2);
    final from = at - centre;
    final radius = widget.size / 2;
    if (from.distance < radius * Donut.hole || from.distance > radius) {
      return widget.onChosen(null);
    }
    var angle = (atan2(from.dy, from.dx) + pi / 2) % (2 * pi);
    final whole = widget.shares.fold(0, (sum, share) => sum + share);
    for (final (i, share) in widget.shares.indexed) {
      angle -= share / whole * 2 * pi;
      if (angle <= 0) {
        HapticFeedback.selectionClick();
        return widget.onChosen(i == widget.chosen ? null : i);
      }
    }
  }

  @override
  void dispose() {
    _open.dispose();
    _step.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: widget.shares.isEmpty
                    ? null
                    : (details) => _touch(details.localPosition),
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_open, _step]),
                    builder: (_, _) => CustomPaint(
                      painter: _DonutPainter(
                        parts: _parts,
                        chosen: widget.chosen,
                        before: _before,
                        step: _step.value,
                        colors: _blend(widget.colors),
                        ink: colors.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: SizedBox.square(
              dimension: widget.size * Donut.hole * 0.78,
              child: Center(
                child: FittedBox(fit: BoxFit.scaleDown, child: widget.child),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.parts,
    required this.chosen,
    required this.before,
    required this.step,
    required this.colors,
    required this.ink,
  });

  /// As parts of a whole turn.
  final List<double> parts;
  final int? chosen;
  final int? before;
  final double step;
  final List<Color> colors;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    final centre = size.center(Offset.zero);
    void part(double from, double sweep, Color color, double out) {
      final isWhole = sweep >= 2 * pi - 0.001;
      // Two pixels stay free between neighbours.
      final gap = 1.2 / (radius * 0.7);
      if (sweep <= 2 * gap) return;
      final outer = Rect.fromCircle(
        center: centre,
        radius: radius * (Donut.rim + 0.09 * out),
      );
      final inner = Rect.fromCircle(
        center: centre,
        radius: radius * (Donut.hole + 0.02 * out),
      );
      // An arc that ends where it begins is nothing at all. So a part that is
      // everything needs circles.
      final path = isWhole
          ? (Path()
              ..fillType = PathFillType.evenOdd
              ..addOval(outer)
              ..addOval(inner))
          : (Path()
              ..arcTo(outer, from + gap, sweep - 2 * gap, true)
              ..arcTo(inner, from + sweep - gap, -(sweep - 2 * gap), false)
              ..close());
      canvas.drawPath(path, Paint()..color = color);
    }

    if (parts.isEmpty) {
      part(-pi / 2, 2 * pi, ink.withValues(alpha: 0.12), 0);
      return;
    }
    var from = -pi / 2;
    for (final (i, share) in parts.indexed) {
      final sweep = share * 2 * pi;
      final out = i == chosen
          ? step
          : i == before
          ? 1 - step
          : 0.0;
      final color = colors[i];
      // The others step back while one is chosen.
      final alpha = chosen == null || i == chosen ? 1.0 : 0.45;
      part(from, sweep, color.withValues(alpha: alpha), out.clamp(0.0, 1.3));
      from += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.step != step ||
      old.chosen != chosen ||
      !listEquals(old.parts, parts) ||
      !listEquals(old.colors, colors) ||
      old.ink != ink;
}
