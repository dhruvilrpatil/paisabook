import 'package:meta/meta.dart';

import 'entry_event.dart';
import 'money.dart';

/// The events of an entry do not fit together, so no amount may be shown.
class HistoryException implements Exception {
  const HistoryException();

  @override
  String toString() => 'HistoryException';
}

/// The current state of one entry.
@immutable
class EntryState {
  const EntryState({
    required this.entryId,
    required this.values,
    required this.createdBy,
    required this.winners,
    required this.latestBaseId,
    required this.deletedBy,
    required this.pendingCount,
  });

  final String entryId;

  /// Always complete.
  final EntryPatch values;
  final String createdBy;

  /// The event that set each field. An entry may have no place.
  final Map<EntryField, String> winners;

  /// What the next edit or delete should be based on.
  final String latestBaseId;

  /// The deleting event, if any.
  final String? deletedBy;
  final int pendingCount;

  bool get isDeleted => deletedBy != null;
}

int compareConfirmed(EntryEvent a, EntryEvent b) {
  final byTime = a.updatedAt!.compareTo(b.updatedAt!);
  return byTime != 0 ? byTime : a.opId.compareTo(b.opId);
}

/// Merges the events of one entry.
///
/// Confirmed edits apply in server order, whatever order they arrive in. Then
/// [pending] changes from this device apply in the order they were made. Any
/// delete hides the entry. Returns null if there is nothing to show.
EntryState? reduceEntry(
  Iterable<EntryEvent> confirmed, [
  Iterable<EntryEvent> pending = const [],
]) {
  final accepted = <String, EntryEvent>{
    for (final event in confirmed) event.opId: event,
  };
  final waiting = <String, EntryEvent>{
    for (final event in pending)
      if (!accepted.containsKey(event.opId)) event.opId: event,
  };
  final all = {...accepted, ...waiting};
  if (all.isEmpty) return null;

  final roots = all.values.where((e) => e.kind == EventKind.create).toList();
  if (roots.length != 1) throw const HistoryException();
  final root = roots.single;
  if (!root.isValid) throw const HistoryException();
  // A confirmed change to an entry the server has never confirmed.
  if (!root.isConfirmed && accepted.isNotEmpty) throw const HistoryException();
  for (final event in all.values) {
    if (identical(event, root)) continue;
    final base = (event.isConfirmed ? accepted : all)[event.baseId];
    if (!event.isValid ||
        event.entryId != root.entryId ||
        event.createdBy != root.createdBy ||
        base == null ||
        base.kind == EventKind.delete) {
      throw const HistoryException();
    }
  }

  final edits = [
    ...accepted.values.where((e) => e.kind == EventKind.edit).toList()
      ..sort(compareConfirmed),
    ...waiting.values.where((e) => e.kind == EventKind.edit),
  ];
  var values = root.patch;
  final winners = {for (final field in root.patch.fields) field: root.opId};
  for (final edit in edits) {
    final patch = edit.patch;
    values = EntryPatch(
      money: patch.money ?? values.money,
      category: patch.category ?? values.category,
      paymentMode: patch.paymentMode ?? values.paymentMode,
      note: patch.note ?? values.note,
      occurredAtMicros: patch.occurredAtMicros ?? values.occurredAtMicros,
      place: patch.place ?? values.place,
    );
    for (final field in patch.fields) {
      winners[field] = edit.opId;
    }
  }

  final deletes =
      accepted.values.where((e) => e.kind == EventKind.delete).toList()
        ..sort(compareConfirmed);
  return EntryState(
    entryId: root.entryId,
    values: values,
    createdBy: root.createdBy,
    winners: winners,
    latestBaseId: edits.isEmpty ? root.opId : edits.last.opId,
    deletedBy:
        deletes.lastOrNull?.opId ??
        waiting.values
            .where((e) => e.kind == EventKind.delete)
            .lastOrNull
            ?.opId,
    pendingCount: waiting.length,
  );
}

/// What an entry adds to its book. Nothing, once it is missing or deleted.
Totals contribution(EntryState? entry) => entry == null || entry.isDeleted
    ? Totals.zero
    : Totals.of(entry.values.money!);

/// Recalculates a whole book from its events.
({Map<String, EntryState> entries, Totals totals}) replay(
  Iterable<EntryEvent> confirmed, [
  Iterable<EntryEvent> pending = const [],
]) {
  final accepted = <String, List<EntryEvent>>{};
  final waiting = <String, List<EntryEvent>>{};
  for (final event in confirmed) {
    (accepted[event.entryId] ??= []).add(event);
  }
  for (final event in pending) {
    (waiting[event.entryId] ??= []).add(event);
  }
  final entries = <String, EntryState>{};
  var totals = Totals.zero;
  for (final id in {...accepted.keys, ...waiting.keys}) {
    final state = reduceEntry(
      accepted[id] ?? const [],
      waiting[id] ?? const [],
    );
    if (state == null) continue;
    entries[id] = state;
    totals += contribution(state);
  }
  return (entries: entries, totals: totals);
}

/// One line in an entry's history.
@immutable
class HistoryLine {
  const HistoryLine({
    required this.event,
    required this.inEffect,
    required this.replaced,
    required this.competed,
    required this.hiddenByDelete,
  });

  final EntryEvent event;

  /// Fields whose current value came from this event.
  final Set<EntryField> inEffect;

  /// Fields this event set that another event has since replaced.
  final Set<EntryField> replaced;

  /// Someone else changed the same version at the same time.
  final bool competed;

  /// An edit made without knowing the entry had been deleted.
  final bool hiddenByDelete;
}

/// Every event of an entry, oldest first, with nothing left out.
List<HistoryLine> buildHistory(
  Iterable<EntryEvent> confirmed, [
  Iterable<EntryEvent> pending = const [],
]) {
  final state = reduceEntry(confirmed, pending);
  if (state == null) return const [];
  final accepted = {for (final e in confirmed) e.opId: e};
  final ordered = [
    ...accepted.values.toList()..sort(compareConfirmed),
    ...pending.where((e) => !accepted.containsKey(e.opId)),
  ];
  // A root can never come after its own edits, even if times are equal.
  final root = ordered.firstWhere((e) => e.kind == EventKind.create);
  ordered
    ..remove(root)
    ..insert(0, root);

  final byId = {for (final e in ordered) e.opId: e};
  final editsPerBase = <String, int>{};
  for (final e in ordered) {
    if (e.kind == EventKind.edit) {
      editsPerBase[e.baseId] = (editsPerBase[e.baseId] ?? 0) + 1;
    }
  }
  final seenByDelete = <String>{};
  if (state.deletedBy case final deleteId?) {
    var id = byId[deleteId]!.baseId;
    while (id.isNotEmpty && seenByDelete.add(id)) {
      id = byId[id]?.baseId ?? '';
    }
  }
  return [
    for (final event in ordered)
      HistoryLine(
        event: event,
        inEffect: {
          for (final field in event.patch.fields)
            if (state.winners[field] == event.opId) field,
        },
        replaced: {
          for (final field in event.patch.fields)
            if (state.winners[field] != event.opId) field,
        },
        competed:
            event.kind == EventKind.edit && editsPerBase[event.baseId]! > 1,
        hiddenByDelete:
            state.isDeleted &&
            event.kind == EventKind.edit &&
            !seenByDelete.contains(event.opId),
      ),
  ];
}
