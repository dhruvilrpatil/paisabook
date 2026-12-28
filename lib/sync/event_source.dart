import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';

import '../data/remote/event_codec.dart';
import '../data/remote/firestore_support.dart';
import '../domain/entry_event.dart';
import '../domain/reducer.dart';

/// A book's history as Firestore reports it.
@immutable
class EventSnapshot {
  const EventSnapshot({
    required this.confirmed,
    required this.present,
    required this.isLive,
    required this.hasPendingWrites,
    this.isReadable = true,
  });

  /// Events the server has confirmed.
  final List<EntryEvent> confirmed;

  /// Every event listed, including ones still being sent from this device.
  final Set<String> present;

  /// The server backs this snapshot. Otherwise it is only what was cached.
  final bool isLive;
  final bool hasPendingWrites;

  /// False if an event could not be understood.
  final bool isReadable;
}

abstract interface class EventSource {
  /// The whole history, never a page of it.
  Stream<EventSnapshot> watch(String ledgerId);

  /// What the server confirmed at [since] or later, and all that comes after it. Reads
  /// nothing older, so it is only for books that were downloaded before.
  Stream<List<EntryEvent>> watchSince(String ledgerId, ServerTime since);

  /// Completes when the server has answered. While offline, that can be a long
  /// time, and nothing may wait for it.
  Future<void> send(String ledgerId, EntryEvent event);

  /// Asks the server for one event. Null means it is certainly not there.
  Future<EntryEvent?> fetch(String ledgerId, String opId);

  /// Completes once everything sent in earlier runs has been answered. It does
  /// not say whether any of it was accepted.
  Future<void> settleEarlierWrites();
}

class FirestoreEventSource implements EventSource {
  FirestoreEventSource(FirebaseFirestore db) : _paths = FirestorePaths(db);

  final FirestorePaths _paths;

  DocumentReference<Map<String, dynamic>> _event(String ledger, String op) =>
      _paths.events(ledger).doc(op);

  @override
  Stream<EventSnapshot> watch(String ledgerId) {
    // Events never change, so each is read only once.
    final decoded = <String, EntryEvent>{};
    return _paths
        .events(ledgerId)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          final confirmed = <EntryEvent>[];
          var readable = true;
          for (final doc in snapshot.docs) {
            if (doc.metadata.hasPendingWrites) continue;
            try {
              confirmed.add(
                decoded[doc.id] ??= decodeEvent(doc.id, doc.data()),
              );
            } on HistoryException {
              readable = false;
            }
          }
          return EventSnapshot(
            confirmed: confirmed,
            present: {for (final doc in snapshot.docs) doc.id},
            isLive: !snapshot.metadata.isFromCache,
            hasPendingWrites: snapshot.metadata.hasPendingWrites,
            isReadable: readable,
          );
        })
        .handleError((Object error) => throw remoteFailure(error));
  }

  @override
  Stream<List<EntryEvent>> watchSince(String ledgerId, ServerTime since) =>
      _paths
          .events(ledgerId)
          .where(
            'updated_at',
            isGreaterThanOrEqualTo: Timestamp(since.seconds, since.nanoseconds),
          )
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) => !snapshot.metadata.isFromCache)
          .map((snapshot) {
            final events = <EntryEvent>[];
            for (final doc in snapshot.docs) {
              if (doc.metadata.hasPendingWrites) continue;
              try {
                events.add(decodeEvent(doc.id, doc.data()));
              } on HistoryException {
                // Opening the book says what is wrong with it.
              }
            }
            return events;
          })
          .handleError((Object error) => throw remoteFailure(error));

  @override
  Future<void> send(String ledgerId, EntryEvent event) async {
    try {
      await _event(ledgerId, event.opId).set(encodeEvent(event));
    } on Object catch (error) {
      throw remoteFailure(error);
    }
  }

  @override
  Future<EntryEvent?> fetch(String ledgerId, String opId) async {
    try {
      final doc = await _event(
        ledgerId,
        opId,
      ).get(serverRead).timeout(onlineTimeout);
      return doc.exists ? decodeEvent(opId, doc.data()) : null;
    } on HistoryException {
      rethrow;
    } on Object catch (error) {
      throw remoteFailure(error);
    }
  }

  @override
  Future<void> settleEarlierWrites() async {
    try {
      await _paths.db.waitForPendingWrites();
    } on Object catch (error) {
      throw remoteFailure(error);
    }
  }
}
