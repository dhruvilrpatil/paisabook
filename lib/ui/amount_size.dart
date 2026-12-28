import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// How wide [text] is as somebody sees it.
double textWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// The size at which the whole [amount] can be seen in [width]. ₹640 with its first figure
/// out of sight would be read as ₹40.
double amountSize(
  BuildContext context,
  String amount,
  TextStyle style,
  double width,
) {
  // Beside the rupee sign, the space around it and the cursor.
  final room = width - textWidth(context, '₹', style) - 40;
  final wanted = textWidth(context, amount, style);
  final size = style.fontSize!;
  if (wanted <= room) return size;
  // Small, but still readable. What is longer than that scrolls.
  final smallest = size * 15 / MediaQuery.textScalerOf(context).scale(size);
  return max(min(size, smallest), size * room / wanted);
}
