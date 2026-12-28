import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/data/local/app_database.dart';
import 'package:paisabook/data/local/database_opener.dart';
import 'package:paisabook/data/local/ledger_store.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/sync/outbox_worker.dart';
import 'package:path/path.dart' as p;

import '../support/entry_fixtures.dart';
import '../support/fake_server.dart';

final book = 'b' * 32;
final key = 'ab' * 32;

/// Loses power at a random dangerous moment, 100 times.
///
/// The encrypted database files are copied exactly as they are on disk at that
/// moment, with the write-ahead log and without a clean shutdown. A new run
/// starts from the copy. This covers a killed process, not a real phone.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('100 power losses lose nothing and count nothing twice', () async {
    final root = await Directory.systemTemp.createTemp('paisabook_crash_');
    addTearDown(() => root.delete(recursive: true));
    final hits = <CrashPoint, int>{};

    for (var cycle = 0; cycle < 100; cycle++) {
      final random = Random(cycle);
      final server = FakeServer()..setRole('a', 'editor');
      final before = File(p.join(root.path, '$cycle', 'db.sqlite'));
      final after = File(p.join(root.path, '$cycle-after', 'db.sqlite'));
      await before.parent.create();
      await after.parent.create();

      var db = AppDatabase(encryptedExecutor(before, key));
      var store = LedgerStore(db);
      await db
          .into(db.books)
          .insert(
            BooksCompanion.insert(
              ledgerId: book,
              kind: 'group',
              name: 'Trip',
              ownerUid: 'a',
              role: 'editor',
              active: true,
            ),
          );
      await store.applySnapshot(book, const []);

      final target = CrashPoint.values[cycle % CrashPoint.values.length];
      var skip = random.nextInt(3);
      var crashed = false;
      final phone = FakeDevice(server, 'a')
        ..online = target != CrashPoint.whileOffline;
      List<EntryEvent>? libraryQueue;
      // The copy must be finished before anything closes the original.
      final copied = Completer<void>();
      phone.onMoment = (point) async {
        if (crashed) return true;
        if (point != target || skip-- > 0) return false;
        crashed = true;
        hits[point] = (hits[point] ?? 0) + 1;
        libraryQueue = phone.libraryQueue;
        for (final suffix in ['', '-wal']) {
          final file = File('${before.path}$suffix');
          if (file.existsSync()) await file.copy('${after.path}$suffix');
        }
        copied.complete();
        return true;
      };
      var worker = OutboxWorker(
        store,
        phone,
        renewToken: () async {},
        echoWait: Duration.zero,
        random: random,
      )..start();

      final mine = <EntryEvent>[];
      Future<void> save(EntryEvent event) async {
        if (crashed) return;
        await store.save(book, event);
        // Only what was reported as saved before power was lost must survive.
        if (!crashed) mine.add(event);
        worker.kick();
      }

      for (var i = 0; i < 4; i++) {
        final id = i * 10 + 1;
        await save(created(id, debit(100 + random.nextInt(900))));
        await save(
          changed(
            id + 1,
            id,
            EntryPatch(money: credit(random.nextInt(99) + 1)),
          ),
        );
        if (random.nextBool()) await save(removed(id + 2, id, base: id + 1));
      }
      for (var i = 0; i < 400 && !crashed; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      expect(crashed, isTrue, reason: 'cycle $cycle never reached $target');
      await copied.future;
      worker.stop();
      await db.close();

      db = AppDatabase(encryptedExecutor(after, key));
      store = LedgerStore(db);
      expect(await store.matchesReplay(book), isTrue, reason: 'cycle $cycle');
      final afterCrash = await store.watchPending().first;
      final accepted = await db.select(db.acceptedEvents).get();
      // Every saved change is either confirmed here or still in the outbox.
      expect(
        {
          ...afterCrash.map((c) => c.event.opId),
          ...accepted.map((e) => e.opId),
        },
        containsAll(mine.map((e) => e.opId)),
        reason: 'cycle $cycle at $target',
      );
      final kept = {
        ...afterCrash.map((c) => c.event.opId),
        ...accepted.map((e) => e.opId),
      };

      final phone2 = FakeDevice(server, 'a', leftInLibraryQueue: libraryQueue);
      worker = OutboxWorker(
        store,
        phone2,
        renewToken: () async {},
        echoWait: Duration.zero,
        random: random,
      )..start();
      for (var i = 0; i < 2000; i++) {
        if (await store.countUnsent() == 0) break;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(await store.countUnsent(), 0, reason: 'cycle $cycle at $target');
      expect(server.events.keys.toSet(), kept, reason: 'cycle $cycle');
      final truth = oracle(server.events.values);
      final sums = (await store.watchSums(book).first)!;
      expect(sums.confirmed, Totals(truth.income, truth.expense));
      expect(sums.provisional, sums.confirmed);
      expect(await store.matchesReplay(book), isTrue);
      worker.stop();
      await db.close();
    }
    expect(hits, {for (final point in CrashPoint.values) point: 25});
  }, timeout: const Timeout(Duration(minutes: 4)));
}
