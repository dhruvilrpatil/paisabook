import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

/// A switch with its words, whose knob stretches as it moves. The whole row can
/// be pressed. After React Bits' Squish Switch.
class SquishSwitch extends StatefulWidget {
  const SquishSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  State<SquishSwitch> createState() => _SquishSwitchState();
}

class _SquishSwitchState extends State<SquishSwitch>
    with TickerProviderStateMixin {
  double get _side => widget.value ? 1 : 0;
  late final _edges = RubberEdges(this, _side, _side);

  @override
  void didUpdateWidget(SquishSwitch old) {
    super.didUpdateWidget(old);
    _edges.moveTo(_side, _side, still: isStill(context));
  }

  @override
  void dispose() {
    _edges.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return Semantics(
      toggled: widget.value,
      child: InkWell(
        borderRadius: controlRadius,
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onChanged(!widget.value);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(child: Text(widget.label)),
              const SizedBox(width: 16),
              AnimatedBuilder(
                animation: _edges.changes,
                builder: (_, _) => CustomPaint(
                  size: const Size(52, 30),
                  painter: _SwitchPainter(
                    _edges.start,
                    _edges.end,
                    off: colors.sunken,
                    on: colors.fill,
                    edge: colors.outline,
                    knobOff: colors.muted,
                    knobOn: colors.onFill,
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

class _SwitchPainter extends CustomPainter {
  _SwitchPainter(
    this.left,
    this.right, {
    required this.off,
    required this.on,
    required this.edge,
    required this.knobOff,
    required this.knobOn,
  });

  final double left;
  final double right;
  final Color off;
  final Color on;
  final Color edge;
  final Color knobOff;
  final Color knobOn;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = ((left + right) / 2).clamp(0.0, 1.0);
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas
      ..drawRRect(track, Paint()..color = Color.lerp(off, on, middle)!)
      ..drawRRect(
        track.deflate(0.75),
        Paint()
          ..color = Color.lerp(edge, on, middle)!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    const gap = 5.0;
    final knob = size.height - 2 * gap;
    final travel = size.width - 2 * gap - knob;
    final from = gap + left.clamp(0.0, 1.0) * travel;
    final to = gap + right.clamp(0.0, 1.0) * travel + knob;
    final squash = min((to - from - knob) * 0.16, 4.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(from, gap + squash, to, size.height - gap - squash),
        Radius.circular(knob / 2),
      ),
      Paint()..color = Color.lerp(knobOff, knobOn, middle)!,
    );
  }

  @override
  bool shouldRepaint(_SwitchPainter old) =>
      old.left != left || old.right != right || old.on != on;
}
