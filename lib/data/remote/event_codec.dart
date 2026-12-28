import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entry_event.dart';
import '../../domain/money.dart';
import '../../domain/place.dart';
import '../../domain/reducer.dart';
import 'firestore_support.dart';

/// An event as the server stores it. The server fills in the time.
Map<String, dynamic> encodeEvent(EntryEvent event) => {
  'entry_id': event.entryId,
  'base_id': event.baseId,
  'kind': event.kind.name,
  'patch': {
    ...event.patch.toJson(),
    if (event.patch.occurredAtMicros case final micros?)
      'occurred_at': Timestamp.fromMicrosecondsSinceEpoch(micros),
  },
  'created_by': event.createdBy,
  ...auditBy(event.updatedBy),
};

/// Reads a confirmed event. Throws [HistoryException] if anything is missing or
/// of the wrong type, because guessing could change a total.
EntryEvent decodeEvent(String opId, Map<String, dynamic>? data) {
  try {
    final time = data!['updated_at'] as Timestamp;
    final patch = data['patch'] as Map<String, dynamic>;
    final money = patch['money'] as Map<String, dynamic>?;
    final occurred = patch['occurred_at'] as Timestamp?;
    final mode = patch['payment_mode'] as String?;
    final place = patch['place'] as Map<String, dynamic>?;
    final event = EntryEvent(
      opId: opId,
      entryId: data['entry_id'] as String,
      baseId: data['base_id'] as String,
      kind: EventKind.values.byName(data['kind'] as String),
      patch: EntryPatch(
        money: money == null
            ? null
            : Money(
                Direction.values.byName(money['direction'] as String),
                money['amount_minor'] as int,
              ),
        category: patch['category'] as String?,
        paymentMode: mode == null ? null : PaymentMode.values.byName(mode),
        note: patch['note'] as String?,
        occurredAtMicros: occurred?.microsecondsSinceEpoch,
        place: place == null ? null : Place.fromJson(place),
      ),
      createdBy: data['created_by'] as String,
      updatedBy: data['updated_by'] as String,
      updatedAt: ServerTime(time.seconds, time.nanoseconds),
    );
    if (!event.isValid) throw const HistoryException();
    return event;
  } on Object {
    throw const HistoryException();
  }
}
