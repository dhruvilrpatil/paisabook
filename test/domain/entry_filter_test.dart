import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/entry_filter.dart';
import 'package:paisabook/domain/money.dart';

import '../support/entry_fixtures.dart';

EntryPatch at(DateTime time, {Money? money}) => EntryPatch(
  money: money ?? debit(1),
  category: 'Food',
  paymentMode: PaymentMode.upi,
  note: '',
  occurredAtMicros: time.microsecondsSinceEpoch,
);

void main() {
  test('days are whole local days, to the microsecond', () {
    final filter = EntryFilter(
      from: DateTime(2026, 3, 1, 15),
      to: DateTime(2026, 3, 1),
    );
    bool shows(DateTime t) => filter.matches(at(t), isDeleted: false);
    expect(shows(DateTime(2026, 3)), isTrue);
    expect(shows(DateTime(2026, 3, 1, 23, 59, 59, 999, 999)), isTrue);
    expect(shows(DateTime(2026, 2, 28, 23, 59, 59, 999, 999)), isFalse);
    expect(shows(DateTime(2026, 3, 2)), isFalse);
    // The same instant written in UTC falls on the same local day.
    expect(shows(DateTime(2026, 3).toUtc()), isTrue);
  });

  // CI also runs this in New York time, where two days last 23 and 25 hours.
  // Windows ignores daylight saving when a zone is set for one program.
  test('every day of a year holds exactly its own moments', () {
    for (var n = 0; n < 365; n++) {
      final day = DateTime(2026, 1, 1 + n);
      final next = DateTime(2026, 1, 2 + n);
      final filter = EntryFilter(from: day, to: day);
      bool shows(int micros) => filter.matches(
        EntryPatch(
          money: debit(1),
          category: 'Food',
          paymentMode: PaymentMode.upi,
          note: '',
          occurredAtMicros: micros,
        ),
        isDeleted: false,
      );
      expect(shows(day.microsecondsSinceEpoch), isTrue, reason: '$day');
      expect(shows(day.microsecondsSinceEpoch - 1), isFalse, reason: '$day');
      expect(shows(next.microsecondsSinceEpoch - 1), isTrue, reason: '$day');
      expect(shows(next.microsecondsSinceEpoch), isFalse, reason: '$day');
    }
  });

  test('the last day of a month and a year work', () {
    for (final day in [DateTime(2026, 12, 31), DateTime(2028, 2, 29)]) {
      final filter = EntryFilter(from: day, to: day);
      final late = DateTime(day.year, day.month, day.day, 23, 59);
      expect(filter.matches(at(late), isDeleted: false), isTrue);
    }
  });

  test('text is found in the category, the note and the amount', () {
    final values = EntryPatch(
      money: debit(12750050),
      category: 'Travel',
      paymentMode: PaymentMode.upi,
      note: 'Train to Madgaon',
      occurredAtMicros: 0,
    );
    bool finds(String text) =>
        const EntryFilter().withText(text).matches(values, isDeleted: false);
    for (final text in ['', '  ', 'trav', 'MADGAON', ' to mad ']) {
      expect(finds(text), isTrue, reason: text);
    }
    for (final text in ['127500', '1,27,500', '₹1,27,500.50', '7500.5']) {
      expect(finds(text), isTrue, reason: text);
    }
    for (final text in ['bus', '127501', 'upi', ',', '₹']) {
      // A comma or a sign alone is no amount. It would match every entry.
      expect(finds(text), isFalse, reason: text);
    }
    expect(const EntryFilter(text: ' ').isActive, isFalse);
    expect(const EntryFilter(text: 'a').isActive, isTrue);
    final both = const EntryFilter(direction: Direction.credit).withText('tra');
    expect(both.matches(values, isDeleted: false), isFalse);
  });

  test('each condition narrows on its own', () {
    final values = at(DateTime(2026));
    bool shows(EntryFilter f) => f.matches(values, isDeleted: false);
    expect(shows(const EntryFilter()), isTrue);
    expect(shows(const EntryFilter(direction: Direction.credit)), isFalse);
    expect(shows(const EntryFilter(category: 'Rent')), isFalse);
    expect(
      shows(EntryFilter(category: ' ${values.category!.toUpperCase()}')),
      isTrue,
    );
    // One that has it inside shows it too.
    expect(
      const EntryFilter(category: 'Rent').matches(
        values,
        isDeleted: false,
        inside: {values.category!.toLowerCase()},
      ),
      isTrue,
    );
    expect(shows(const EntryFilter(paymentMode: PaymentMode.cash)), isFalse);
    expect(shows(const EntryFilter(deleted: true)), isFalse);
    expect(
      const EntryFilter(deleted: true).matches(values, isDeleted: true),
      isTrue,
    );
  });
}
