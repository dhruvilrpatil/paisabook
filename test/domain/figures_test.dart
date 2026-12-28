import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/category.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/figures.dart';
import 'package:paisabook/domain/money.dart';

import '../support/entry_fixtures.dart';

void main() {
  EntryPatch entry(
    Money money,
    DateTime time, {
    String category = 'Food',
    PaymentMode mode = PaymentMode.cash,
  }) => EntryPatch(
    money: money,
    category: category,
    paymentMode: mode,
    note: '',
    occurredAtMicros: time.microsecondsSinceEpoch,
  );

  test('every figure equals a plain sum of the entries it covers', () {
    final random = Random(3);
    for (var round = 0; round < 40; round++) {
      final entries = [
        for (var i = 0; i < random.nextInt(120); i++)
          entry(
            random.nextBool()
                ? credit(1 + random.nextInt(1000000) * random.nextInt(999999))
                : debit(1 + random.nextInt(1000000) * random.nextInt(999999)),
            DateTime(2026, 1, random.nextInt(150), random.nextInt(24), 59),
            category: 'c${random.nextInt(7)}',
            mode: PaymentMode.values[random.nextInt(5)],
          ),
      ];
      DateTime timeOf(EntryPatch e) =>
          DateTime.fromMicrosecondsSinceEpoch(e.occurredAtMicros!);
      Totals sumOf(bool Function(EntryPatch e) counts) => entries
          .where(counts)
          .fold(Totals.zero, (sum, e) => sum + Totals.of(e.money!));

      final figures = BookFigures.of(entries);
      for (final mode in PaymentMode.values) {
        expect(
          figures.accounts[mode] ?? Totals.zero,
          sumOf((e) => e.paymentMode == mode),
        );
      }
      expect(figures.months.keys.toSet(), {
        for (final e in entries) DateTime(timeOf(e).year, timeOf(e).month),
      });
      var all = Totals.zero;
      for (final MapEntry(key: month, value: values)
          in figures.months.entries) {
        bool within(EntryPatch e) =>
            timeOf(e).year == month.year && timeOf(e).month == month.month;
        expect(values.totals, sumOf(within));
        for (final MapEntry(:key, :value) in values.categories.entries) {
          expect(value, sumOf((e) => within(e) && e.category == key));
        }
        for (final MapEntry(:key, :value) in values.days.entries) {
          expect(value, sumOf((e) => within(e) && timeOf(e).day == key));
        }
        all += values.totals;
      }
      expect(all, sumOf((_) => true), reason: 'nothing left out');
    }
  });

  test('a month without entries is empty, and not missing', () {
    final figures = BookFigures.of([entry(credit(5), DateTime(2026, 2, 28))]);
    expect(figures.month(DateTime(2026, 2, 3)).totals.income, BigInt.from(5));
    expect(figures.month(DateTime(2026, 3)).totals, Totals.zero);
    expect(figures.month(DateTime(2025, 2)).categories, isEmpty);
  });

  group('largest shares', () {
    Map<String, Totals> spent(Map<String, int> amounts) => {
      for (final MapEntry(:key, :value) in amounts.entries)
        key: Totals.of(debit(value)),
    };

    test('are sorted, and the small rest is put together', () {
      final shares = largestShares(
        {
          ...spent({'a': 10, 'b': 400, 'c': 90, 'd': 300, 'e': 100, 'f': 100}),
          'income only': Totals.of(credit(9999)),
        },
        Direction.debit,
        most: 3,
      );
      expect([for (final s in shares) s.name], ['b', 'd', 'e', null]);
      expect(
        [for (final s in shares) s.amount.toInt()],
        [400, 300, 100, 200],
        reason: 'together they are the whole',
      );
      expect(
        [for (final s in shares) s.tenThousandths],
        [4000, 3000, 1000, 2000],
      );
    });

    test('a single small one keeps its name', () {
      final shares = largestShares(
        spent({'a': 5, 'b': 4, 'c': 3}),
        Direction.debit,
        most: 2,
      );
      expect([for (final s in shares) s.name], ['a', 'b', 'c']);
      expect(largestShares(const {}, Direction.debit), isEmpty);
      expect(largestShares(spent({'a': 5}), Direction.credit), isEmpty);
    });
  });

  test('categories add up to the same as plain sums, with what is inside', () {
    const names = [
      'Food',
      'food',
      'Food › Dinner',
      'Taxi',
      'Fuel',
      'Own',
      ' own',
    ];
    final random = Random(7);
    for (var book = 0; book < 60; book++) {
      final entries = [
        for (var i = random.nextInt(40); i > 0; i--)
          EntryPatch(
            money: Money(
              Direction.values[random.nextInt(2)],
              1 + random.nextInt(1000000) * random.nextInt(999999),
            ),
            category: names[random.nextInt(names.length)],
            paymentMode: PaymentMode.cash,
            note: '',
            occurredAtMicros: 1,
          ),
      ];
      final known = BookCategories.of(used: names);
      for (final direction in Direction.values) {
        final sums = sumByCategory(
          entries,
          direction,
          nameOf: known.nameOf,
          topOf: known.topOf,
        );
        Iterable<EntryPatch> of(Set<String> keys) => entries.where(
          (each) =>
              each.money!.direction == direction &&
              keys.contains(each.category!.trim().toLowerCase()),
        );
        BigInt total(Iterable<EntryPatch> some) => some.fold(
          BigInt.zero,
          (sum, each) => sum + BigInt.from(each.money!.amountMinor),
        );
        final plain = {
          'Food': of({'food', 'food › dinner'}),
          'Transport': of({'taxi', 'fuel'}),
          'Own': of({'own'}),
        }..removeWhere((_, some) => some.isEmpty);
        expect({for (final sum in sums) sum.name}, plain.keys.toSet());
        for (final sum in sums) {
          expect(sum.amount, total(plain[sum.name]!));
          expect(sum.count, plain[sum.name]!.length);
          if (sum.inside.isEmpty) {
            expect(of({sum.name.toLowerCase()}), hasLength(sum.count));
            continue;
          }
          expect(
            sum.inside.fold(BigInt.zero, (all, each) => all + each.amount),
            sum.amount,
          );
          expect(
            sum.inside.fold(0, (all, each) => all + each.count),
            sum.count,
          );
        }
        for (final some in [sums, for (final sum in sums) sum.inside]) {
          for (var i = 1; i < some.length; i++) {
            expect(some[i].amount <= some[i - 1].amount, isTrue);
          }
        }
      }
    }
  });

  test('a month has all its days', () {
    expect(monthOf(DateTime(2026, 12, 25, 13)), (
      from: DateTime(2026, 12),
      to: DateTime(2026, 12, 31),
    ));
    expect(monthOf(DateTime(2028, 2, 29)).to, DateTime(2028, 2, 29));
  });

  test('percentages always add up to a hundred', () {
    expect(percentages([1, 1, 1]), [34, 33, 33]);
    expect(percentages([4629, 3110, 1153, 870, 237]), [46, 31, 12, 9, 2]);
    expect(percentages([10000]), [100]);
    expect(percentages([]), isEmpty);
    expect(percentages([0, 0]), [0, 0]);
    final random = Random(11);
    for (var round = 0; round < 500; round++) {
      final shares = [
        for (var i = 0; i < 1 + random.nextInt(9); i++)
          1 + random.nextInt(10000),
      ];
      final whole = shares.fold(0, (sum, share) => sum + share);
      final parts = percentages(shares);
      expect(parts.fold(0, (sum, part) => sum + part), 100);
      for (final (i, part) in parts.indexed) {
        expect((part - shares[i] * 100 / whole).abs(), lessThan(1));
      }
    }
  });

  test('the bars show the months that have something to show', () {
    List<String> months(String now, String chosen, String? first) => [
      for (final month in monthsAround(
        now: DateTime.parse('$now-25'),
        chosen: DateTime.parse('$chosen-01'),
        first: first == null ? null : DateTime.parse('$first-01'),
      ))
        '${month.year}-${month.month}',
    ];
    // A young book has no long row of empty months.
    expect(months('2026-12', '2026-12', '2026-11'), [
      '2026-10',
      '2026-11',
      '2026-12',
    ]);
    expect(months('2026-12', '2026-12', '2026-09'), [
      '2026-9',
      '2026-10',
      '2026-11',
      '2026-12',
    ]);
    expect(months('2026-02', '2026-02', '2020-01'), [
      '2025-9',
      '2025-10',
      '2025-11',
      '2025-12',
      '2026-1',
      '2026-2',
    ]);
    // An older one stands among its neighbours.
    expect(months('2026-12', '2025-12', '2020-01'), [
      '2025-9',
      '2025-10',
      '2025-11',
      '2025-12',
      '2026-1',
      '2026-2',
    ]);
    final random = Random(5);
    for (var round = 0; round < 500; round++) {
      final now = DateTime(2026, 1 + random.nextInt(12));
      final chosen = DateTime(2026, random.nextInt(40) - 24);
      final shown = monthsAround(
        now: now,
        chosen: chosen,
        first: random.nextInt(5) == 0
            ? null
            : DateTime(2026, random.nextInt(40) - 30),
      );
      expect(shown, contains(chosen), reason: '$now $chosen');
      expect(shown.length, inInclusiveRange(3, 6));
    }
  });
}
