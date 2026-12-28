import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/money.dart';

void main() {
  test('typed rupees become exact paise', () {
    for (final (text, paise) in [
      ('12.30', 1230),
      ('12.3', 1230),
      ('12', 1200),
      ('0.01', 1),
      ('0.1', 10),
      (' 7.05 ', 705),
      ('0012.30', 1230),
      // These go wrong as floating-point numbers.
      ('1.15', 115),
      ('4.35', 435),
      ('1001.13', 100113),
      ('9999999999.99', maxAmountMinor),
    ]) {
      expect(parseRupees(text), paise, reason: text);
    }
  });

  test('anything else is refused', () {
    for (final text in [
      '', ' ', '.', '0', '0.00', '-1', '+1', '1.234', '1.', '.5', '1,000',
      '1 000', '1e3', '1E3', '0x10', 'NaN', 'Infinity', '₹5', '1.2.3', '१२',
      '10000000000', '9999999999.999', '99999999999999999999999999', //
    ]) {
      expect(parseRupees(text), isNull, reason: text);
    }
  });

  test('every two-decimal amount survives being shown and typed again', () {
    for (var paise = 1; paise <= 120000; paise++) {
      expect(parseRupees(rupeesForInput(paise)), paise);
    }
    expect(parseRupees(rupeesForInput(maxAmountMinor)), maxAmountMinor);
  });

  test('sums are shown with Indian grouping and a sign', () {
    for (final (paise, text) in [
      ('0', '₹0.00'),
      ('5', '₹0.05'),
      ('100000', '₹1,000.00'),
      ('10000050', '₹1,00,000.50'),
      ('-117450', '−₹1,174.50'),
      ('123456789012', '₹1,23,45,67,890.12'),
    ]) {
      expect(formatRupees(BigInt.parse(paise)), text);
    }
  });

  test('sums do not overflow a 64-bit number', () {
    var totals = Totals.zero;
    final huge = Totals(BigInt.parse('9223372036854775807'), BigInt.zero);
    totals += huge;
    totals += Totals.of(const Money(Direction.credit, maxAmountMinor));
    expect('${totals.income}', '9223373036854775806');
    expect(
      totals - huge,
      Totals.of(const Money(Direction.credit, maxAmountMinor)),
    );
  });
}
