import 'package:meta/meta.dart';

enum Direction { credit, debit }

/// The largest amount one entry may have, in paise.
const int maxAmountMinor = 999999999999;

/// A direction and a positive amount in paise. They always change together.
@immutable
class Money {
  const Money(this.direction, this.amountMinor);

  final Direction direction;
  final int amountMinor;

  @override
  bool operator ==(Object other) =>
      other is Money &&
      other.direction == direction &&
      other.amountMinor == amountMinor;

  @override
  int get hashCode => Object.hash(direction, amountMinor);
}

final _amountPattern = RegExp(r'^([0-9]+)(?:\.([0-9]{1,2}))?$');

/// Converts typed rupees to paise without ever using a floating-point number.
/// Returns null for zero, more than two decimals, signs, exponents, separators
/// and amounts above the limit.
int? parseRupees(String input) {
  final match = _amountPattern.firstMatch(input.trim());
  if (match == null) return null;
  final rupees = match[1]!.replaceFirst(RegExp('^0+(?=.)'), '');
  // Checked before conversion, so nothing can overflow.
  if (rupees.length > 10) return null;
  final paise =
      int.parse(rupees) * 100 + int.parse((match[2] ?? '').padRight(2, '0'));
  return paise < 1 || paise > maxAmountMinor ? null : paise;
}

/// Plain digits for an input field, such as `1200.50`.
String rupeesForInput(int minor) =>
    '${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';

/// Rupees with Indian grouping, such as `₹1,00,000.50` or `−₹20.00`.
String formatRupees(BigInt minor) {
  final digits = minor.abs().toString().padLeft(3, '0');
  final paise = digits.substring(digits.length - 2);
  var rupees = digits.substring(0, digits.length - 2);
  if (rupees.length > 3) {
    final tail = rupees.substring(rupees.length - 3);
    final head = rupees
        .substring(0, rupees.length - 3)
        .replaceAllMapped(RegExp(r'\B(?=(\d{2})+$)'), (_) => ',');
    rupees = '$head,$tail';
  }
  return '${minor.isNegative ? '−' : ''}₹$rupees.$paise';
}

/// Income and expense sums. Unlimited in size.
@immutable
class Totals {
  const Totals(this.income, this.expense);

  static final Totals zero = Totals(BigInt.zero, BigInt.zero);

  /// What one live entry adds.
  factory Totals.of(Money money) {
    final amount = BigInt.from(money.amountMinor);
    return money.direction == Direction.credit
        ? Totals(amount, BigInt.zero)
        : Totals(BigInt.zero, amount);
  }

  final BigInt income;
  final BigInt expense;

  BigInt get balance => income - expense;

  Totals operator +(Totals other) =>
      Totals(income + other.income, expense + other.expense);

  Totals operator -(Totals other) =>
      Totals(income - other.income, expense - other.expense);

  @override
  bool operator ==(Object other) =>
      other is Totals && other.income == income && other.expense == expense;

  @override
  int get hashCode => Object.hash(income, expense);
}
