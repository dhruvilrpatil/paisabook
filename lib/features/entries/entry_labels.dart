import 'package:intl/intl.dart' show DateFormat;

import '../../domain/entry_event.dart';
import '../../domain/entry_filter.dart';
import '../../domain/figures.dart' show Days;
import '../../domain/money.dart';
import '../../domain/pending_change.dart';
import '../../domain/place.dart';

String directionLabel(Direction direction) => switch (direction) {
  Direction.credit => 'Income',
  Direction.debit => 'Expense',
};

String paymentLabel(PaymentMode mode) => switch (mode) {
  PaymentMode.cash => 'Cash',
  PaymentMode.upi => 'UPI',
  PaymentMode.card => 'Card',
  PaymentMode.bank => 'Bank',
  PaymentMode.other => 'Other',
};

/// The same as the place where the money is.
String accountLabel(PaymentMode mode) => switch (mode) {
  PaymentMode.bank => 'Bank account',
  _ => paymentLabel(mode),
};

/// Another app may have stored a blank one.
String categoryLabel(String category) =>
    category.trim().isEmpty ? 'No category' : category;

/// Offered first when adding an entry. The full list is one tap away.
List<String> commonCategories(Direction direction) => switch (direction) {
  Direction.debit => const [
    'Food',
    'Travel',
    'Rent',
    'Shopping',
    'Bills',
    'Health',
  ],
  Direction.credit => const ['Salary', 'Sales', 'Gifts', 'Rent'],
};

String fieldLabel(EntryField field) => switch (field) {
  EntryField.money => 'Amount',
  EntryField.category => 'Category',
  EntryField.paymentMode => 'Payment',
  EntryField.note => 'Note',
  EntryField.occurredAt => 'Date',
  EntryField.place => 'Place',
};

/// The amount with a sign, so colour is never the only clue.
String signedAmount(Money money) => signedSum(Totals.of(money).balance);

String signedSum(BigInt sum) =>
    '${sum > BigInt.zero ? '+' : ''}${formatRupees(sum)}';

DateTime localTime(int micros) =>
    DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true).toLocal();

/// Midnight at the start of the day of [micros], where the phone is.
DateTime localDay(int micros) {
  final time = localTime(micros);
  return DateTime(time.year, time.month, time.day);
}

String formatDay(DateTime time) => DateFormat('d MMM y').format(time);

/// How a day is called beside its date, such as `(Today) Thursday`.
String dayTitle(DateTime day, DateTime today) {
  final weekday = DateFormat('EEEE').format(day);
  if (day == today) return '(Today) $weekday';
  if (day == DateTime(today.year, today.month, today.day - 1)) {
    return '(Yesterday) $weekday';
  }
  return weekday;
}

/// Such as `1–31 December 2026`. Null stands for all time.
String daysText(Days? days) {
  if (days == null) return 'All time';
  final (:from, :to) = days;
  final last = DateFormat('d MMMM y').format(to);
  if (from == to) return last;
  if (from.year != to.year) {
    return '${DateFormat('d MMMM y').format(from)} – $last';
  }
  return from.month == to.month
      ? '${from.day}–$last'
      : '${DateFormat('d MMMM').format(from)} – $last';
}

/// Such as `Today at 10:56 AM` or `24 December at 4:32 PM`.
String momentText(DateTime time, DateTime now) {
  final day = DateTime(time.year, time.month, time.day);
  final name = day == DateTime(now.year, now.month, now.day)
      ? 'Today'
      : day == DateTime(now.year, now.month, now.day - 1)
      ? 'Yesterday'
      : DateFormat(time.year == now.year ? 'd MMMM' : 'd MMMM y').format(time);
  return '$name at ${formatTime(time)}';
}

/// What a filter leaves over, such as `Food · 1–31 December 2026`.
String filterText(EntryFilter filter) => [
  if (filter.category case final name?) categoryLabel(name),
  if (filter.direction case final direction?) directionLabel(direction),
  if (filter.paymentMode case final mode?) paymentLabel(mode),
  if (filter.text.trim() case final words when words.isNotEmpty) '“$words”',
  if (filter.deleted) 'Deleted',
  if ((filter.from, filter.to) case (final from?, final to?))
    daysText((from: from, to: to)),
].join(' · ');

String formatTime(DateTime time) => DateFormat('h:mm a').format(time);

String formatMoment(DateTime time) =>
    DateFormat('d MMM y, h:mm a').format(time);

String fieldValue(EntryPatch patch, EntryField field) => switch (field) {
  EntryField.money => signedAmount(patch.money!),
  EntryField.category => categoryLabel(patch.category!),
  EntryField.paymentMode => paymentLabel(patch.paymentMode!),
  EntryField.note => patch.note!.isEmpty ? 'No note' : patch.note!,
  EntryField.occurredAt => formatMoment(localTime(patch.occurredAtMicros!)),
  EntryField.place => placeText(patch.place!),
};

/// Such as `15.299326, 74.123996 (within 12 m)`.
String placeText(Place place) =>
    '${place.coordinates} (within ${metresText(place.accuracyM)})';

/// Such as `12 m` or `1.4 km`.
String metresText(int metres) =>
    metres < 1000 ? '$metres m' : '${(metres / 1000).toStringAsFixed(1)} km';

String reasonText(PendingChange change) => switch (change.reason) {
  OutboxReason.access => 'You lost access to this book before this was sent.',
  OutboxReason.refused =>
    'The server refused this. Your role may have changed, or the book may be '
        'archived.',
  OutboxReason.dependsOnOther =>
    'This builds on another change that was not accepted.',
  OutboxReason.mismatch =>
    'The server has something different under the same ID.',
  OutboxReason.quota =>
    'PaisaBook has reached its daily limit. This will be sent later.',
  OutboxReason.network || null => 'Waiting to be sent.',
};
