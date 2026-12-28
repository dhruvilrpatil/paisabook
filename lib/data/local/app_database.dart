import 'package:drift/drift.dart';

import 'local_store_exception.dart';
import 'tables.dart';

part 'app_database.g.dart';

typedef MigrationStep = Future<void> Function(
  Migrator migrator,
  AppDatabase database,
);

@DriftDatabase(
  tables: [
    Books,
    AcceptedEvents,
    Outbox,
    EntryViews,
    BookTotals,
    SavedCategories,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(
    super.executor, {
    int schemaVersion = currentSchemaVersion,
    Map<int, MigrationStep> steps = _steps,
  }) : _version = schemaVersion,
       _migrationSteps = steps;

  static const int currentSchemaVersion = 5;

  /// Upgrades keyed by the version they produce. Never edit a released step.
  static const Map<int, MigrationStep> _steps = {
    2: _addNeedsRepair,
    3: _addCategoriesPicturesAndPlaces,
    4: _addCategoryOrder,
    5: _addSettingsBase,
  };

  static Future<void> _addNeedsRepair(Migrator migrator, AppDatabase db) =>
      migrator.addColumn(db.books, db.books.needsRepair);

  static Future<void> _addCategoriesPicturesAndPlaces(
    Migrator migrator,
    AppDatabase db,
  ) async {
    await migrator.createTable(db.savedCategories);
    await migrator.addColumn(db.books, db.books.scene);
    await migrator.addColumn(db.books, db.books.photo);
    await migrator.addColumn(db.books, db.books.withPlace);
    await migrator.addColumn(db.entryViews, db.entryViews.placeLatE6);
    await migrator.addColumn(db.entryViews, db.entryViews.placeLngE6);
    await migrator.addColumn(db.entryViews, db.entryViews.placeAccuracyM);
  }

  static Future<void> _addCategoryOrder(Migrator migrator, AppDatabase db) =>
      migrator.addColumn(db.books, db.books.categoryOrder);

  static Future<void> _addSettingsBase(Migrator migrator, AppDatabase db) =>
      migrator.addColumn(db.books, db.books.settingsBase);

  final int _version;
  final Map<int, MigrationStep> _migrationSteps;

  /// Why an upgrade was refused. Kept here because the exception itself loses
  /// its type while crossing Drift's background isolate.
  LocalStoreProblem? get migrationProblem => _migrationProblem;
  LocalStoreProblem? _migrationProblem;

  Never _refuse(LocalStoreProblem problem) {
    _migrationProblem = problem;
    throw LocalStoreException(problem);
  }

  @override
  int get schemaVersion => _version;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) => migrator.createAll(),
    onUpgrade: (migrator, from, to) async {
      if (from > to) {
        _refuse(LocalStoreProblem.newerSchema);
      }
      try {
        // All or nothing: a failure leaves the old tables, including the outbox.
        await transaction(() async {
          for (var version = from + 1; version <= to; version++) {
            final step = _migrationSteps[version];
            if (step == null) {
              throw const LocalStoreException(
                LocalStoreProblem.migrationFailed,
              );
            }
            await step(migrator, this);
          }
        });
      } on Object {
        _refuse(LocalStoreProblem.migrationFailed);
      }
    },
  );
}
