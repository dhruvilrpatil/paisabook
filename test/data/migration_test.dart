import 'dart:typed_data';

import 'package:drift/drift.dart' show Value, Variable;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/data/local/app_database.dart';
import 'package:paisabook/data/local/ledger_store.dart';
import 'package:paisabook/domain/book_settings.dart';
import 'package:paisabook/domain/category.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/pending_change.dart';
import 'package:paisabook/domain/place.dart';

import '../generated/schema.dart';
import '../support/entry_fixtures.dart';

void main() {
  test('version 4 upgrades and keeps categories, order and unsent', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final old = await verifier.schemaAt(4);
    final ledger = 'b' * 32;
    final event = created(1, credit(500));
    old.rawDatabase
      ..execute(
        'INSERT INTO books (ledger_id, kind, name, owner_uid, role, active, '
        'download_complete, category_order) '
        "VALUES (?, 'group', 'Trip', 'a', 'editor', 1, 1, ?)",
        [ledger, '["petrol","food"]'],
      )
      ..execute(
        'INSERT INTO saved_categories '
        '(ledger_id, key, name, tone, limit_minor, hidden) '
        "VALUES (?, 'petrol', 'Petrol', 40, 500000, 0)",
        [ledger],
      )
      ..execute(
        'INSERT INTO outbox (ledger_id, op_id, entry_id, original_uid, '
        'base_id, kind, payload, state) VALUES '
        "(?, ?, ?, 'a', '', 'create', ?, 'queued')",
        [ledger, event.opId, event.entryId, event.payload],
      );
    final db = AppDatabase(old.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, AppDatabase.currentSchemaVersion);
    final store = LedgerStore(db);
    expect(
      (await store.watchPending().first).single.event.payload,
      event.payload,
    );
    // The server has nothing yet, so all of it still has to be sent.
    final unsent = await store.mergeSettings(ledger, BookSettings.none);
    expect(unsent, await store.watchSettings(ledger).first);
    expect(unsent!.order, ['petrol', 'food']);
    expect(unsent.categories['petrol']!.limitMinor, 500000);
    expect(await store.mergeSettings(ledger, unsent), isNull);
  });

  test('version 3 upgrades and can then arrange its categories', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final old = await verifier.schemaAt(3);
    final ledger = 'b' * 32;
    final event = created(1, credit(500));
    old.rawDatabase
      ..execute(
        'INSERT INTO books (ledger_id, kind, name, owner_uid, role, active, '
        "download_complete) VALUES (?, 'group', 'Trip', 'a', 'editor', 1, 1)",
        [ledger],
      )
      ..execute(
        'INSERT INTO saved_categories (ledger_id, key, name, tone, hidden) '
        "VALUES (?, 'petrol', 'Petrol', 40, 0)",
        [ledger],
      )
      ..execute(
        'INSERT INTO outbox (ledger_id, op_id, entry_id, original_uid, '
        'base_id, kind, payload, state) VALUES '
        "(?, ?, ?, 'a', '', 'create', ?, 'queued')",
        [ledger, event.opId, event.entryId, event.payload],
      );
    final db = AppDatabase(old.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, AppDatabase.currentSchemaVersion);
    final store = LedgerStore(db);
    expect(
      (await store.watchPending().first).single.event.payload,
      event.payload,
    );
    expect((await store.watchCategories(ledger).first).single.name, 'Petrol');
    expect(await store.watchCategoryOrder(ledger).first, isEmpty);
    await store.saveCategoryOrder(ledger, ['petrol', 'food']);
    expect(await store.watchCategoryOrder(ledger).first, ['petrol', 'food']);
    // Without access nothing stays, and nothing can be arranged.
    await store.seal(ledger);
    expect(await store.watchCategoryOrder(ledger).first, isEmpty);
  });

  test('version 2 upgrades and can then keep categories and photos', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final old = await verifier.schemaAt(2);
    final ledger = 'b' * 32;
    final event = created(1, credit(500));
    old.rawDatabase
      ..execute(
        'INSERT INTO books (ledger_id, kind, name, owner_uid, role, active, '
        "download_complete) VALUES (?, 'group', 'Trip', 'a', 'editor', 1, 1)",
        [ledger],
      )
      ..execute(
        'INSERT INTO outbox (ledger_id, op_id, entry_id, original_uid, '
        'base_id, kind, payload, state) VALUES '
        "(?, ?, ?, 'a', '', 'create', ?, 'queued')",
        [ledger, event.opId, event.entryId, event.payload],
      );
    final db = AppDatabase(old.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, AppDatabase.currentSchemaVersion);
    final store = LedgerStore(db);
    expect(
      (await store.watchPending().first).single.event.payload,
      event.payload,
    );
    const petrol = Category('Petrol', tone: 30, limitMinor: 500000);
    await store.saveCategories(ledger, keep: [petrol]);
    expect(await store.watchCategories(ledger).first, [petrol]);
    final before = await db.select(db.books).getSingle();
    expect((before.scene, before.photo), (null, null));
    await db
        .update(db.books)
        .write(BooksCompanion(photo: Value(Uint8List.fromList([1, 2]))));
    expect((await db.select(db.books).getSingle()).photo, [1, 2]);
    // New entries get their place unless somebody switches that off.
    expect((await db.select(db.books).getSingle()).withPlace, isTrue);
    final place = Place.measured(15.299326, 74.123996, 12)!;
    await store.save(ledger, changed(2, 1, EntryPatch(place: place)));
    expect((await store.watchEntries(ledger).first).single.values.place, place);
  });

  test(
    'version 1 upgrades to the current schema with its outbox intact',
    () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final old = await verifier.schemaAt(1);
      final event = created(1, credit(500));
      final ledger = 'b' * 32;
      old.rawDatabase
        ..execute(
          'INSERT INTO books (ledger_id, kind, name, owner_uid, role, active, '
          "download_complete) VALUES (?, 'group', 'Trip', 'a', 'editor', 1, 0)",
          [ledger],
        )
        ..execute(
          'INSERT INTO outbox (ledger_id, op_id, entry_id, original_uid, '
          'base_id, kind, payload, state) VALUES '
          "(?, ?, ?, 'a', '', 'create', ?, 'queued')",
          [ledger, event.opId, event.entryId, event.payload],
        );

      final db = AppDatabase(old.newConnection());
      addTearDown(db.close);
      await verifier.migrateAndValidate(db, AppDatabase.currentSchemaVersion);

      final store = LedgerStore(db);
      final kept = (await store.watchPending().first).single;
      expect(kept.event.payload, event.payload);
      expect(kept.state, OutboxState.queued);
      final row = await db
          .customSelect(
            'SELECT needs_repair FROM books WHERE ledger_id = ?',
            variables: [Variable(ledger)],
          )
          .getSingle();
      expect(row.read<int>('needs_repair'), 0);
      expect(await store.applySnapshot(ledger, const []), isTrue);
      expect(
        (await store.watchSums(ledger).first)!.provisional.income.toInt(),
        500,
      );
    },
  );
}
