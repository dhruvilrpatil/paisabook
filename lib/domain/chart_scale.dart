import 'package:meta/meta.dart';

/// Round amounts for the side of a chart, in equal steps. They enclose everything
/// the chart shows, and zero is always one of them. So a small change never looks
/// like a large one.
@immutable
class ChartScale {
  const ChartScale._(this.lines);

  /// In paise, lowest first.
  final List<BigInt> lines;

  BigInt get low => lines.first;
  BigInt get high => lines.last;

  /// Steps that people count in, in tenths.
  static const _steps = [10, 15, 20, 25, 30, 40, 50, 60, 80];

  factory ChartScale.around(Iterable<BigInt> amounts) {
    var low = BigInt.zero;
    var high = BigInt.zero;
    for (final amount in amounts) {
      if (amount < low) low = amount;
      if (amount > high) high = amount;
    }
    // More lines than this would stand too close together.
    final most = BigInt.from(low < BigInt.zero && high > BigInt.zero ? 4 : 3);
    // The smallest step is one rupee, ten times ten paise.
    for (var unit = BigInt.from(10); ; unit *= BigInt.from(10)) {
      for (final tenths in _steps) {
        final step = unit * BigInt.from(tenths);
        final below = _timesIn(-low, step);
        var above = _timesIn(high, step);
        if (above + below > most) continue;
        if (above + below == BigInt.zero) above = BigInt.one;
        return ChartScale._([
          for (var i = -below; i <= above; i += BigInt.one) step * i,
        ]);
      }
    }
  }

  /// How often [step] is needed to reach [amount].
  static BigInt _timesIn(BigInt amount, BigInt step) =>
      (amount + step - BigInt.one) ~/ step;

  /// Where an amount lies, from 0 at the lowest line to 1 at the highest.
  ///
  /// Whole steps of a ten-thousandth are exact enough for a screen, and no amount
  /// ever becomes a floating-point number.
  double part(BigInt amount) =>
      ((amount - low) * BigInt.from(10000) ~/ (high - low)).toInt() / 10000;
}

/// A short form for the side of a chart, such as `₹950`, `₹45K`, `₹1.5L` or
/// `₹3.4Cr`. Never used for an amount that has to be exact.
String shortRupees(BigInt minor) {
  final size = minor.abs();
  final (unit, name) = switch (size) {
    _ when size >= BigInt.from(1000000000) => (1000000000, 'Cr'),
    _ when size >= BigInt.from(10000000) => (10000000, 'L'),
    _ when size >= BigInt.from(100000) => (100000, 'K'),
    _ => (100, ''),
  };
  final tenths = size * BigInt.from(10) ~/ BigInt.from(unit);
  final whole = tenths ~/ BigInt.from(10);
  final rest = tenths % BigInt.from(10);
  final sign = minor.isNegative && tenths > BigInt.zero ? '−' : '';
  return '$sign₹$whole${rest == BigInt.zero ? '' : '.$rest'}$name';
}
