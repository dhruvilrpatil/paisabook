import 'money.dart';

final _operators = RegExp('[-+−×x*÷/]');
final _number = RegExp(r'^[0-9]{1,10}(?:\.[0-9]{1,2})?$');

/// Whether something has to be worked out, and not just an amount.
bool isCalculation(String input) => _operators.hasMatch(input.trim());

/// Works out what was typed on the keypad, such as `1840÷4` or `250+99.50×2`,
/// and gives the result in paise. Multiplying and dividing go first.
///
/// Every step uses whole numbers as fractions. Only the result is rounded, to the
/// nearest paisa. Returns null for anything that is not a possible amount.
int? calculateRupees(String input) {
  final text = input.replaceAll(' ', '');
  if (!isCalculation(text)) return parseRupees(text);
  final numbers = text.split(_operators);
  if (!numbers.every(_number.hasMatch)) return null;
  final signs = _operators.allMatches(text).map((match) => match[0]!).toList();

  // The sum so far, and the part that may still be multiplied.
  var sum = _Fraction.zero;
  var part = _Fraction.parse(numbers.first);
  for (final (i, sign) in signs.indexed) {
    final next = _Fraction.parse(numbers[i + 1]);
    switch (sign) {
      case '×' || 'x' || '*':
        part = part * next;
      case '÷' || '/':
        if (next.isZero) return null;
        part = part / next;
      case '+':
        sum = sum + part;
        part = next;
      default:
        sum = sum + part;
        part = -next;
    }
  }
  final paise = (sum + part).roundedHundredths;
  return paise < BigInt.one || paise > BigInt.from(maxAmountMinor)
      ? null
      : paise.toInt();
}

class _Fraction {
  _Fraction(this.top, this.bottom);

  /// Rupees with at most two decimals, as `_number` allows them.
  factory _Fraction.parse(String text) {
    final [rupees, ...rest] = text.split('.');
    final paise = (rest.firstOrNull ?? '').padRight(2, '0');
    return _Fraction(BigInt.parse('$rupees$paise'), BigInt.from(100));
  }

  static final zero = _Fraction(BigInt.zero, BigInt.one);

  final BigInt top;

  /// Always positive.
  final BigInt bottom;

  bool get isZero => top == BigInt.zero;

  _Fraction operator -() => _Fraction(-top, bottom);
  _Fraction operator +(_Fraction o) =>
      _Fraction(top * o.bottom + o.top * bottom, bottom * o.bottom);
  _Fraction operator *(_Fraction o) =>
      _Fraction(top * o.top, bottom * o.bottom);

  /// Only ever divided by a number that was typed, which is never negative.
  _Fraction operator /(_Fraction o) =>
      _Fraction(top * o.bottom, bottom * o.top);

  /// In hundredths, with halves rounded up. Negative results are refused later.
  BigInt get roundedHundredths {
    final two = BigInt.two;
    final scaled = top * BigInt.from(100);
    if (scaled.isNegative) return BigInt.from(-1);
    return (scaled * two + bottom) ~/ (bottom * two);
  }
}
