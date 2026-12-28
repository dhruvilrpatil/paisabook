import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/chart_scale.dart';

void main() {
  BigInt paise(int value) => BigInt.from(value);
  List<String> scale(List<int> rupees) => [
    for (final line in ChartScale.around(
      rupees.map((r) => paise(r * 100)),
    ).lines)
      shortRupees(line),
  ];

  test('the steps are round and end just above the highest amount', () {
    expect(scale([0, 42000, 20995]), ['₹0', '₹15K', '₹30K', '₹45K']);
    expect(scale([27100, 20995]), ['₹0', '₹10K', '₹20K', '₹30K']);
    expect(scale([132000]), ['₹0', '₹50K', '₹1L', '₹1.5L']);
    expect(scale([85000, 28640]), ['₹0', '₹30K', '₹60K', '₹90K']);
    expect(scale([40000000]), ['₹0', '₹1.5Cr', '₹3Cr', '₹4.5Cr']);
    expect(scale([-900]), ['−₹900', '−₹600', '−₹300', '₹0']);
    expect(scale([-12000, 42000]), ['−₹15K', '₹0', '₹15K', '₹30K', '₹45K']);
    expect(scale([]), ['₹0', '₹1']);
    expect(scale([0, 0]), ['₹0', '₹1']);
  });

  test('every amount lies between the lines, whatever they are', () {
    final random = Random(3);
    for (var round = 0; round < 3000; round++) {
      final size = pow(10, random.nextInt(15)).toInt();
      final amounts = [
        for (var i = 0; i < 1 + random.nextInt(4); i++)
          paise(random.nextInt(1 << 30) * size ~/ (1 << 30)) *
              paise(random.nextBool() ? 1 : -1),
      ];
      final scale = ChartScale.around(amounts);
      expect(scale.lines, contains(BigInt.zero));
      expect(scale.lines.length, inInclusiveRange(2, 5));
      final step = scale.lines[1] - scale.lines[0];
      for (var i = 1; i < scale.lines.length; i++) {
        expect(scale.lines[i] - scale.lines[i - 1], step);
      }
      for (final amount in amounts) {
        expect(amount, greaterThanOrEqualTo(scale.low));
        expect(amount, lessThanOrEqualTo(scale.high));
        expect(
          scale.part(amount),
          closeTo((amount - scale.low) / (scale.high - scale.low), 0.0001),
        );
      }
      // No line is wasted: one step less would not be enough.
      if (amounts.any((a) => a > BigInt.zero)) {
        expect(amounts.any((a) => a > scale.high - step), isTrue);
      }
      // Two lines never have the same name.
      expect(
        scale.lines.map(shortRupees).toSet(),
        hasLength(scale.lines.length),
      );
    }
  });

  test('short amounts at the side of a chart', () {
    expect(
      [
        0,
        50,
        95000,
        100000,
        2710000,
        9999999,
        10000000,
        12345678,
        999999999,
        1000000000,
        34567890123,
      ].map((minor) => shortRupees(paise(minor))),
      [
        '₹0',
        '₹0.5',
        '₹950',
        '₹1K',
        '₹27.1K',
        '₹99.9K',
        '₹1L',
        '₹1.2L',
        '₹99.9L',
        '₹1Cr',
        '₹34.5Cr',
      ],
    );
    expect(shortRupees(paise(-5)), '₹0');
    expect(shortRupees(paise(-12345678)), '−₹1.2L');
  });
}
