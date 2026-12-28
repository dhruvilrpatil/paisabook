import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/entry_filter.dart';
import 'package:paisabook/domain/figures.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/features/entries/entry_labels.dart';

void main() {
  test('a period is named as shortly as it can be', () {
    String name(DateTime from, DateTime to) => daysText((from: from, to: to));
    expect(daysText(null), 'All time');
    expect(daysText(monthOf(DateTime(2026, 12, 9))), '1–31 December 2026');
    expect(
      name(DateTime(2026, 12, 25), DateTime(2026, 12, 25)),
      '25 December 2026',
    );
    expect(
      name(DateTime(2026), DateTime(2026, 12, 31)),
      '1 January – 31 December 2026',
    );
    expect(
      name(DateTime(2025, 12, 30), DateTime(2026, 1, 2)),
      '30 December 2025 – 2 January 2026',
    );
  });

  test('a moment says the day only as far as it is needed', () {
    final now = DateTime(2026, 1, 1, 12);
    expect(momentText(DateTime(2026, 1, 1, 10, 56), now), 'Today at 10:56 AM');
    // Also across the year.
    expect(
      momentText(DateTime(2025, 12, 31, 16, 32), now),
      'Yesterday at 4:32 PM',
    );
    expect(
      momentText(DateTime(2025, 12, 24, 0, 5), now),
      '24 December 2025 at 12:05 AM',
    );
    expect(momentText(DateTime(2026, 3, 4, 13), now), '4 March at 1:00 PM');
  });

  test('a filter says everything it leaves out', () {
    expect(filterText(const EntryFilter()), '');
    expect(
      filterText(
        EntryFilter(
          category: 'Food',
          direction: Direction.debit,
          paymentMode: PaymentMode.upi,
          text: ' thali ',
          deleted: true,
          from: DateTime(2026, 12),
          to: DateTime(2026, 12, 31),
        ),
      ),
      'Food · Expense · UPI · “thali” · Deleted · 1–31 December 2026',
    );
  });
}
