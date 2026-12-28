import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../domain/figures.dart' show percentages;
import 'donut.dart';
import 'motion.dart';
import 'theme.dart';

/// Where the name of a part stands. A line runs from the ring over [knee] to [end],
/// where the words begin on the right side, or end on the left.
@immutable
class RingLabel {
  const RingLabel({
    required this.part,
    required this.start,
    required this.knee,
    required this.end,
    required this.room,
    required this.isRight,
  });

  final int part;
  final Offset start;
  final Offset knee;
  final Offset end;

  /// How wide the words may be.
  final double room;
  final bool isRight;
}

/// Places the names of [shares], largest first, around a ring of the size [ring] in
/// the middle of [area]. Names on one side keep the distance [line], and the largest
/// parts come first when there is no room for all. Tiny parts get none.
List<RingLabel> ringLabels(
  List<int> shares, {
  required Size area,
  required double ring,
  required double line,
}) {
  final whole = shares.fold(0, (sum, share) => sum + share);
  final rim = ring / 2 * Donut.rim;
  final centre = area.center(Offset.zero);
  final wanted = <(int, double)>[];
  var angle = -pi / 2;
  for (final (part, share) in shares.indexed) {
    final sweep = share / whole * 2 * pi;
    if (share * 50 >= whole) wanted.add((part, angle + sweep / 2));
    angle += sweep;
  }
  final labels = <RingLabel>[];
  for (final isRight in [true, false]) {
    final side =
        [
            for (final (part, at) in wanted)
              // The bottom belongs to the right side.
              if ((cos(at) > -0.0001) == isRight) (part, at),
          ].take(max(area.height ~/ line, 0)).toList()
          ..sort((a, b) => sin(a.$2).compareTo(sin(b.$2)));
    final heights = [
      for (final (_, at) in side) centre.dy + (rim + 14) * sin(at),
    ];
    // First each is pushed below the one before, then all up into the area.
    var free = line / 2;
    for (var i = 0; i < heights.length; i++) {
      heights[i] = max(heights[i], free);
      free = heights[i] + line;
    }
    free = area.height - line / 2;
    for (var i = heights.length - 1; i >= 0; i--) {
      heights[i] = min(heights[i], free);
      free = heights[i] - line;
    }
    for (final (i, (part, at)) in side.indexed) {
      final y = heights[i];
      final away = (y - centre.dy).abs();
      final reach = rim + 8;
      // Half the width of the ring at this height, with some distance.
      final half = away < reach ? sqrt(reach * reach - away * away) : 0.0;
      // A name that had to give way to another may stand beside the ring.
      final bend = max(((rim + 12) * cos(at)).abs(), half);
      final end = bend + 12;
      final room = area.width / 2 - end - 8;
      if (room < 28) continue;
      final direction = isRight ? 1 : -1;
      labels.add(
        RingLabel(
          part: part,
          start: centre + Offset(cos(at), sin(at)) * rim,
          knee: Offset(centre.dx + direction * bend, y),
          end: Offset(centre.dx + direction * end, y),
          room: room,
          isRight: isRight,
        ),
      );
    }
  }
  return labels;
}

/// A ring with the name of each part around it, and how much it is in percent on it.
/// Silent for screen readers, so a list has to say the same.
class LabelledRing extends StatelessWidget {
  const LabelledRing({
    super.key,
    required this.shares,
    required this.names,
    required this.colors,
    required this.onPressed,
    required this.child,
  });

  /// In ten-thousandths, largest first.
  final List<int> shares;

  /// One for each of [shares], as are [colors].
  final List<String> names;
  final List<Color> colors;
  final ValueChanged<int> onPressed;

  /// Stands in the middle.
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final ring = (constraints.maxWidth * 0.5).clamp(140.0, 250.0);
      final style = Theme.of(context).textTheme.bodySmall!
          .copyWith(fontSize: 12, height: 1.3);
      final line = MediaQuery.textScalerOf(context).scale(12) * 1.3 + 2;
      final area = Size(constraints.maxWidth, ring + 2 * max(line, 26));
      final labels = ringLabels(shares, area: area, ring: ring, line: line);
      final percents = percentages(shares);
      return SizedBox.fromSize(
        size: area,
        child: Stack(
          children: [
            Center(
              child: Donut(
                size: ring,
                shares: shares,
                colors: colors,
                chosen: null,
                onChosen: (part) {
                  if (part != null) onPressed(part);
                },
                child: child,
              ),
            ),
            Positioned.fill(
              child: ExcludeSemantics(
                child: _Appear(
                  // Again whenever the ring flows into another division.
                  key: ValueKey(Object.hashAll([...shares, ...names])),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _Lines(
                              labels,
                              PaisaColors.of(context).outline,
                            ),
                          ),
                        ),
                      ),
                      ..._percents(area, ring, percents),
                      for (final label in labels)
                        _name(label, line, style, percents),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _name(
    RingLabel label,
    double line,
    TextStyle style,
    List<int> percents,
  ) => Positioned(
    left: label.isRight ? label.end.dx + 4 : label.end.dx - 4 - label.room,
    top: label.end.dy - line / 2,
    width: label.room,
    height: line,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onPressed(label.part),
      child: Text(
        _isWide(shares[label.part])
            ? names[label.part]
            : '${names[label.part]} ${percents[label.part]}%',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: label.isRight ? TextAlign.start : TextAlign.end,
        style: style,
      ),
    ),
  );

  int get _whole => shares.fold(0, (sum, share) => sum + share);

  /// Whether the percentage has room on a part. Otherwise its name has it.
  bool _isWide(int share) => share * 100 >= 6 * _whole;

  Iterable<Widget> _percents(Size area, double ring, List<int> percents) sync* {
    final radius = ring / 2 * (Donut.hole + Donut.rim) / 2;
    var angle = -pi / 2;
    for (final (i, share) in shares.indexed) {
      final sweep = share / _whole * 2 * pi;
      final at = angle + sweep / 2;
      angle += sweep;
      if (!_isWide(share)) continue;
      final centre =
          area.center(Offset.zero) + Offset(cos(at), sin(at)) * radius;
      yield Positioned.fromRect(
        rect: Rect.fromCenter(center: centre, width: 44, height: 20),
        child: IgnorePointer(
          child: Center(
            child: Text(
              '${percents[i]}%',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1,
                // Whichever of the two can be read better on it.
                color: colors[i].computeLuminance() > 0.179
                    ? Colors.black
                    : Colors.white,
              ),
            ),
          ),
        ),
      );
    }
  }
}

/// Comes in once the ring has opened.
class _Appear extends StatelessWidget {
  const _Appear({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => isStill(context)
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: const Interval(0.5, 1, curve: Curves.easeOut),
          builder: (_, value, child) => Opacity(opacity: value, child: child),
          child: child,
        );
}

class _Lines extends CustomPainter {
  _Lines(this.labels, this.color);

  final List<RingLabel> labels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final label in labels) {
      canvas.drawPath(
        Path()
          ..moveTo(label.start.dx, label.start.dy)
          ..lineTo(label.knee.dx, label.knee.dy)
          ..lineTo(label.end.dx, label.end.dy),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Lines old) =>
      old.color != color || !listEquals(old.labels, labels);
}
