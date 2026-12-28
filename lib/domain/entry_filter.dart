import 'package:meta/meta.dart';

import 'category.dart';
import 'entry_event.dart';
import 'money.dart';

/// Narrows the entries shown. Never changes the book's own totals.
@immutable
class EntryFilter {
  const EntryFilter({
    this.direction,
    this.category,
    this.paymentMode,
    this.from,
    this.to,
    this.deleted = false,
    this.text = '',
  });

  final Direction? direction;
  final String? category;
  final PaymentMode? paymentMode;

  /// First and last day to include, as calendar days where the phone is.
  final DateTime? from;
  final DateTime? to;

  /// Show deleted entries instead of live ones.
  final bool deleted;

  /// Part of a category, a note or an amount.
  final String text;

  EntryFilter withText(String text) => EntryFilter(
    direction: direction,
    category: category,
    paymentMode: paymentMode,
    from: from,
    to: to,
    deleted: deleted,
    text: text,
  );

  bool get isActive =>
      text.trim().isNotEmpty ||
      deleted ||
      direction != null ||
      category != null ||
      paymentMode != null ||
      from != null ||
      to != null;

  /// [inside] are the keys of all categories inside the wanted one.
  bool matches(
    EntryPatch values, {
    required bool isDeleted,
    Set<String> inside = const {},
  }) {
    if (isDeleted != deleted) return false;
    if (direction != null && values.money!.direction != direction) return false;
    if (category case final wanted?) {
      final key = Category.keyOf(values.category!);
      if (key != Category.keyOf(wanted) && !inside.contains(key)) return false;
    }
    if (paymentMode != null && values.paymentMode != paymentMode) return false;
    final time = values.occurredAtMicros!;
    if (from case final day?) {
      final start = DateTime(day.year, day.month, day.day);
      if (time < start.microsecondsSinceEpoch) return false;
    }
    if (to case final day?) {
      // The next midnight, which is right on days of 23 or 25 hours as well.
      final end = DateTime(day.year, day.month, day.day + 1);
      if (time >= end.microsecondsSinceEpoch) return false;
    }
    return _hasText(values);
  }

  bool _hasText(EntryPatch values) {
    final wanted = text.trim().toLowerCase();
    if (wanted.isEmpty) return true;
    // Typed with or without the commas and the sign for rupees.
    final digits = wanted.replaceAll(RegExp('[₹,]'), '');
    return values.category!.toLowerCase().contains(wanted) ||
        values.note!.toLowerCase().contains(wanted) ||
        (digits.isNotEmpty &&
            rupeesForInput(values.money!.amountMinor).contains(digits));
  }
}
