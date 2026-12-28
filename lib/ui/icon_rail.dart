import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

/// A column of signs to choose what is shown beside it. A disc moves to the chosen
/// one and stretches on the way. After React Bits' Rubber Segment.
class IconRail<T> extends StatefulWidget {
  const IconRail({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  static const slot = 48.0;

  final T value;
  final Map<T, (IconData, String)> options;
  final ValueChanged<T> onChanged;

  @override
  State<IconRail<T>> createState() => _IconRailState<T>();
}

class _IconRailState<T> extends State<IconRail<T>>
    with TickerProviderStateMixin {
  int get _index => widget.options.keys.toList().indexOf(widget.value);

  late final _edges = RubberEdges(this, _index.toDouble(), _index + 1.0);

  @override
  void didUpdateWidget(IconRail<T> old) {
    super.didUpdateWidget(old);
    _edges.moveTo(_index.toDouble(), _index + 1.0, still: isStill(context));
  }

  @override
  void dispose() {
    _edges.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return Material(
      type: MaterialType.transparency,
      child: SizedBox(
        width: IconRail.slot,
        child: AnimatedBuilder(
          animation: _edges.changes,
          builder: (_, child) => CustomPaint(
            painter: _DiscPainter(_edges.start, _edges.end, colors.line),
            child: child,
          ),
          child: Column(
            children: [
              for (final MapEntry(:key, value: (icon, name))
                  in widget.options.entries)
                // Name and state are one thing for a screen reader.
                MergeSemantics(
                  child: Semantics(
                    inMutuallyExclusiveGroup: true,
                    checked: key == widget.value,
                    child: IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: IconRail.slot,
                        height: IconRail.slot,
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        widget.onChanged(key);
                      },
                      icon: Icon(
                        icon,
                        color: key == widget.value ? colors.ink : colors.muted,
                      ),
                      tooltip: name,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiscPainter extends CustomPainter {
  _DiscPainter(this.start, this.end, this.color);

  final double start;
  final double end;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Thinner the longer it is stretched.
    final inset = 2 + (end - start - 1).clamp(0.0, 2.0) * 5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          inset,
          start * IconRail.slot + 2,
          size.width - inset,
          end * IconRail.slot - 2,
        ),
        const Radius.circular(IconRail.slot / 2),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_DiscPainter old) =>
      old.start != start || old.end != end || old.color != color;
}
