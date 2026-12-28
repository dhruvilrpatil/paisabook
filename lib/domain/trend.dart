import 'dart:math';

import 'package:meta/meta.dart';

import 'entry_event.dart' show maxOccurredAtMicros;
import 'money.dart';

/// What a book held at the end of one day.
@immutable
class DayBalance {
  const DayBalance(this.day, this.balance);

  /// Midnight at the start of the day, where the phone is.
  final DateTime day;
  final BigInt balance;
}

/// How the balance of a book moved over a number of days.
@immutable
class Trend {
  const Trend(this.points, {this.later, this.began, this.isWhole = false});

  /// The balance before the first of [days] days, then after each of them. The
  /// last one is today.
  final List<DayBalance> points;

  /// The sum of what is dated after today. It counts towards the balance of the
  /// book, but has no place on a line that ends today.
  final BigInt? later;

  /// The day of the oldest entry. Null for an empty book.
  final DateTime? began;

  /// Whether the line begins with the book and not at the asked day, because there
  /// was nothing before.
  final bool isWhole;

  int get days => points.length - 1;

  BigInt get change => points.last.balance - points.first.balance;

  /// Whether nothing happened on any of these days.
  bool get isFlat => points.every((p) => p.balance == points.first.balance);

  /// The same line, but only its last [days] days. A younger book begins on the day
  /// before its first entry. Otherwise all of it would be squeezed into a corner.
  Trend last(int days) {
    final asked = points.length - days - 1;
    final first = began;
    if (first == null) {
      return Trend(points.sublist(asked), later: later);
    }
    final from = points.first.day;
    // Counted without the clock, because a day can have 23 or 25 hours.
    final before =
        DateTime.utc(
          first.year,
          first.month,
          first.day,
        ).difference(DateTime.utc(from.year, from.month, from.day)).inDays -
        1;
    final start = max(asked, min(before, points.length - _least - 1));
    return Trend(
      points.sublist(start),
      later: later,
      began: first,
      isWhole: start > asked,
    );
  }

  /// A line needs some days to look like one.
  static const _least = 7;

  /// Adds up [entries], given as their moment and their money.
  factory Trend.of(
    Iterable<(int, Money)> entries, {
    required DateTime today,
    required int days,
  }) {
    final sorted = entries.toList()..sort((a, b) => a.$1.compareTo(b.$1));
    final points = <DayBalance>[];
    var sum = BigInt.zero;
    var next = 0;
    void addUntil(int end) {
      while (next < sorted.length && sorted[next].$1 < end) {
        sum += Totals.of(sorted[next++].$2).balance;
      }
    }

    var day = DateTime(today.year, today.month, today.day - days);
    while (points.length <= days) {
      // The next calendar day, because a day can have 23 or 25 hours.
      final next = DateTime(day.year, day.month, day.day + 1);
      addUntil(next.microsecondsSinceEpoch);
      points.add(DayBalance(day, sum));
      day = next;
    }
    final now = sum;
    addUntil(maxOccurredAtMicros);
    return Trend(
      points,
      later: sum == now ? null : sum - now,
      began: sorted.isEmpty
          ? null
          : DateTime.fromMicrosecondsSinceEpoch(sorted.first.$1),
    );
  }
}

/// How much of the income has been spent, in whole percent and rounded down.
/// Null without income, because then there is nothing to compare with. Anything
/// above 999 is given as 1000.
int? spentPercent(Totals totals) {
  if (totals.income <= BigInt.zero) return null;
  final percent = totals.expense * BigInt.from(100) ~/ totals.income;
  return percent > BigInt.from(999) ? 1000 : percent.toInt();
}

String spentText(int percent) =>
    percent > 999 ? 'Over 999% of income spent' : '$percent% of income spent';
