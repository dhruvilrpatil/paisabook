import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

/// A choice between a few options. The marker stretches across the gap and
/// squashes into place. After React Bits' Rubber Segment.
///
/// Options stand below each other when their words do not fit side by side.
class RubberSegment<T> extends StatefulWidget {
  const RubberSegment({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.label,
    this.marker,
  });

  final T value;
  final Map<T, String> options;

  /// Null switches it off.
  final ValueChanged<T>? onChanged;

  /// Says what is being chosen, for screen readers.
  final String? label;

  /// Replaces the usual colour of the marker.
  final Color? marker;

  @override
  State<RubberSegment<T>> createState() => _RubberSegmentState<T>();
}

class _RubberSegmentState<T> extends State<RubberSegment<T>>
    with TickerProviderStateMixin {
  int get _index => widget.options.keys.toList().indexOf(widget.value);

  late final _edges = RubberEdges(this, _index.toDouble(), _index + 1.0);

  @override
  void didUpdateWidget(RubberSegment<T> old) {
    super.didUpdateWidget(old);
    _edges.moveTo(_index.toDouble(), _index + 1.0, still: isStill(context));
  }

  @override
  void dispose() {
    _edges.dispose();
    super.dispose();
  }

  void _choose(T value) {
    if (value == widget.value) return;
    HapticFeedback.selectionClick();
    widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final style = Theme.of(context).textTheme.labelLarge!;
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final slot = constraints.maxWidth / widget.options.length;
        final axis =
            widget.options.values.every(
              (word) => _width(word, style, scaler) + 20 <= slot,
            )
            ? Axis.horizontal
            : Axis.vertical;
        final height = max(48.0, scaler.scale(style.fontSize!) * 1.35 + 20);
        return Semantics(
          container: true,
          explicitChildNodes: true,
          label: widget.label,
          child: SizedBox(
            height: axis == Axis.horizontal
                ? height
                : height * widget.options.length,
            child: AnimatedBuilder(
              animation: _edges.changes,
              builder: (context, child) => CustomPaint(
                painter: _RubberPainter(
                  start: _edges.start,
                  end: _edges.end,
                  count: widget.options.length,
                  axis: axis,
                  track: colors.sunken,
                  edge: colors.line,
                  marker: widget.onChanged == null
                      ? colors.raised
                      : widget.marker ?? colors.fill,
                ),
                child: child,
              ),
              child: Flex(
                direction: axis,
                children: [
                  for (final MapEntry(:key, :value) in widget.options.entries)
                    Expanded(child: _option(colors, style, key, value)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static double _width(String word, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: word, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  Widget _option(PaisaColors colors, TextStyle style, T key, String word) {
    final chosen = key == widget.value;
    final enabled = widget.onChanged != null;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: chosen,
      enabled: enabled,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: controlRadius,
          onTap: enabled ? () => _choose(key) : null,
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: isStill(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 160),
              style: style.copyWith(
                color: !enabled
                    ? colors.muted
                    : chosen
                    ? colors.onFill
                    : colors.muted,
              ),
              child: Text(word, maxLines: 1),
            ),
          ),
        ),
      ),
    );
  }
}

class _RubberPainter extends CustomPainter {
  _RubberPainter({
    required this.start,
    required this.end,
    required this.count,
    required this.axis,
    required this.track,
    required this.edge,
    required this.marker,
  });

  final double start;
  final double end;
  final int count;
  final Axis axis;
  final Color track;
  final Color edge;
  final Color marker;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(14),
    );
    canvas
      ..drawRRect(box, Paint()..color = track)
      ..drawRRect(
        box.deflate(0.5),
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke,
      );
    final along = (axis == Axis.horizontal ? size.width : size.height) / count;
    final across = axis == Axis.horizontal ? size.height : size.width;
    // The longer it is stretched, the thinner it gets.
    final squash = ((end - start - 1).clamp(0, 2) * 0.1 * min(across, 48))
        .toDouble();
    final from = max<double>(start * along, 0) + 4;
    final to = min<double>(end * along, along * count) - 4;
    if (to <= from) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        axis == Axis.horizontal
            ? Rect.fromLTRB(from, 4 + squash, to, across - 4 - squash)
            : Rect.fromLTRB(4 + squash, from, across - 4 - squash, to),
        const Radius.circular(10),
      ),
      Paint()..color = marker,
    );
  }

  @override
  bool shouldRepaint(_RubberPainter old) =>
      old.start != start ||
      old.end != end ||
      old.axis != axis ||
      old.count != count ||
      old.marker != marker ||
      old.track != track;
}
