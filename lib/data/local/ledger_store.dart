import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:meta/meta.dart';

import '../../domain/book.dart';
import '../../domain/book_settings.dart';
import '../../domain/category.dart';
import '../../domain/entry_event.dart';
import '../../domain/money.dart';
import '../../domain/pending_change.dart';
import '../../domain/place.dart';
import '../../domain/reducer.dart';
import 'app_database.dart';

/// An entry as listed in a book, with this device's unsent changes applied.
@immutable
class EntryItem {
  const EntryItem({
    required this.entryId,
    required this.values,
    required this.latestBaseId,
    required this.deleted,
    required this.pendingCount,
  });

  final String entryId;
  final EntryPatch values;
  final String latestBaseId;
  final bool deleted;
  final int pendingCount;
}

/// What a book adds up to, with and without unsent changes.
@immutable
class BookSums {
  const BookSums({required this.confirmed, required this.provisional});

  final Totals confirmed;
  final Totals provisional;
}

/// How complete and fresh a book's copy on this device is.
@immutable
class ReplicaState {
  const ReplicaState({
    required this.downloaded,
    required this.needsRepair,
    required this.lastSync,
  });

  final bool downloaded;
  final bool needsRepair;
  final DateTime? lastSync;
}

@immutable
class EntryDetail {
  const EntryDetail({required this.state, required this.history});

  final EntryState state;
  final List<HistoryLine> history;
}

/// Entries, totals and unsent changes in one account's encrypted database.
///
/// Every change to events or the outbox updates the affected entries and the
/// totals in the same transaction, so they can never disagree.
class LedgerStore {
  LedgerStore(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  /// Above this many changed entries, recalculating the whole book is cheaper.
  static const _rebuildThreshold = 200;

  /// No change is ever told to wait longer than this. A longer wait means the
  /// clock was set back, so it is ignored.
  static const longestRetry = Duration(hours: 1);

  static final List<String> _live = [
    for (final state in OutboxState.values)
      if (state.isLive) state.stored,
  ];

  // ------------------------------------------------------------- Reading

  Stream<List<EntryItem>> watchEntries(String ledgerId) =>
      (_db.select(_db.entryViews)
            ..where((e) => e.ledgerId.equals(ledgerId))
            ..orderBy([
              (e) => OrderingTerm.desc(e.occurredAtMicros),
              (e) => OrderingTerm.asc(e.entryId),
            ]))
          .watch()
          .map((rows) => [for (final row in rows) _item(row)]);

  static EntryItem _item(EntryViewRow row) => EntryItem(
    entryId: row.entryId,
    values: EntryPatch(
      money: Money(Direction.values.byName(row.direction), row.amountMinor),
      category: row.category,
      paymentMode: PaymentMode.values.byName(row.paymentMode),
      note: row.note,
      occurredAtMicros: row.occurredAtMicros,
      place: switch ((row.placeLatE6, row.placeLngE6, row.placeAccuracyM)) {
        (final lat?, final lng?, final accuracy?) => Place(
          latE6: lat,
          lngE6: lng,
          accuracyM: accuracy,
        ),
        _ => null,
      },
    ),
    latestBaseId: row.latestBaseId,
    deleted: row.deleted,
    pendingCount: row.pendingCount,
  );

  /// Null until the whole book has been downloaded, and while its history does
  /// not fit together. A missing total is never shown as zero.
  Stream<BookSums?> watchSums(String ledgerId) {
    final query = _db.select(_db.bookTotals).join([
      innerJoin(
        _db.books,
        _db.books.ledgerId.equalsExp(_db.bookTotals.ledgerId),
      ),
    ])..where(_db.bookTotals.ledgerId.equals(ledgerId) & _complete);
    return query.watchSingleOrNull().map(
      (row) => row == null ? null : _sums(row.readTable(_db.bookTotals)),
    );
  }

  /// The sums of every book that has been downloaded and checked, by its ID.
  Stream<Map<String, BookSums>> watchAllSums() {
    final query = _db.select(_db.bookTotals).join([
      innerJoin(
        _db.books,
        _db.books.ledgerId.equalsExp(_db.bookTotals.ledgerId),
      ),
    ])..where(_complete);
    return query.watch().map(
      (rows) => {
        for (final row in rows.map((row) => row.readTable(_db.bookTotals)))
          row.ledgerId: _sums(row),
      },
    );
  }

  /// Totals of any other book would be wrong or out of date without saying so.
  Expression<bool> get _complete =>
      _db.books.downloadComplete.equals(true) &
      _db.books.needsRepair.equals(false);

  static BookSums _sums(BookTotalRow row) => BookSums(
    confirmed: Totals(
      BigInt.parse(row.confirmedIncome),
      BigInt.parse(row.confirmedExpense),
    ),
    provisional: Totals(
      BigInt.parse(row.provisionalIncome),
      BigInt.parse(row.provisionalExpense),
    ),
  );

  Stream<ReplicaState> watchReplica(String ledgerId) =>
      (_db.select(
        _db.books,
      )..where((b) => b.ledgerId.equals(ledgerId))).watchSingleOrNull().map(
        (row) => ReplicaState(
          downloaded: row?.downloadComplete ?? false,
          needsRepair: row?.needsRepair ?? false,
          lastSync: switch (row?.lastServerSyncMicros) {
            final micros? => DateTime.fromMicrosecondsSinceEpoch(micros),
            null => null,
          },
        ),
      );

  Stream<List<PendingChange>> watchPending() =>
      (_db.select(_db.outbox)..orderBy([(o) => OrderingTerm.asc(o.sequence)]))
          .watch()
          .map((rows) => [for (final row in rows) _change(row)]);

  Stream<EntryDetail?> watchEntry(String ledgerId, String entryId) =>
      // Runs again whenever either table changes.
      _db
          .customSelect('SELECT 1', readsFrom: {_db.acceptedEvents, _db.outbox})
          .watch()
          .asyncMap(
            (_) => _db.transaction(() async {
              final (confirmed, pending) = await _eventsOf(ledgerId, entryId);
              final state = reduceEntry(confirmed, pending);
              return state == null
                  ? null
                  : EntryDetail(
                      state: state,
                      history: buildHistory(confirmed, pending),
                    );
            }),
          );

  /// Changes the server has not accepted, for the sign-out warning.
  Future<int> countUnsent() async {
    final count = _db.outbox.sequence.count();
    final row = await (_db.selectOnly(
      _db.outbox,
    )..addColumns([count])).getSingle();
    return row.read(count) ?? 0;
  }

  static PendingChange _change(OutboxRow row) => PendingChange(
    sequence: row.sequence,
    ledgerId: row.ledgerId,
    event: EntryEvent.fromPayload(row.opId, row.payload),
    state: OutboxState.parse(row.state),
    attempts: row.attempts,
    reason: OutboxReason.values
        .where((reason) => reason.name == row.errorClass)
        .firstOrNull,
  );

  static EntryEvent _event(AcceptedEventRow row) => EntryEvent.fromPayload(
    row.opId,
    row.payload,
    ServerTime(row.updatedAtSeconds, row.updatedAtNanos),
  );

  // ------------------------------------------------------------- Saving

  /// Saves one user action. When this returns, the change is on disk and is
  /// part of the totals. Saving the same operation twice changes nothing.
  Future<void> save(String ledgerId, EntryEvent event) async {
    try {
      await _db.transaction(() async {
        final book = await _book(ledgerId);
        if (book == null || !book.active || book.role == 'viewer') {
          throw const SaveFailure(SaveProblem.readOnly);
        }
        if (book.archived) throw const SaveFailure(SaveProblem.archived);
        if (!book.downloadComplete) {
          throw const SaveFailure(SaveProblem.notDownloaded);
        }
        if (book.needsRepair) throw const SaveFailure(SaveProblem.needsRepair);
        if (!event.isValid || !event.patch.isValidInput || event.isConfirmed) {
          throw const SaveFailure(SaveProblem.invalid);
        }
        if (await _isKnown(ledgerId, event)) return;
        final (confirmed, pending) = await _eventsOf(ledgerId, event.entryId);
        if (reduceEntry(confirmed, pending)?.isDeleted ?? false) {
          throw const SaveFailure(SaveProblem.alreadyDeleted);
        }
        await _reproject(ledgerId, {event.entryId}, () async {
          await _db
              .into(_db.outbox)
              .insert(
                OutboxCompanion.insert(
                  ledgerId: ledgerId,
                  opId: event.opId,
                  entryId: event.entryId,
                  originalUid: event.updatedBy,
                  baseId: event.baseId,
                  kind: event.kind.name,
                  payload: event.payload,
                  state: OutboxState.queued.stored,
                ),
              );
        });
      });
    } on SaveFailure {
      rethrow;
    } on HistoryException {
      throw const SaveFailure(SaveProblem.invalid);
    } on Object {
      throw const SaveFailure(SaveProblem.storage);
    }
  }

  Future<bool> _isKnown(String ledgerId, EntryEvent event) async {
    final waiting =
        await (_db.select(_db.outbox)..where(
              (o) => o.ledgerId.equals(ledgerId) & o.opId.equals(event.opId),
            ))
            .getSingleOrNull();
    final accepted =
        await (_db.select(_db.acceptedEvents)..where(
              (e) => e.ledgerId.equals(ledgerId) & e.opId.equals(event.opId),
            ))
            .getSingleOrNull();
    final payload = waiting?.payload ?? accepted?.payload;
    if (payload == null) return false;
    if (payload != event.payload) throw const SaveFailure(SaveProblem.invalid);
    return true;
  }

  Future<BookRow?> _book(String ledgerId) => (_db.select(
    _db.books,
  )..where((b) => b.ledgerId.equals(ledgerId))).getSingleOrNull();

  // ------------------------------------------------------------- Categories

  Stream<List<Category>> watchCategories(String ledgerId) =>
      (_db.select(_db.savedCategories)
            ..where((c) => c.ledgerId.equals(ledgerId))
            ..orderBy([(c) => OrderingTerm.asc(c.key)]))
          .watch()
          .map((rows) => [for (final row in rows) _category(row)]);

  static Category _category(SavedCategoryRow row) => Category(
    row.name,
    tone: row.tone,
    upper: row.upper,
    sign: row.sign,
    limitMinor: row.limitMinor,
    hidden: row.hidden,
  );

  /// The keys of the categories as somebody arranged them, or nothing.
  Stream<List<String>> watchCategoryOrder(String ledgerId) =>
      (_db.selectOnly(_db.books)
            ..addColumns([_db.books.categoryOrder])
            ..where(_db.books.ledgerId.equals(ledgerId)))
          .watchSingleOrNull()
          .map((row) => row?.read(_db.books.categoryOrder))
          .distinct()
          .map(_order);

  static List<String> _order(String? text) => text == null
      ? const []
      : (jsonDecode(text) as List<dynamic>).cast<String>();

  /// Keeps how this person arranged the categories of a book.
  Future<void> saveCategoryOrder(String ledgerId, List<String> keys) async {
    try {
      final changed =
          await (_db.update(_db.books)..where(
                (b) => b.ledgerId.equals(ledgerId) & b.active.equals(true),
              ))
              .write(BooksCompanion(categoryOrder: Value(jsonEncode(keys))));
      if (changed == 0) throw const SaveFailure(SaveProblem.readOnly);
    } on SaveFailure {
      rethrow;
    } on Object {
      throw const SaveFailure(SaveProblem.storage);
    }
  }

  /// Adds categories of this person to a book or replaces what they were, and
  /// forgets [gone]. All of it or nothing. Entries never change.
  Future<void> saveCategories(
    String ledgerId, {
    Iterable<Category> keep = const [],
    Iterable<Category> gone = const [],
  }) async {
    if (keep.any((each) => !each.isValid)) {
      throw const SaveFailure(SaveProblem.invalid);
    }
    try {
      await _db.transaction(() async {
        final book = await _book(ledgerId);
        if (book == null || !book.active) {
          throw const SaveFailure(SaveProblem.readOnly);
        }
        for (final each in keep) {
          await _db
              .into(_db.savedCategories)
              .insertOnConflictUpdate(_categoryRow(ledgerId, each));
        }
        await (_db.delete(_db.savedCategories)..where(
              (c) =>
                  c.ledgerId.equals(ledgerId) &
                  c.key.isIn([for (final each in gone) each.key]),
            ))
            .go();
      });
    } on SaveFailure {
      rethrow;
    } on Object {
      throw const SaveFailure(SaveProblem.storage);
    }
  }

  /// What this person arranged in a book, as it is on this device.
  Stream<BookSettings> watchSettings(String ledgerId) =>
      // Runs again whenever either table changes.
      _db
          .customSelect('SELECT 1', readsFrom: {_db.savedCategories, _db.books})
          .watch()
          // Both as they were at the same moment.
          .asyncMap((_) => _db.transaction(() => _settings(ledgerId)))
          .distinct();

  Future<BookSettings> _settings(String ledgerId) async {
    final rows = await (_db.select(
      _db.savedCategories,
    )..where((c) => c.ledgerId.equals(ledgerId))).get();
    return BookSettings(
      categories: rows.map(_category),
      order: _order((await _book(ledgerId))?.categoryOrder),
    );
  }

  /// Takes over [theirs], which is what the server has for this person, together with what was
  /// changed here since the last time. Returns what has to be sent to the server, or null.
  Future<BookSettings?> mergeSettings(String ledgerId, BookSettings theirs) =>
      _db.transaction(() async {
        final book = await _book(ledgerId);
        if (book == null || !book.active) return null;
        final mine = await _settings(ledgerId);
        final known = _knownSettings(book.settingsBase);
        final merged = BookSettings.merge(
          base: theirs.commonWith(known),
          mine: mine,
          theirs: theirs,
        );
        // What was sent before may still arrive, for as long as the server has nothing newer.
        final sent = known.firstOrNull?.text == theirs.text
            ? known.skip(max(1, known.length - _maxSent)).toList()
            : const <BookSettings>[];
        final unsent = merged == theirs
            ? null
            // The same once more keeps its name.
            : sent.where((each) => each == merged).firstOrNull ??
                  merged.savedOver(theirs, name: newRandomId().substring(20));
        final base = jsonEncode(
          {
            theirs.text,
            for (final each in sent) each.text,
            ?unsent?.text,
          }.toList(),
        );
        if (merged != mine) {
          await (_db.delete(
            _db.savedCategories,
          )..where((c) => c.ledgerId.equals(ledgerId))).go();
          for (final each in merged.categories.values) {
            await _db
                .into(_db.savedCategories)
                .insert(_categoryRow(ledgerId, each));
          }
        }
        if (merged != mine || book.settingsBase != base) {
          await _updateBook(
            ledgerId,
            BooksCompanion(
              categoryOrder: Value(
                merged.order.isEmpty ? null : jsonEncode(merged.order),
              ),
              settingsBase: Value(base),
            ),
          );
        }
        return unsent;
      });

  static const _maxSent = 10;

  /// What the server had when this device last compared, followed by what was sent since.
  static List<BookSettings> _knownSettings(String? base) => [
    if (base != null)
      for (final text in jsonDecode(base) as List<dynamic>)
        ?BookSettings.tryParse(text as String),
  ];

  // A row object would leave out what is null, and so keep the value that was there before.
  static SavedCategoriesCompanion _categoryRow(
    String ledgerId,
    Category each,
  ) => SavedCategoriesCompanion(
    ledgerId: Value(ledgerId),
    key: Value(each.key),
    name: Value(each.name),
    upper: Value(each.upper),
    sign: Value(each.sign),
    tone: Value(each.tone),
    limitMinor: Value(each.limitMinor),
    hidden: Value(each.hidden),
  );

  // ------------------------------------------------------------- From the server

  /// Stores a complete, server-confirmed copy of a book's history.
  ///
  /// [present] lists every event the server has, including any this device has
  /// only just sent. Returns false, and withholds the totals, if the history is
  /// incomplete or does not fit together. Nothing already stored is lost.
  ///
  /// While a write of this device has no answer yet, the library hides the
  /// server's copy of it. A gap then proves nothing, so [conclusive] is false
  /// and the last checked version simply stays.
  Future<bool> applySnapshot(
    String ledgerId,
    List<EntryEvent> confirmed, {
    Set<String>? present,
    bool conclusive = true,
  }) async {
    try {
      await _db.transaction(() async {
        final book = await _book(ledgerId);
        // Access ended while this was on its way.
        if (book == null || !book.active) return;
        final known = {
          for (final row in await (_db.select(
            _db.acceptedEvents,
          )..where((e) => e.ledgerId.equals(ledgerId))).get())
            row.opId: row,
        };
        final ids = present ?? {for (final event in confirmed) event.opId};
        if (!ids.containsAll(known.keys)) throw const HistoryException();
        final fresh = <EntryEvent>[];
        for (final event in confirmed) {
          final before = known[event.opId];
          if (before == null) {
            fresh.add(event);
          } else if (before.payload != event.payload ||
              _event(before).updatedAt != event.updatedAt) {
            throw const HistoryException();
          }
        }
        await _accept(
          ledgerId,
          fresh,
          rebuild: !book.downloadComplete || book.needsRepair,
        );
        await _updateBook(
          ledgerId,
          BooksCompanion(
            downloadComplete: const Value(true),
            needsRepair: const Value(false),
            lastServerSyncMicros: Value(_now().microsecondsSinceEpoch),
          ),
        );
      });
      return true;
    } on HistoryException {
      if (conclusive) await markNeedsRepair(ledgerId);
      return false;
    }
  }

  /// Stores one event that was confirmed on its own.
  Future<void> acceptOne(String ledgerId, EntryEvent event) async {
    try {
      await _db.transaction(() async {
        final book = await _book(ledgerId);
        if (book == null || !book.active) return;
        final existing =
            await (_db.select(_db.acceptedEvents)..where(
                  (e) =>
                      e.ledgerId.equals(ledgerId) & e.opId.equals(event.opId),
                ))
                .getSingleOrNull();
        await _accept(ledgerId, existing == null ? [event] : const []);
      });
    } on HistoryException {
      await markNeedsRepair(ledgerId);
    }
  }

  /// When the server confirmed the newest event of a book that is complete on this device.
  /// Null when it is not.
  Future<ServerTime?> newestTime(String ledgerId) async {
    final book = await _book(ledgerId);
    if (book == null || !book.downloadComplete || book.needsRepair) return null;
    final row =
        await (_db.select(_db.acceptedEvents)
              ..where((e) => e.ledgerId.equals(ledgerId))
              ..orderBy([
                (e) => OrderingTerm.desc(e.updatedAtSeconds),
                (e) => OrderingTerm.desc(e.updatedAtNanos),
              ])
              ..limit(1))
            .getSingleOrNull();
    return row == null
        ? const ServerTime(0, 0)
        : ServerTime(row.updatedAtSeconds, row.updatedAtNanos);
  }

  /// Adds what came in while a book was closed. It is only a part of the history, so what
  /// does not fit proves nothing and is left for the next time the book is opened.
  Future<void> acceptNewer(String ledgerId, List<EntryEvent> events) async {
    try {
      await _db.transaction(() async {
        final book = await _book(ledgerId);
        if (book == null ||
            !book.active ||
            !book.downloadComplete ||
            book.needsRepair) {
          return;
        }
        final known = {
          for (final row
              in await (_db.select(_db.acceptedEvents)..where(
                    (e) =>
                        e.ledgerId.equals(ledgerId) &
                        e.opId.isIn([for (final each in events) each.opId]),
                  ))
                  .get())
            row.opId,
        };
        await _accept(ledgerId, [
          for (final event in events)
            if (!known.contains(event.opId)) event,
        ]);
      });
    } on HistoryException {
      return;
    }
  }

  Future<void> markNeedsRepair(String ledgerId) =>
      _updateBook(ledgerId, const BooksCompanion(needsRepair: Value(true)));

  Future<void> _updateBook(String ledgerId, BooksCompanion values) =>
      (_db.update(
        _db.books,
      )..where((b) => b.ledgerId.equals(ledgerId))).write(values);

  Future<void> _accept(
    String ledgerId,
    List<EntryEvent> fresh, {
    bool rebuild = false,
  }) async {
    Future<void> store() async {
      final waiting = {
        for (final row in await (_db.select(
          _db.outbox,
        )..where((o) => o.ledgerId.equals(ledgerId))).get())
          row.opId: row,
      };
      await _db.batch((batch) {
        for (final event in fresh) {
          batch.insert(
            _db.acceptedEvents,
            AcceptedEventsCompanion.insert(
              ledgerId: ledgerId,
              opId: event.opId,
              entryId: event.entryId,
              payload: event.payload,
              updatedAtSeconds: event.updatedAt!.seconds,
              updatedAtNanos: event.updatedAt!.nanoseconds,
            ),
          );
        }
      });
      for (final event in fresh) {
        final row = waiting[event.opId];
        if (row == null) continue;
        if (row.payload == event.payload) {
          await (_db.delete(
            _db.outbox,
          )..where((o) => o.sequence.equals(row.sequence))).go();
        } else {
          // The same ID holds something else. Never overwrite either one.
          await _setAside(row, OutboxState.rejected, OutboxReason.mismatch);
        }
      }
    }

    if (rebuild || fresh.length > _rebuildThreshold) {
      await store();
      await _rebuild(ledgerId);
    } else if (fresh.isNotEmpty) {
      await _reproject(ledgerId, {for (final e in fresh) e.entryId}, store);
    }
  }

  /// Removes a book's shared data after access has ended. The user's own unsent
  /// changes are kept, but are neither shown in the book nor sent.
  Future<void> seal(String ledgerId) => _db.transaction(() async {
    await (_db.delete(
      _db.acceptedEvents,
    )..where((e) => e.ledgerId.equals(ledgerId))).go();
    await (_db.delete(
      _db.entryViews,
    )..where((e) => e.ledgerId.equals(ledgerId))).go();
    await (_db.delete(
      _db.bookTotals,
    )..where((t) => t.ledgerId.equals(ledgerId))).go();
    await (_db.delete(
      _db.savedCategories,
    )..where((c) => c.ledgerId.equals(ledgerId))).go();
    await _updateBook(
      ledgerId,
      const BooksCompanion(
        downloadComplete: Value(false),
        needsRepair: Value(false),
        lastServerSyncMicros: Value(null),
        scene: Value(null),
        photo: Value(null),
        categoryOrder: Value(null),
        settingsBase: Value(null),
      ),
    );
    await (_db.update(
      _db.outbox,
    )..where((o) => o.ledgerId.equals(ledgerId) & o.state.isIn(_live))).write(
      OutboxCompanion(
        state: Value(OutboxState.blocked.stored),
        errorClass: Value(OutboxReason.access.name),
      ),
    );
  });

  /// A book that is not there for this user any more: its owner erased it, or they left it.
  /// Only their own unsent changes stay, until they have seen them.
  Future<void> forget(String ledgerId) => _db.transaction(() async {
    await seal(ledgerId);
    await (_db.delete(
      _db.books,
    )..where((b) => b.ledgerId.equals(ledgerId))).go();
  });

  // ------------------------------------------------------------- Outbox

  /// Changes that may be sent now: the oldest one of each entry, and only once
  /// the version it builds on is confirmed.
  Future<List<PendingChange>> sendable({
    int limit = 4,
  }) => _db.transaction(() async {
    final rows =
        await (_db.select(_db.outbox)
              ..where((o) => o.state.isIn(_live))
              ..orderBy([(o) => OrderingTerm.asc(o.sequence)]))
            .get();
    // Asked once for all, not once for each of what may be hundreds of changes.
    final based = {
      for (final row in rows)
        if (row.kind != EventKind.create.name) row.baseId,
    };
    final confirmed = <(String, String)>{
      if (based.isNotEmpty)
        for (final row
            in await (_db.selectOnly(_db.acceptedEvents)
                  ..addColumns([
                    _db.acceptedEvents.ledgerId,
                    _db.acceptedEvents.opId,
                  ])
                  ..where(_db.acceptedEvents.opId.isIn(based)))
                .get())
          (
            row.read(_db.acceptedEvents.ledgerId)!,
            row.read(_db.acceptedEvents.opId)!,
          ),
    };
    final now = _now().microsecondsSinceEpoch;
    final result = <PendingChange>[];
    final started = <(String, String)>{};
    for (final row in rows) {
      if (!started.add((row.ledgerId, row.entryId))) continue;
      if (row.state == OutboxState.submitted.stored) continue;
      final wait = (row.nextRetryMicros ?? 0) - now;
      if (wait > 0 && wait <= longestRetry.inMicroseconds) continue;
      if (row.kind != EventKind.create.name &&
          !confirmed.contains((row.ledgerId, row.baseId))) {
        continue;
      }
      result.add(_change(row));
      if (result.length == limit) break;
    }
    return result;
  });

  Future<List<PendingChange>> submitted() async => [
    for (final row
        in await (_db.select(_db.outbox)
              ..where((o) => o.state.equals(OutboxState.submitted.stored))
              ..orderBy([(o) => OrderingTerm.asc(o.sequence)]))
            .get())
      _change(row),
  ];

  /// When the next waiting change is due, if any.
  Future<DateTime?> nextRetry() async {
    final due = _db.outbox.nextRetryMicros.min();
    final row =
        await (_db.selectOnly(_db.outbox)
              ..addColumns([due])
              ..where(_db.outbox.state.equals(OutboxState.retryWait.stored)))
            .getSingle();
    return switch (row.read(due)) {
      final micros? => DateTime.fromMicrosecondsSinceEpoch(micros),
      null => null,
    };
  }

  /// Whether a change leaves the outbox within [limit]. It does so by itself
  /// when an open book's own listener delivers the confirmation.
  Future<bool> settledWithin(int sequence, Duration limit) =>
      (_db.select(_db.outbox)..where((o) => o.sequence.equals(sequence)))
          .watchSingleOrNull()
          .timeout(limit, onTimeout: (sink) => sink.close())
          .any((row) => row == null);

  Future<bool> isDownloaded(String ledgerId) async =>
      (await _book(ledgerId))?.downloadComplete ?? false;

  Future<PendingChange?> find(int sequence) async =>
      switch (await _row(sequence)) {
        final row? => _change(row),
        null => null,
      };

  Future<OutboxRow?> _row(int sequence) => (_db.select(
    _db.outbox,
  )..where((o) => o.sequence.equals(sequence))).getSingleOrNull();

  Future<void> _writeRow(int sequence, OutboxCompanion values) => (_db.update(
    _db.outbox,
  )..where((o) => o.sequence.equals(sequence))).write(values);

  /// Recorded before anything is sent, so a crash can never hide an attempt.
  /// Returns false if the change is no longer waiting to be sent.
  Future<bool> markSubmitted(int sequence) => _db.transaction(() async {
    final row = await _row(sequence);
    if (row == null ||
        !OutboxState.parse(row.state).isLive ||
        row.state == OutboxState.submitted.stored) {
      return false;
    }
    await _writeRow(
      sequence,
      OutboxCompanion(
        state: Value(OutboxState.submitted.stored),
        attempts: Value(row.attempts + 1),
        nextRetryMicros: const Value(null),
      ),
    );
    return true;
  });

  Future<void> retryLater(int sequence, Duration delay, OutboxReason reason) =>
      _db.transaction(() async {
        final row = await _row(sequence);
        if (row == null || !OutboxState.parse(row.state).isLive) return;
        await _writeRow(
          sequence,
          OutboxCompanion(
            state: Value(OutboxState.retryWait.stored),
            nextRetryMicros: Value(_now().add(delay).microsecondsSinceEpoch),
            errorClass: Value(reason.name),
          ),
        );
      });

  /// Lets waiting changes go now, after a sign that the connection is back.
  Future<void> retryNow() =>
      (_db.update(_db.outbox)..where(
            (o) =>
                o.state.equals(OutboxState.retryWait.stored) &
                o.errorClass.equals(OutboxReason.quota.name).not(),
          ))
          .write(const OutboxCompanion(nextRetryMicros: Value(0)));

  /// Takes a refused or blocked change, and everything built on it, out of the
  /// totals. What the user typed is kept.
  Future<void> setAside(int sequence, OutboxState state, OutboxReason reason) =>
      _db.transaction(() async {
        final row = await _row(sequence);
        if (row == null || !OutboxState.parse(row.state).isLive) return;
        await _reproject(row.ledgerId, {
          row.entryId,
        }, () => _setAside(row, state, reason));
      });

  Future<void> _setAside(
    OutboxRow row,
    OutboxState state,
    OutboxReason reason,
  ) async {
    await _writeRow(
      row.sequence,
      OutboxCompanion(
        state: Value(state.stored),
        errorClass: Value(reason.name),
        nextRetryMicros: const Value(null),
      ),
    );
    for (final child in await _dependents(row)) {
      await _writeRow(
        child.sequence,
        OutboxCompanion(
          state: Value(OutboxState.blocked.stored),
          errorClass: Value(OutboxReason.dependsOnOther.name),
          nextRetryMicros: const Value(null),
        ),
      );
    }
  }

  /// Unsent changes built, directly or not, on [row].
  Future<List<OutboxRow>> _dependents(OutboxRow row) async {
    final later =
        await (_db.select(_db.outbox)
              ..where(
                (o) =>
                    o.ledgerId.equals(row.ledgerId) &
                    o.entryId.equals(row.entryId) &
                    o.sequence.isBiggerThanValue(row.sequence) &
                    o.state.isIn(_live),
              )
              ..orderBy([(o) => OrderingTerm.asc(o.sequence)]))
            .get();
    final affected = {row.opId};
    return [
      for (final other in later)
        if (affected.contains(other.baseId) && affected.add(other.opId)) other,
    ];
  }

  /// Sends blocked changes again under their original IDs, because the user
  /// asked. Those that [sequence] builds on, and those built on it, go with it:
  /// none of them makes sense alone.
  Future<void> resume(int sequence) async {
    try {
      await _db.transaction(() async {
        final row = await _row(sequence);
        if (row == null || row.state != OutboxState.blocked.stored) return;
        final book = await _book(row.ledgerId);
        if (book == null || !book.active || book.role == 'viewer') {
          throw const SaveFailure(SaveProblem.readOnly);
        }
        if (book.archived) throw const SaveFailure(SaveProblem.archived);
        if (!book.downloadComplete) {
          throw const SaveFailure(SaveProblem.notDownloaded);
        }
        final blocked =
            await (_db.select(_db.outbox)
                  ..where(
                    (o) =>
                        o.ledgerId.equals(row.ledgerId) &
                        o.entryId.equals(row.entryId) &
                        o.state.equals(OutboxState.blocked.stored),
                  )
                  ..orderBy([(o) => OrderingTerm.asc(o.sequence)]))
                .get();
        final byOperation = {for (final other in blocked) other.opId: other};
        final chosen = {row.opId};
        var base = row.baseId;
        while (byOperation[base] != null && chosen.add(base)) {
          base = byOperation[base]!.baseId;
        }
        for (final other in blocked) {
          if (chosen.contains(other.baseId)) chosen.add(other.opId);
        }
        await _reproject(row.ledgerId, {row.entryId}, () async {
          for (final other in blocked) {
            if (!chosen.contains(other.opId)) continue;
            await _writeRow(
              other.sequence,
              OutboxCompanion(
                state: Value(OutboxState.queued.stored),
                errorClass: const Value(null),
                nextRetryMicros: const Value(null),
              ),
            );
          }
        });
      });
    } on HistoryException {
      // It builds on a change that was refused or thrown away.
      throw const SaveFailure(SaveProblem.invalid);
    }
  }

  /// Deletes a refused or blocked change for good, because the user asked.
  Future<void> discard(int sequence) =>
      (_db.delete(_db.outbox)..where(
            (o) => o.sequence.equals(sequence) & o.state.isIn(_live).not(),
          ))
          .go();

  // ------------------------------------------------------------- Totals

  Future<(List<EntryEvent>, List<EntryEvent>)> _eventsOf(
    String ledgerId,
    String entryId,
  ) async {
    final confirmed =
        await (_db.select(_db.acceptedEvents)..where(
              (e) => e.ledgerId.equals(ledgerId) & e.entryId.equals(entryId),
            ))
            .get();
    final pending =
        await (_db.select(_db.outbox)
              ..where(
                (o) =>
                    o.ledgerId.equals(ledgerId) &
                    o.entryId.equals(entryId) &
                    o.state.isIn(_live),
              )
              ..orderBy([(o) => OrderingTerm.asc(o.sequence)]))
            .get();
    return (
      [for (final row in confirmed) _event(row)],
      [
        for (final row in pending)
          EntryEvent.fromPayload(row.opId, row.payload),
      ],
    );
  }

  /// Runs [change], then replaces what the affected entries added to the totals
  /// with what they add now.
  Future<void> _reproject(
    String ledgerId,
    Set<String> entryIds,
    Future<void> Function() change,
  ) async {
    Future<(Totals, Totals)> sum({required bool store}) async {
      var confirmedSum = Totals.zero;
      var provisionalSum = Totals.zero;
      for (final id in entryIds) {
        final (confirmed, pending) = await _eventsOf(ledgerId, id);
        final provisional = reduceEntry(confirmed, pending);
        confirmedSum += contribution(reduceEntry(confirmed));
        provisionalSum += contribution(provisional);
        if (store) await _storeView(ledgerId, id, provisional);
      }
      return (confirmedSum, provisionalSum);
    }

    final before = await sum(store: false);
    await change();
    final after = await sum(store: true);
    final row = await (_db.select(
      _db.bookTotals,
    )..where((t) => t.ledgerId.equals(ledgerId))).getSingleOrNull();
    final old = row == null
        ? BookSums(confirmed: Totals.zero, provisional: Totals.zero)
        : _sums(row);
    await _storeSums(
      ledgerId,
      old.confirmed - before.$1 + after.$1,
      old.provisional - before.$2 + after.$2,
      row?.replicaGeneration ?? 0,
    );
  }

  Future<void> _storeView(
    String ledgerId,
    String entryId,
    EntryState? state,
  ) async {
    if (state == null) {
      await (_db.delete(_db.entryViews)..where(
            (e) => e.ledgerId.equals(ledgerId) & e.entryId.equals(entryId),
          ))
          .go();
    } else {
      await _db
          .into(_db.entryViews)
          .insertOnConflictUpdate(_viewRow(ledgerId, state));
    }
  }

  static EntryViewsCompanion _viewRow(String ledgerId, EntryState state) =>
      EntryViewsCompanion.insert(
        ledgerId: ledgerId,
        entryId: state.entryId,
        direction: state.values.money!.direction.name,
        amountMinor: state.values.money!.amountMinor,
        category: state.values.category!,
        paymentMode: state.values.paymentMode!.name,
        note: state.values.note!,
        occurredAtMicros: state.values.occurredAtMicros!,
        // Named even when there is none, so that an old one goes away.
        placeLatE6: Value(state.values.place?.latE6),
        placeLngE6: Value(state.values.place?.lngE6),
        placeAccuracyM: Value(state.values.place?.accuracyM),
        winners: [
          for (final field in EntryField.values) state.winners[field] ?? '',
        ].join(','),
        latestBaseId: state.latestBaseId,
        deleted: Value(state.isDeleted),
        pendingCount: Value(state.pendingCount),
      );

  Future<void> _storeSums(
    String ledgerId,
    Totals confirmed,
    Totals provisional,
    int generation,
  ) => _db
      .into(_db.bookTotals)
      .insertOnConflictUpdate(
        BookTotalsCompanion.insert(
          ledgerId: ledgerId,
          confirmedIncome: Value('${confirmed.income}'),
          confirmedExpense: Value('${confirmed.expense}'),
          provisionalIncome: Value('${provisional.income}'),
          provisionalExpense: Value('${provisional.expense}'),
          replicaGeneration: Value(generation),
        ),
      );

  Future<(List<EntryEvent>, List<EntryEvent>)> _allEvents(
    String ledgerId,
  ) async => (
    [
      for (final row in await (_db.select(
        _db.acceptedEvents,
      )..where((e) => e.ledgerId.equals(ledgerId))).get())
        _event(row),
    ],
    [
      for (final row
          in await (_db.select(_db.outbox)
                ..where(
                  (o) => o.ledgerId.equals(ledgerId) & o.state.isIn(_live),
                )
                ..orderBy([(o) => OrderingTerm.asc(o.sequence)]))
              .get())
        EntryEvent.fromPayload(row.opId, row.payload),
    ],
  );

  /// Recalculates everything shown in a book from its events alone.
  Future<void> _rebuild(String ledgerId) async {
    final (confirmed, pending) = await _allEvents(ledgerId);
    final provisional = replay(confirmed, pending);
    await (_db.delete(
      _db.entryViews,
    )..where((e) => e.ledgerId.equals(ledgerId))).go();
    await _db.batch((batch) {
      batch.insertAll(_db.entryViews, [
        for (final state in provisional.entries.values)
          _viewRow(ledgerId, state),
      ]);
    });
    final row = await (_db.select(
      _db.bookTotals,
    )..where((t) => t.ledgerId.equals(ledgerId))).getSingleOrNull();
    await _storeSums(
      ledgerId,
      replay(confirmed).totals,
      provisional.totals,
      (row?.replicaGeneration ?? 0) + 1,
    );
  }

  /// Whether the stored entries and totals match a full recalculation.
  @visibleForTesting
  Future<bool> matchesReplay(String ledgerId) => _db.transaction(() async {
    final (confirmed, pending) = await _allEvents(ledgerId);
    final expected = replay(confirmed, pending);
    final sums = _sums(
      await (_db.select(
        _db.bookTotals,
      )..where((t) => t.ledgerId.equals(ledgerId))).getSingle(),
    );
    final views = await (_db.select(
      _db.entryViews,
    )..where((e) => e.ledgerId.equals(ledgerId))).get();
    return sums.confirmed == replay(confirmed).totals &&
        sums.provisional == expected.totals &&
        views.length == expected.entries.length &&
        views.every((row) {
          final item = _item(row);
          final state = expected.entries[row.entryId];
          return state != null &&
              item.values == state.values &&
              item.latestBaseId == state.latestBaseId &&
              item.deleted == state.isDeleted &&
              item.pendingCount == state.pendingCount;
        });
  });
}
