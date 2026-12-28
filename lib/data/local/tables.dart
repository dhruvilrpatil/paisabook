// Drift reads these getters at build time; column checks must name themselves.
// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

// Times are whole numbers, never Drift's DateTime, which drops precision.
// Each database file belongs to one account, so rows carry no account column.

@DataClassName('BookRow')
class Books extends Table {
  TextColumn get ledgerId => text()();
  TextColumn get kind => text().check(kind.isIn(['personal', 'group']))();
  TextColumn get name => text()();
  TextColumn get ownerUid => text()();
  TextColumn get role =>
      text().check(role.isIn(['admin', 'editor', 'viewer']))();
  BoolColumn get active => boolean()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  BoolColumn get downloadComplete =>
      boolean().withDefault(const Constant(false))();

  /// The server's history did not fit together, so totals are withheld.
  /// Added in version 2.
  BoolColumn get needsRepair => boolean().withDefault(const Constant(false))();
  IntColumn get lastServerSyncMicros => integer().nullable()();

  /// What stands for the book: the name of a picture that comes with the app, or a
  /// photo. At most one of them. Added in version 3.
  TextColumn get scene => text().nullable()();
  BlobColumn get photo => blob().nullable()();

  /// Whether new entries get the place where they are made. Chosen on this device and
  /// never sent. Added in version 3.
  BoolColumn get withPlace => boolean().withDefault(const Constant(true))();

  /// The keys of its categories as this person arranged them, as a JSON list. Nobody else sees
  /// it. Added in version 4.
  TextColumn get categoryOrder => text().nullable()();

  /// A JSON list: what the account of this person had on the server for the categories when this
  /// device last compared, followed by what it sent since. Tells what was changed here. Added in
  /// version 5.
  TextColumn get settingsBase => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {ledgerId};
}

@DataClassName('AcceptedEventRow')
@TableIndex(name: 'accepted_events_by_entry', columns: {#ledgerId, #entryId})
class AcceptedEvents extends Table {
  TextColumn get ledgerId => text()();
  TextColumn get opId => text()();
  TextColumn get entryId => text()();

  /// The complete immutable event as canonical JSON.
  TextColumn get payload => text()();
  IntColumn get updatedAtSeconds => integer()();
  IntColumn get updatedAtNanos =>
      integer().check(updatedAtNanos.isBetweenValues(0, 999999999))();

  @override
  Set<Column<Object>> get primaryKey => {ledgerId, opId};
}

@DataClassName('OutboxRow')
@TableIndex(name: 'outbox_by_state', columns: {#state, #sequence})
class Outbox extends Table {
  /// Local order. AUTOINCREMENT never reuses a number, even after deletes.
  IntColumn get sequence => integer().autoIncrement()();
  TextColumn get ledgerId => text()();
  TextColumn get opId => text()();
  TextColumn get entryId => text()();
  TextColumn get originalUid => text()();
  TextColumn get baseId => text()();
  TextColumn get kind =>
      text().check(kind.isIn(['create', 'edit', 'delete']))();
  TextColumn get payload => text()();
  TextColumn get state => text().check(
    state.isIn([
      'queued',
      'submitted',
      'accepted',
      'retry_wait',
      'blocked',
      'rejected',
    ]),
  )();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  IntColumn get nextRetryMicros => integer().nullable()();
  TextColumn get errorClass => text().nullable()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {ledgerId, opId},
  ];
}

@DataClassName('EntryViewRow')
@TableIndex(
  name: 'entry_views_by_time',
  columns: {#ledgerId, #occurredAtMicros, #entryId},
)
class EntryViews extends Table {
  TextColumn get ledgerId => text()();
  TextColumn get entryId => text()();
  TextColumn get direction =>
      text().check(direction.isIn(['credit', 'debit']))();

  /// Whole paise.
  IntColumn get amountMinor =>
      integer().check(amountMinor.isBetweenValues(1, 999999999999))();
  TextColumn get category => text()();
  TextColumn get paymentMode => text()();
  TextColumn get note => text()();
  IntColumn get occurredAtMicros => integer()();

  /// Where it was made, in millionths of a degree, and within how many metres. All of
  /// them or none. Added in version 3.
  IntColumn get placeLatE6 => integer().nullable()();
  IntColumn get placeLngE6 => integer().nullable()();
  IntColumn get placeAccuracyM => integer().nullable()();

  /// Winning operation ID for each field, in the order of `EntryField`. Empty for a
  /// place that was never set.
  TextColumn get winners => text()();
  TextColumn get latestBaseId => text()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  IntColumn get pendingCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {ledgerId, entryId};
}

/// What this person arranged about a category besides its name. Nobody else sees it. Added in
/// version 3.
@DataClassName('SavedCategoryRow')
class SavedCategories extends Table {
  TextColumn get ledgerId => text()();

  /// The name in small letters, so that the same one is never there twice.
  TextColumn get key => text()();
  TextColumn get name => text()();
  TextColumn get upper => text().nullable()();
  TextColumn get sign => text().nullable()();
  IntColumn get tone => integer()();
  IntColumn get limitMinor => integer().nullable()();

  /// Removed from the lists, though entries may still use it.
  BoolColumn get hidden => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {ledgerId, key};
}

/// Sums as decimal text, because they may exceed a 64-bit integer.
@DataClassName('BookTotalRow')
class BookTotals extends Table {
  TextColumn get ledgerId => text()();
  TextColumn get confirmedIncome => text().withDefault(const Constant('0'))();
  TextColumn get confirmedExpense => text().withDefault(const Constant('0'))();
  TextColumn get provisionalIncome => text().withDefault(const Constant('0'))();
  TextColumn get provisionalExpense =>
      text().withDefault(const Constant('0'))();
  IntColumn get replicaGeneration => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {ledgerId};
}
