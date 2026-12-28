import 'package:material_ui/material_ui.dart';

import '../domain/chart_scale.dart';
import 'theme.dart';

/// The dashed lines of a [ChartScale] behind a chart, and the amount of each on its
/// right side. After the grid of React Bits' Activity Ribbon.
class ChartLines {
  const ChartLines(this.scale, {required this.style, required this.scaler});

  final ChartScale scale;
  final TextStyle style;
  final TextScaler scaler;

  /// Room that the amounts need beside the chart.
  double get side {
    var widest = 0.0;
    for (final amount in scale.lines) {
      final label = _label(amount);
      if (label.width > widest) widest = label.width;
      label.dispose();
    }
    return widest + 10;
  }

  double y(BigInt amount, Rect plot) =>
      plot.bottom - scale.part(amount) * plot.height;

  void paint(Canvas canvas, Rect plot, PaisaColors colors) {
    final line = Paint()
      ..color = colors.line
      ..strokeWidth = 1;
    for (final amount in scale.lines) {
      final y = this.y(amount, plot);
      if (amount == BigInt.zero) {
        // Everything is measured from here.
        canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), line);
      } else {
        for (var x = plot.left; x < plot.right; x += 7) {
          canvas.drawLine(Offset(x, y), Offset(x + 3, y), line);
        }
      }
      final label = _label(amount);
      label
        ..paint(
          canvas,
          Offset(plot.right + side - label.width, y - label.height / 2),
        )
        ..dispose();
    }
  }

  TextPainter _label(BigInt amount) => TextPainter(
    text: TextSpan(text: shortRupees(amount), style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  @override
  bool operator ==(Object other) =>
      other is ChartLines &&
      other.scale.low == scale.low &&
      other.scale.high == scale.high &&
      other.scale.lines.length == scale.lines.length &&
      other.style == style &&
      other.scaler == scaler;

  @override
  int get hashCode => Object.hash(scale.low, scale.high, style, scaler);
}
