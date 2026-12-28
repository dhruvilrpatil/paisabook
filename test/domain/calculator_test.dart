import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/calculator.dart';
import 'package:paisabook/domain/money.dart';

void main() {
  test('a plain amount follows the usual strict rules', () {
    for (final input in [
      '250',
      '99.5',
      '0.01',
      '9999999999.99',
      '0',
      '1.234',
      '1,000',
      '1e3',
      '',
      '.',
      '12345678901',
    ]) {
      expect(calculateRupees(input), parseRupees(input), reason: input);
      expect(isCalculation(input), isFalse, reason: input);
    }
  });

  test('works out what a person would expect', () {
    final expected = {
      '250+99.50': 34950,
      '1000-0.01': 99999,
      '1000−1': 99900,
      '1840÷4': 46000,
      '1840/4': 46000,
      '12.5×3': 3750,
      '2+3×4': 1400,
      '100-2×3+4÷8': 9450,
      '100÷3': 3333,
      '200÷3': 6667,
      '0.01÷2': 1,
      '100÷3×3': 10000,
      '0.1+0.2': 30,
      ' 5 + 5 ': 1000,
      '9999999999.98+0.01': maxAmountMinor,
    };
    expect({for (final e in expected.keys) e: calculateRupees(e)}, expected);
  });

  test('refuses what is not an amount', () {
    for (final input in [
      '5-5',
      '5-6',
      '-5',
      '+5',
      '5+',
      '5++5',
      '5÷0',
      '5÷0.00',
      '0×5',
      '0.01÷3',
      '1.234+1',
      '1,000+1',
      '5+x',
      '9999999999.99+0.01',
      '9999999999×9999999999',
    ]) {
      expect(calculateRupees(input), isNull, reason: input);
    }
  });

  test('long sums and products are exact', () {
    final random = Random(11);
    String rupees(int paise) =>
        '${paise ~/ 100}.${'${paise % 100}'.padLeft(2, '0')}';
    for (var round = 0; round < 300; round++) {
      final parts = [for (var i = 0; i < 12; i++) 1 + random.nextInt(50000000)];
      expect(
        calculateRupees(parts.map(rupees).join('+')),
        parts.reduce((a, b) => a + b),
      );
      final (a, b) = (1 + random.nextInt(99999), 1 + random.nextInt(9999));
      // Paise times hundredths gives ten-thousandths. Halves go up.
      final product = (a * b + 50) ~/ 100;
      expect(
        calculateRupees('${rupees(a)}×${rupees(b)}'),
        product < 1 ? isNull : product,
      );
    }
  });
}
