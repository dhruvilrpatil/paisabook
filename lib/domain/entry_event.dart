import 'dart:convert';

import 'package:meta/meta.dart';

import 'book.dart' show isLedgerId;
import 'money.dart';
import 'place.dart';

enum PaymentMode { cash, upi, card, bank, other }

enum EventKind { create, edit, delete }

/// The parts of an entry that can change on their own.
enum EntryField {
  money,
  category,
  paymentMode,
  note,
  occurredAt,

  /// The only one that an entry can be without.
  place;

  static final required = values.where((field) => field != place).toSet();
}

const int maxCategoryLength = 60;
const int maxNoteLength = 500;

final int minOccurredAtMicros = DateTime.utc(1900).microsecondsSinceEpoch;
final int maxOccurredAtMicros = DateTime.utc(2200).microsecondsSinceEpoch;

/// A server timestamp at full precision. A [DateTime] would drop digits that
/// decide which of two edits came last.
@immutable
class ServerTime implements Comparable<ServerTime> {
  const ServerTime(this.seconds, this.nanoseconds);

  final int seconds;
  final int nanoseconds;

  DateTime toLocal() => DateTime.fromMicrosecondsSinceEpoch(
    seconds * 1000000 + nanoseconds ~/ 1000,
    isUtc: true,
  ).toLocal();

  @override
  int compareTo(ServerTime other) {
    final bySecond = seconds.compareTo(other.seconds);
    return bySecond != 0 ? bySecond : nanoseconds.compareTo(other.nanoseconds);
  }

  @override
  bool operator ==(Object other) =>
      other is ServerTime &&
      other.seconds == seconds &&
      other.nanoseconds == nanoseconds;

  @override
  int get hashCode => Object.hash(seconds, nanoseconds);
}

/// The fields one event sets. A missing field is left alone.
@immutable
class EntryPatch {
  const EntryPatch({
    this.money,
    this.category,
    this.paymentMode,
    this.note,
    this.occurredAtMicros,
    this.place,
  });

  static const EntryPatch empty = EntryPatch();

  final Money? money;
  final String? category;
  final PaymentMode? paymentMode;
  final String? note;

  /// Microseconds since 1970 in UTC, which is as fine as the server stores.
  final int? occurredAtMicros;

  /// Where the entry was made, which every member of the book can see.
  final Place? place;

  Set<EntryField> get fields => {
    if (money != null) EntryField.money,
    if (category != null) EntryField.category,
    if (paymentMode != null) EntryField.paymentMode,
    if (note != null) EntryField.note,
    if (occurredAtMicros != null) EntryField.occurredAt,
    if (place != null) EntryField.place,
  };

  bool get isEmpty => fields.isEmpty;
  bool get isComplete => fields.containsAll(EntryField.required);

  /// What every event on the server is known to satisfy. Text length is left
  /// out on purpose: the server may count characters differently, and calling an
  /// accepted event damaged would hide the totals from everyone in the book.
  bool get isValid {
    final amount = money?.amountMinor ?? 1;
    final time = occurredAtMicros ?? 0;
    return amount >= 1 &&
        amount <= maxAmountMinor &&
        (category?.isNotEmpty ?? true) &&
        time >= minOccurredAtMicros &&
        time < maxOccurredAtMicros &&
        (place?.isValid ?? true);
  }

  /// The stricter limits for what someone enters here. The server accepts
  /// anything that passes.
  bool get isValidInput =>
      isValid &&
      (category == null ||
          (category!.trim().isNotEmpty &&
              category!.length <= maxCategoryLength)) &&
      (note?.length ?? 0) <= maxNoteLength;

  /// Only what differs from [before]. Editing a note must not send the amount.
  EntryPatch changedFrom(EntryPatch before) => EntryPatch(
    money: money == before.money ? null : money,
    category: category == before.category ? null : category,
    paymentMode: paymentMode == before.paymentMode ? null : paymentMode,
    note: note == before.note ? null : note,
    occurredAtMicros: occurredAtMicros == before.occurredAtMicros
        ? null
        : occurredAtMicros,
    place: place == before.place ? null : place,
  );

  /// The same without the place, which belongs to one moment and is never used again.
  EntryPatch get withoutPlace => EntryPatch(
    money: money,
    category: category,
    paymentMode: paymentMode,
    note: note,
    occurredAtMicros: occurredAtMicros,
  );

  Map<String, Object> toJson() => {
    if (money case final value?)
      'money': {
        'direction': value.direction.name,
        'amount_minor': value.amountMinor,
      },
    'category': ?category,
    'payment_mode': ?paymentMode?.name,
    'note': ?note,
    'occurred_at': ?occurredAtMicros,
    'place': ?place?.toJson(),
  };

  factory EntryPatch.fromJson(Map<String, dynamic> json) {
    final money = json['money'] as Map<String, dynamic>?;
    final mode = json['payment_mode'] as String?;
    final place = json['place'] as Map<String, dynamic>?;
    return EntryPatch(
      money: money == null
          ? null
          : Money(
              Direction.values.byName(money['direction'] as String),
              money['amount_minor'] as int,
            ),
      category: json['category'] as String?,
      paymentMode: mode == null ? null : PaymentMode.values.byName(mode),
      note: json['note'] as String?,
      occurredAtMicros: json['occurred_at'] as int?,
      place: place == null ? null : Place.fromJson(place),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EntryPatch &&
      other.money == money &&
      other.category == category &&
      other.paymentMode == paymentMode &&
      other.note == note &&
      other.occurredAtMicros == occurredAtMicros &&
      other.place == place;

  @override
  int get hashCode =>
      Object.hash(money, category, paymentMode, note, occurredAtMicros, place);
}

/// One immutable create, edit or delete. [updatedAt] is set by the server and
/// is null until it has accepted the event.
@immutable
class EntryEvent {
  const EntryEvent({
    required this.opId,
    required this.entryId,
    required this.baseId,
    required this.kind,
    required this.patch,
    required this.createdBy,
    required this.updatedBy,
    this.updatedAt,
  });

  factory EntryEvent.create({
    required String opId,
    required EntryPatch patch,
    required String actor,
  }) => EntryEvent(
    opId: opId,
    entryId: opId,
    baseId: '',
    kind: EventKind.create,
    patch: patch,
    createdBy: actor,
    updatedBy: actor,
  );

  final String opId;
  final String entryId;
  final String baseId;
  final EventKind kind;
  final EntryPatch patch;
  final String createdBy;
  final String updatedBy;
  final ServerTime? updatedAt;

  bool get isConfirmed => updatedAt != null;

  /// The same checks the server makes, apart from access and the base event.
  bool get isValid =>
      isLedgerId(opId) &&
      isLedgerId(entryId) &&
      patch.isValid &&
      switch (kind) {
        EventKind.create =>
          opId == entryId &&
              baseId.isEmpty &&
              patch.isComplete &&
              createdBy == updatedBy,
        EventKind.edit =>
          opId != entryId && isLedgerId(baseId) && !patch.isEmpty,
        EventKind.delete =>
          opId != entryId && isLedgerId(baseId) && patch.isEmpty,
      };

  EntryEvent confirmedAt(ServerTime time) => EntryEvent(
    opId: opId,
    entryId: entryId,
    baseId: baseId,
    kind: kind,
    patch: patch,
    createdBy: createdBy,
    updatedBy: updatedBy,
    updatedAt: time,
  );

  /// Everything the author chose, in a fixed order. Two events with the same
  /// text are the same event, whatever time the server gave them.
  String get payload => jsonEncode({
    'entry_id': entryId,
    'base_id': baseId,
    'kind': kind.name,
    'patch': patch.toJson(),
    'created_by': createdBy,
    'updated_by': updatedBy,
  });

  factory EntryEvent.fromPayload(
    String opId,
    String payload, [
    ServerTime? updatedAt,
  ]) {
    final json = jsonDecode(payload) as Map<String, dynamic>;
    return EntryEvent(
      opId: opId,
      entryId: json['entry_id'] as String,
      baseId: json['base_id'] as String,
      kind: EventKind.values.byName(json['kind'] as String),
      patch: EntryPatch.fromJson(json['patch'] as Map<String, dynamic>),
      createdBy: json['created_by'] as String,
      updatedBy: json['updated_by'] as String,
      updatedAt: updatedAt,
    );
  }

  // Never prints amounts, notes or people.
  @override
  String toString() => 'EntryEvent(${kind.name})';
}
