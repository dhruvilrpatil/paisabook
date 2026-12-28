import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/domain/trend.dart';

import '../support/entry_fixtures.dart';

void main() {
  final today = DateTime(2026, 3, 1);
  int at(int daysAgo, [int hour = 12, int minute = 0]) =>
      DateTime(2026, 3, 1 - daysAgo, hour, minute).microsecondsSinceEpoch;
  BigInt paise(int value) => BigInt.from(value);

  test('every day equals a plain sum of everything up to its midnight', () {
    final random = Random(7);
    for (var round = 0; round < 60; round++) {
      final entries = [
        for (var i = 0; i < 1 + random.nextInt(60); i++)
          (
            at(random.nextInt(80) - 10, random.nextInt(24), random.nextInt(60)),
            random.nextBool()
                ? credit(1 + random.nextInt(1000000) * random.nextInt(999999))
                : debit(1 + random.nextInt(1000000) * random.nextInt(999999)),
          ),
      ];
      BigInt sumWhere(bool Function(DateTime time) include) => entries
          .where((e) => include(DateTime.fromMicrosecondsSinceEpoch(e.$1)))
          .fold(
            BigInt.zero,
            (sum, e) => e.$2.direction == Direction.credit
                ? sum + paise(e.$2.amountMinor)
                : sum - paise(e.$2.amountMinor),
          );
      final days = const [7, 30, 365][random.nextInt(3)];
      final trend = Trend.of(entries, today: today, days: days);
      expect(trend.points, hasLength(days + 1));
      for (final (i, point) in trend.points.indexed) {
        expect(point.day, DateTime(2026, 3, 1 - days + i));
        final next = DateTime(
          point.day.year,
          point.day.month,
          point.day.day + 1,
        );
        expect(point.balance, sumWhere((time) => time.isBefore(next)));
      }
      // Together they are the balance of the book, whatever the dates.
      expect(
        trend.points.last.balance + (trend.later ?? BigInt.zero),
        sumWhere((_) => true),
      );
    }
  });

  test('the change covers exactly the days it names', () {
    final trend = Trend.of(
      [
        (at(7, 23, 59), credit(100)),
        (at(6, 0), credit(1000)),
        (at(0, 23, 59), debit(300)),
        (at(-1, 0), credit(5)),
      ],
      today: today,
      days: 30,
    );
    expect(trend.last(7).days, 7);
    expect(trend.last(7).change, paise(700));
    expect(trend.last(7).points.first.day, DateTime(2026, 2, 22));
    expect(trend.last(30).change, paise(800));
    expect(trend.later, paise(5));
    expect(trend.last(7).later, paise(5));
    expect(trend.isFlat, isFalse);
  });

  test('days without entries stay level, and an old book is flat', () {
    final trend = Trend.of(
      [(at(400), credit(500)), (at(390), debit(200))],
      today: today,
      days: 365,
    );
    expect(trend.isFlat, isTrue);
    expect(trend.change, BigInt.zero);
    expect(trend.points.first.balance, paise(300));
    expect(trend.later, isNull);
  });

  test('the share spent is rounded down and needs an income', () {
    int? spent(int income, int expense) =>
        spentPercent(Totals(paise(income), paise(expense)));
    expect(spent(0, 0), isNull);
    expect(spent(0, 500), isNull);
    expect(spent(500, 0), 0);
    expect(spent(10000, 9999), 99);
    expect(spent(10000, 10000), 100);
    expect(spent(10000, 10001), 100);
    expect(spent(1, 9), 900);
    expect(spentText(spent(1, 9)!), '900% of income spent');
    expect(spentText(spent(1, maxAmountMinor)!), 'Over 999% of income spent');
    final huge = BigInt.parse('9' * 40);
    expect(spentPercent(Totals(huge, huge ~/ BigInt.two)), 49);
  });

  test('a young book begins the day before its first entry', () {
    Trend year(List<int> daysAgo) => Trend.of(
      [for (final days in daysAgo) (at(days), credit(100))],
      today: today,
      days: 365,
    );
    final young = year([26, 3]).last(365);
    expect(young.points.first.day, DateTime(2026, 3, 1 - 27));
    expect(young.points.first.balance, BigInt.zero);
    expect(young.change, paise(200));
    expect(young.isWhole, isTrue);
    expect(young.began, DateTime.fromMicrosecondsSinceEpoch(at(26)));
    // What was asked for is enough when the book is older than that.
    expect(year([26, 3]).last(7).days, 7);
    expect(year([26, 3]).last(7).isWhole, isFalse);
    expect(year([400, 3]).last(365).days, 365);
    expect(year([400, 3]).last(365).isWhole, isFalse);
    // A line needs some days to look like one.
    expect(year([0]).last(365).days, 7);
    expect(year([-5]).last(30).days, 7);
    expect(year([]).last(30).days, 30);
  });
}
