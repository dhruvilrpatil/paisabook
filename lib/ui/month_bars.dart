import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/chart_scale.dart';
import '../domain/money.dart';
import 'chart_lines.dart';
import 'motion.dart';
import 'theme.dart';

/// Income and expense of some months side by side, against the same amounts.
/// Touching a month chooses it.
class MonthBars extends StatelessWidget {
  const MonthBars({
    super.key,
    required this.months,
    required this.chosen,
    required this.onChosen,
    this.height = 112,
  });

  /// Name, exact sums and words for screen readers, oldest first.
  final List<({String name, Totals totals, String words})> months;
  final int chosen;
  final ValueChanged<int> onChosen;

  /// Of the longest bar that is possible.
  final double height;

  static const _above = 10.0;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final style = Theme.of(context).textTheme.bodySmall!;
    final scale = ChartScale.around(
      months.expand((month) => [month.totals.income, month.totals.expense]),
    );
    final lines = ChartLines(
      scale,
      style: style.copyWith(fontSize: 12, fontFeatures: figures),
      scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35),
    );
    final side = lines.side;
    return LayoutBuilder(
      builder: (context, constraints) {
        final slot = (constraints.maxWidth - side) / months.length;
        final thick = min(slot * 0.27, 22.0);
        Widget bar(BigInt amount, Color color) => SpringValue(
          from: 0,
          target: scale.part(amount),
          spring: PaisaSprings.trailing,
          builder: (_, value) => Container(
            width: thick,
            // However small, it can be seen that there is something.
            height: amount == BigInt.zero ? 0 : max(value * height, 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(4),
              ),
            ),
          ),
        );
        Widget column(int i) => AnimatedContainer(
          duration: isStill(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: i == chosen ? colors.line : colors.line.withValues(alpha: 0),
            borderRadius: controlRadius,
          ),
          child: Column(
            children: [
              SizedBox(
                height: height + _above,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    bar(months[i].totals.income, HeadMarks.income),
                    const SizedBox(width: 2),
                    bar(months[i].totals.expense, HeadMarks.expense),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    months[i].name,
                    style: style.copyWith(
                      color: i == chosen ? colors.ink : colors.muted,
                      fontWeight: i == chosen ? FontWeight.w600 : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        );
        return CustomPaint(
          painter: _Lines(lines, height, side, colors),
          child: Padding(
            padding: EdgeInsets.only(right: side),
            child: Row(
              children: [
                for (final (i, month) in months.indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == chosen,
                      label: month.words,
                      excludeSemantics: true,
                      onTap: () => onChosen(i),
                      child: InkWell(
                        borderRadius: controlRadius,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onChosen(i);
                        },
                        child: column(i),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Lines extends CustomPainter {
  _Lines(this.lines, this.height, this.side, this.colors);

  final ChartLines lines;
  final double height;
  final double side;
  final PaisaColors colors;

  @override
  void paint(Canvas canvas, Size size) => lines.paint(
    canvas,
    Rect.fromLTWH(0, MonthBars._above, size.width - side, height),
    colors,
  );

  @override
  bool shouldRepaint(_Lines old) =>
      old.lines != lines || old.height != height || old.colors != colors;
}
