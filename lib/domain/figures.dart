import 'dart:math';

import 'package:meta/meta.dart';

import 'entry_event.dart';
import 'money.dart';

/// What came in and went out during one month.
@immutable
class MonthFigures {
  const MonthFigures._(this.totals, this.categories, this.days);

  static final empty = MonthFigures._(Totals.zero, const {}, const {});

  final Totals totals;
  final Map<String, Totals> categories;

  /// By the day of the month, from 1.
  final Map<int, Totals> days;
}

/// All live entries of a book, added up in the ways the screens show them. Made
/// in one pass, because a book may have thousands of entries.
@immutable
class BookFigures {
  const BookFigures._(this.months, this.accounts);

  /// By the first day of the month, where the phone is. Only months with entries.
  final Map<DateTime, MonthFigures> months;
  final Map<PaymentMode, Totals> accounts;

  MonthFigures month(DateTime day) =>
      months[DateTime(day.year, day.month)] ?? MonthFigures.empty;

  factory BookFigures.of(Iterable<EntryPatch> live) {
    final months = <DateTime, MonthFigures>{};
    final accounts = <PaymentMode, Totals>{};
    var day = DateTime(1);
    var start = 1;
    var end = 0;
    for (final entry in live) {
      final at = entry.occurredAtMicros!;
      // Entries of one day mostly follow each other. Looking up the calendar for
      // each of them would be slow.
      if (at < start || at >= end) {
        final time = DateTime.fromMicrosecondsSinceEpoch(at);
        day = DateTime(time.year, time.month, time.day);
        start = day.microsecondsSinceEpoch;
        end = DateTime(day.year, day.month, day.day + 1).microsecondsSinceEpoch;
      }
      final sum = Totals.of(entry.money!);
      final month = DateTime(day.year, day.month);
      final figures = months[month] ?? MonthFigures._(Totals.zero, {}, {});
      figures.categories.add(entry.category!, sum);
      figures.days.add(day.day, sum);
      months[month] = MonthFigures._(
        figures.totals + sum,
        figures.categories,
        figures.days,
      );
      accounts.add(entry.paymentMode!, sum);
    }
    return BookFigures._(months, accounts);
  }
}

extension<K> on Map<K, Totals> {
  void add(K key, Totals sum) => this[key] = (this[key] ?? Totals.zero) + sum;
}

/// One part of a whole, such as a category of a month.
@immutable
class Share {
  const Share(this.name, this.amount, this.tenThousandths);

  /// Null for everything that is too small to be named.
  final String? name;
  final BigInt amount;

  /// The size of this part. Only for drawing; the amount is what counts.
  final int tenThousandths;
}

/// The largest categories in one direction, largest first. The rest is put
/// together, so that a chart never has more parts than can be told apart.
List<Share> largestShares(
  Map<String, Totals> categories,
  Direction direction, {
  int most = 4,
}) {
  BigInt of(Totals sum) =>
      direction == Direction.credit ? sum.income : sum.expense;
  final parts =
      [
        for (final MapEntry(:key, :value) in categories.entries)
          if (of(value) > BigInt.zero) (key, of(value)),
      ]..sort((a, b) {
        final bySize = b.$2.compareTo(a.$2);
        return bySize != 0 ? bySize : a.$1.compareTo(b.$1);
      });
  final whole = parts.fold(BigInt.zero, (sum, part) => sum + part.$2);
  Share share(String? name, BigInt amount) =>
      Share(name, amount, (amount * BigInt.from(10000) ~/ whole).toInt());
  // One left over is named rather than called “the rest”.
  final named = parts.length <= most + 1 ? parts.length : most;
  return [
    for (final (name, amount) in parts.take(named)) share(name, amount),
    if (parts.length > named)
      share(
        null,
        parts.skip(named).fold(BigInt.zero, (sum, part) => sum + part.$2),
      ),
  ];
}

/// [shares] of a whole in whole percent. Together they are always exactly 100, so
/// those that lost most by rounding down get what is left.
List<int> percentages(List<int> shares) {
  final whole = shares.fold(0, (sum, share) => sum + share);
  if (whole == 0) return [for (final _ in shares) 0];
  final result = [for (final share in shares) share * 100 ~/ whole];
  final byLoss = [for (var i = 0; i < shares.length; i++) i]
    ..sort((a, b) {
      final loss = (shares[b] * 100 % whole).compareTo(shares[a] * 100 % whole);
      return loss != 0 ? loss : a.compareTo(b);
    });
  final left = 100 - result.fold<int>(0, (sum, part) => sum + part);
  for (final i in byLoss.take(left)) {
    result[i]++;
  }
  return result;
}

/// The months to compare: up to six, ending with [now], or a little after [chosen]
/// when that is older. Empty ones before [first], the oldest with an entry, are left
/// out as long as three remain.
List<DateTime> monthsAround({
  required DateTime now,
  required DateTime chosen,
  required DateTime? first,
}) {
  int count(DateTime month) => month.year * 12 + month.month - 1;
  final newest = max(count(now), count(chosen));
  final last = newest - count(chosen) < 6 ? newest : count(chosen) + 2;
  final oldest = first == null ? last : count(first);
  final start = min(max(last - 5, oldest), min(last - 2, count(chosen)));
  return [
    for (var month = start; month <= last; month++)
      DateTime(month ~/ 12, month % 12 + 1),
  ];
}

/// What went into one category, and how many entries did it.
@immutable
class CategorySum {
  const CategorySum(
    this.name,
    this.amount,
    this.count, [
    this.inside = const [],
  ]);

  final String name;
  final BigInt amount;
  final int count;

  /// What it consists of, largest first. Empty when nothing stands inside it. What
  /// was put on the category itself has its name.
  final List<CategorySum> inside;
}

/// Adds up one direction by category, largest first. Those inside another one count
/// for that one as well.
List<CategorySum> sumByCategory(
  Iterable<EntryPatch> entries,
  Direction direction, {
  required String Function(String category) nameOf,
  required String Function(String category) topOf,
}) {
  // Entries name few categories, and looking them up for each entry would be slow.
  final byName = <String, (BigInt, int)>{};
  for (final entry in entries) {
    final money = entry.money!;
    if (money.direction != direction) continue;
    final (amount, count) = byName[entry.category!] ?? (BigInt.zero, 0);
    byName[entry.category!] = (
      amount + BigInt.from(money.amountMinor),
      count + 1,
    );
  }
  final byTop = <String, Map<String, (BigInt, int)>>{};
  for (final MapEntry(:key, value: (amount, count)) in byName.entries) {
    final parts = byTop[topOf(key)] ??= {};
    final (before, many) = parts[nameOf(key)] ?? (BigInt.zero, 0);
    parts[nameOf(key)] = (before + amount, many + count);
  }
  List<CategorySum> sorted(Iterable<CategorySum> sums) =>
      sums.toList()..sort((a, b) {
        final bySize = b.amount.compareTo(a.amount);
        return bySize != 0 ? bySize : a.name.compareTo(b.name);
      });
  return sorted([
    for (final MapEntry(key: top, value: parts) in byTop.entries)
      CategorySum(
        top,
        parts.values.fold(BigInt.zero, (sum, part) => sum + part.$1),
        parts.values.fold(0, (sum, part) => sum + part.$2),
        parts.length == 1 && parts.containsKey(top)
            ? const []
            : sorted([
                for (final MapEntry(:key, value: (amount, count))
                    in parts.entries)
                  CategorySum(key, amount, count),
              ]),
      ),
  ]);
}

/// Whole days, the first and the last one included.
typedef Days = ({DateTime from, DateTime to});

Days monthOf(DateTime day) => (
  from: DateTime(day.year, day.month),
  to: DateTime(day.year, day.month + 1, 0),
);
