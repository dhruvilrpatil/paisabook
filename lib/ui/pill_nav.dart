import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

@immutable
class PillAction {
  const PillAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isPlace = false,
    this.tint,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  /// Somewhere to be, and not something to do.
  final bool isPlace;

  /// The colour of the picture. The word stays as it is.
  final Color? tint;
}

/// A bar that floats at the bottom of a page: places to be, and things to do. The
/// place where one is has a marker that stretches to the next. After React Bits'
/// Dock and Rubber Segment.
class PillNav extends StatefulWidget {
  const PillNav({super.key, required this.actions, this.current});

  /// The room a page leaves for this at its end, above the bar of the device.
  static double roomOf(BuildContext context) =>
      104 + max(_gap, MediaQuery.paddingOf(context).bottom);

  static const _gap = 12.0;

  final List<PillAction> actions;

  /// The place where one is, or null when these are only things to do.
  final int? current;

  @override
  State<PillNav> createState() => _PillNavState();
}

class _PillNavState extends State<PillNav> with TickerProviderStateMixin {
  late final _edges = RubberEdges(this, _at, _at + 1);

  double get _at => (widget.current ?? 0).toDouble();

  @override
  void didUpdateWidget(PillNav old) {
    super.didUpdateWidget(old);
    _edges.moveTo(_at, _at + 1, still: isStill(context));
  }

  @override
  void dispose() {
    _edges.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(8, 0, 8, PillNav._gap),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          // Two of them would look lost across the whole screen.
          maxWidth: min(118.0 * widget.actions.length, 460),
        ),
        child: Material(
          color: colors.page,
          elevation: 10,
          shadowColor: Colors.black,
          shape: StadiumBorder(side: BorderSide(color: colors.line)),
          clipBehavior: Clip.antiAlias,
          child: AnimatedBuilder(
            animation: _edges.changes,
            builder: (_, child) => CustomPaint(
              painter: widget.current == null
                  ? null
                  : _MarkerPainter(
                      _edges.start / widget.actions.length,
                      _edges.end / widget.actions.length,
                      colors.raised,
                    ),
              child: child,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = _labelSize(
                  context,
                  constraints.maxWidth / widget.actions.length - 18,
                );
                return Row(
                  children: [
                    for (final (i, action) in widget.actions.indexed)
                      Expanded(child: _button(context, action, i, size)),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  static const _style = TextStyle(fontWeight: FontWeight.w500);

  /// The size at which even the longest label fits on one line in [room].
  double _labelSize(BuildContext context, double room) {
    final wanted = MediaQuery.textScalerOf(context).scale(11.5);
    var widest = 0.0;
    for (final action in widget.actions) {
      final painter = TextPainter(
        text: TextSpan(
          text: action.label.toUpperCase(),
          style: DefaultTextStyle.of(context).style
              .merge(_style)
              .copyWith(fontSize: wanted),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      widest = max(widest, painter.width);
      painter.dispose();
    }
    return widest <= room ? wanted : wanted * room / widest;
  }

  Widget _button(
    BuildContext context,
    PillAction action,
    int index,
    double size,
  ) {
    final colors = PaisaColors.of(context);
    final isHere = index == widget.current;
    final ink = action.isPlace && !isHere ? colors.muted : colors.ink;
    return Semantics(
      button: true,
      selected: action.isPlace ? isHere : null,
      label: action.label,
      onTap: action.onPressed,
      excludeSemantics: true,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () {
          HapticFeedback.selectionClick();
          action.onPressed();
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 11, 9, 11),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(action.icon, size: 26, color: action.tint ?? ink),
              const SizedBox(height: 5),
              Text(
                action.label.toUpperCase(),
                maxLines: 1,
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: _style.copyWith(fontSize: size, color: ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MarkerPainter extends CustomPainter {
  _MarkerPainter(this.start, this.end, this.color);

  /// As a part of the whole width.
  final double start;
  final double end;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTRB(
        start * size.width + 4,
        4,
        end * size.width - 4,
        size.height - 4,
      ),
      Radius.circular(size.height / 2),
    ),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_MarkerPainter old) =>
      old.start != start || old.end != end || old.color != color;
}
