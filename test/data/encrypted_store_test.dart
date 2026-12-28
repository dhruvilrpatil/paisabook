import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/data/local/account_namespace.dart';
import 'package:paisabook/data/local/app_database.dart';
import 'package:paisabook/data/local/database_key_store.dart';
import 'package:paisabook/data/local/database_opener.dart';
import 'package:paisabook/data/local/ledger_store.dart';
import 'package:paisabook/data/local/local_store_exception.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../support/entry_fixtures.dart';
import '../support/fakes.dart';

const marker = 'PLAINTEXT-MARKER-rent';

Matcher failsWith(LocalStoreProblem problem) => throwsA(
  isA<LocalStoreException>().having((e) => e.problem, 'problem', problem),
);

OutboxCompanion pendingChange([String opId = 'op-1']) => OutboxCompanion.insert(
  ledgerId: 'ledger',
  opId: opId,
  entryId: 'entry',
  originalUid: 'alice',
  baseId: 'ROOT',
  kind: 'create',
  payload: '{"note":"$marker"}',
  state: 'queued',
);

void main() {
  // Several accounts are opened side by side on purpose.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory root;
  late MemorySecretStore secrets;
  final alice = AccountNamespace(projectId: 'demo-paisabook', uid: 'alice');
  final bob = AccountNamespace(projectId: 'demo-paisabook', uid: 'bob');

  DatabaseOpener opener({
    int version = AppDatabase.currentSchemaVersion,
    Map<int, MigrationStep> steps = const {},
  }) => DatabaseOpener(
    root: () async => root,
    keys: DatabaseKeyStore(secrets),
    protection: const NoProtection(),
    create: (executor) =>
        AppDatabase(executor, schemaVersion: version, steps: steps),
  );

  Future<List<int>> bytesOnDisk() async => [
    await for (final file in root.list(recursive: true))
      if (file is File) ...await file.readAsBytes(),
  ];

  Future<void> seedOutbox() async {
    final db = await opener().open(alice);
    await db.into(db.outbox).insert(pendingChange());
    await db.close();
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('paisabook_test_');
    secrets = MemorySecretStore();
  });
  tearDown(() => root.delete(recursive: true));

  test('creates every table with the encrypted, durable settings', () async {
    final db = await opener().open(alice);
    addTearDown(db.close);
    final tables = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type='table' "
          "AND name NOT LIKE 'sqlite_%' ORDER BY name",
        )
        .get();
    expect(tables.map((row) => row.read<String>('name')), [
      'accepted_events',
      'book_totals',
      'books',
      'entry_views',
      'outbox',
      'saved_categories',
    ]);
    Future<String> pragma(String name) async =>
        '${(await db.customSelect('PRAGMA $name').getSingle()).data.values.first}';
    expect(await pragma('cipher'), 'chacha20');
    expect(await pragma('journal_mode'), 'wal');
    expect(await pragma('synchronous'), '2');
    expect(await pragma('user_version'), '${AppDatabase.currentSchemaVersion}');
  });

  test(
    'keeps data across a reopen and never writes it as readable text',
    () async {
      final db = await opener().open(alice);
      await db.into(db.outbox).insert(pendingChange());
      // While open, so the write-ahead log is inspected as well.
      final open = latin1.decode(await bytesOnDisk());
      await db.close();
      final closed = latin1.decode(await bytesOnDisk());
      for (final contents in [open, closed]) {
        expect(contents, isNotEmpty);
        expect(contents, isNot(contains(marker)));
        expect(contents, isNot(contains('SQLite format 3')));
        expect(contents, isNot(contains('CREATE TABLE')));
      }

      final again = await opener().open(alice);
      addTearDown(again.close);
      expect(
        (await again.select(again.outbox).getSingle()).payload,
        contains(marker),
      );
    },
  );

  test('refuses a wrong key and leaves the file unchanged', () async {
    await seedOutbox();
    final file = await opener().fileFor(alice);
    final before = await file.readAsBytes();
    final name = secrets.values.keys.single;
    final rightKey = secrets.values[name]!;

    secrets.values[name] = 'f' * 64;
    await expectLater(
      opener().open(alice),
      failsWith(LocalStoreProblem.wrongKeyOrCorrupt),
    );
    expect(await file.readAsBytes(), before);

    // No key at all must fail too.
    final raw = sqlite3.open(file.path);
    expect(
      () => raw.select('SELECT * FROM sqlite_master'),
      throwsA(isA<SqliteException>()),
    );
    raw.close();

    secrets.values[name] = rightKey;
    final db = await opener().open(alice);
    addTearDown(db.close);
    expect(await db.select(db.outbox).get(), hasLength(1));
  });

  test('a missing key is an error, not a reason to make a new one', () async {
    await seedOutbox();
    secrets.values.clear();
    await expectLater(
      opener().open(alice),
      failsWith(LocalStoreProblem.keyMissing),
    );
    expect(secrets.values, isEmpty);
    expect(await (await opener().fileFor(alice)).exists(), isTrue);
  });

  test('creates nothing when secure storage fails', () async {
    secrets.failReads = true;
    await expectLater(
      opener().open(alice),
      failsWith(LocalStoreProblem.keyUnavailable),
    );
    secrets
      ..failReads = false
      ..dropWrites = true;
    await expectLater(
      opener().open(alice),
      failsWith(LocalStoreProblem.keyUnavailable),
    );
    expect(await (await opener().fileFor(alice)).exists(), isFalse);
  });

  test('each account has its own key and file', () async {
    final a = await opener().open(alice);
    final b = await opener().open(bob);
    addTearDown(a.close);
    addTearDown(b.close);
    await a.into(a.outbox).insert(pendingChange());
    expect(await b.select(b.outbox).get(), isEmpty);
    expect(secrets.values.values.toSet(), hasLength(2));

    final paths = [
      (await opener().fileFor(alice)).path,
      (await opener().fileFor(bob)).path,
    ];
    expect(paths.toSet(), hasLength(2));
    expect(p.relative(paths.first, from: root.path), isNot(contains('alice')));
  });

  test(
    'both the account folder and its parent are kept out of backups',
    () async {
      final protection = RecordingProtection();
      final db = await DatabaseOpener(
        root: () async => root,
        keys: DatabaseKeyStore(secrets),
        protection: protection,
      ).open(alice);
      addTearDown(db.close);
      final file = await opener().fileFor(alice);
      expect(protection.folders, [root.path, file.parent.path]);
    },
  );

  test('a store that cannot be protected is not opened', () async {
    await expectLater(
      DatabaseOpener(
        root: () async => root,
        keys: DatabaseKeyStore(secrets),
        protection: RecordingProtection(fails: true),
      ).open(alice),
      failsWith(LocalStoreProblem.protectionFailed),
    );
    expect(await (await opener().fileFor(alice)).exists(), isFalse);
  });

  test(
    'add, edit twice and delete offline, then reopen: nothing is lost',
    () async {
      final ledger = 'b' * 32;
      var db = await opener().open(alice);
      var store = LedgerStore(db);
      await db
          .into(db.books)
          .insert(
            BooksCompanion.insert(
              ledgerId: ledger,
              kind: 'personal',
              name: 'Home',
              ownerUid: 'a',
              role: 'admin',
              active: true,
            ),
          );
      await store.applySnapshot(ledger, [created(1, credit(1000), at: 1)]);
      final offline = [
        created(2, debit(300)),
        changed(3, 2, EntryPatch(money: debit(400))),
        changed(4, 2, EntryPatch(money: debit(450)), base: 3),
        removed(5, 2, base: 4),
      ];
      for (final event in offline) {
        await store.save(ledger, event);
      }
      await db.close();

      db = await opener().open(alice);
      addTearDown(db.close);
      store = LedgerStore(db);
      final kept = await store.watchPending().first;
      expect(
        kept.map((c) => (c.event.opId, c.event.payload)),
        offline.map((e) => (e.opId, e.payload)),
      );
      final sums = (await store.watchSums(ledger).first)!;
      expect(sums.provisional.balance, BigInt.from(1000));
      expect(await store.matchesReplay(ledger), isTrue);
      expect((await store.sendable()).single.event.opId, opId(2));
    },
  );

  test('erasing an account leaves neither its key nor its file', () async {
    await seedOutbox();
    final other = await opener().open(bob);
    addTearDown(other.close);
    expect(secrets.values, hasLength(2));
    await opener().erase(alice);
    expect(secrets.values.keys.single, contains(bob.id));
    final folders = [
      await for (final each in Directory(p.join(root.path, 'accounts')).list())
        p.basename(each.path),
    ];
    expect(folders, [bob.id]);
    // The other account is not touched, and doing it again is no mistake.
    await other.customSelect('SELECT count(*) FROM outbox').get();
    await opener().erase(alice);
    // The same person may come back, and then starts afresh.
    final again = await opener().open(alice);
    addTearDown(again.close);
    expect(await LedgerStore(again).countUnsent(), 0);
  });

  test('project and database are part of the account identity', () {
    final ids = {
      alice.id,
      AccountNamespace(projectId: 'other', uid: 'alice').id,
      AccountNamespace(
        projectId: 'demo-paisabook',
        uid: 'alice',
        databaseId: 'second',
      ).id,
      AccountNamespace(projectId: 'demo-paisabooka', uid: 'lice').id,
    };
    expect(ids, hasLength(4));
  });

  group('migrations', () {
    const next = AppDatabase.currentSchemaVersion + 1;

    test('a failed upgrade is undone and keeps the outbox', () async {
      await seedOutbox();
      await expectLater(
        opener(
          version: next,
          steps: {
            next: (migrator, _) async {
              await migrator.database.customStatement('DELETE FROM outbox');
              await migrator.database.customStatement(
                'ALTER TABLE books ADD COLUMN extra TEXT',
              );
              throw StateError('interrupted');
            },
          },
        ).open(alice),
        failsWith(LocalStoreProblem.migrationFailed),
      );

      final db = await opener().open(alice);
      addTearDown(db.close);
      expect(
        (await db.select(db.outbox).getSingle()).payload,
        contains(marker),
      );
      final columns = await db.customSelect('PRAGMA table_info(books)').get();
      expect(
        columns.map((c) => c.read<String>('name')),
        isNot(contains('extra')),
      );
    });

    test('steps run in order, once', () async {
      await seedOutbox();
      final ran = <int>[];
      final steps = <int, MigrationStep>{
        next: (_, _) async => ran.add(1),
        next + 1: (_, _) async => ran.add(2),
      };
      for (var i = 0; i < 2; i++) {
        final db = await opener(version: next + 1, steps: steps).open(alice);
        expect(await db.select(db.outbox).get(), hasLength(1));
        await db.close();
      }
      expect(ran, [1, 2]);
    });

    test('a missing step or a newer file is refused without changes', () async {
      await seedOutbox();
      await expectLater(
        opener(version: next).open(alice),
        failsWith(LocalStoreProblem.migrationFailed),
      );
      final upgraded = await opener(
        version: next,
        steps: {next: (_, _) async {}},
      ).open(alice);
      await upgraded.close();
      await expectLater(
        opener().open(alice),
        failsWith(LocalStoreProblem.newerSchema),
      );
      final db = await opener(version: next).open(alice);
      addTearDown(db.close);
      expect(await db.select(db.outbox).get(), hasLength(1));
    });
  });

  test('the tables reject invalid values and never reuse a sequence', () async {
    final db = await opener().open(alice);
    addTearDown(db.close);
    final first = await db.into(db.outbox).insert(pendingChange());
    await db.delete(db.outbox).go();
    final second = await db.into(db.outbox).insert(pendingChange());
    expect(second, greaterThan(first));

    await expectLater(
      db.into(db.outbox).insert(pendingChange()),
      throwsA(anything),
      reason: 'duplicate operation',
    );
    await expectLater(
      db
          .into(db.outbox)
          .insert(pendingChange('op-2').copyWith(state: const Value('odd'))),
      throwsA(anything),
      reason: 'unknown state',
    );
    for (final (amount, ok) in [
      (0, false),
      (1, true),
      (999999999999, true),
      (1000000000000, false),
    ]) {
      final insert = db
          .into(db.entryViews)
          .insert(
            EntryViewsCompanion.insert(
              ledgerId: 'l',
              entryId: 'e$amount',
              direction: 'debit',
              amountMinor: amount,
              category: 'other',
              paymentMode: 'cash',
              note: '',
              occurredAtMicros: 0,
              winners: '{}',
              latestBaseId: 'x',
            ),
          );
      await expectLater(insert, ok ? completes : throwsA(anything));
    }
  });
}
