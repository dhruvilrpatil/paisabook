import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/data/local/app_database.dart';
import 'package:paisabook/data/local/database_opener.dart';
import 'package:paisabook/data/local/ledger_store.dart';
import 'package:path/path.dart' as p;

import '../support/entry_fixtures.dart';

/// The SRS sets targets for named phones. This runs on the development computer
/// and only catches a large slowdown early. It does not prove the targets.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('2,000 confirmed and 100 unsent events stay fast', () async {
    final folder = await Directory.systemTemp.createTemp('paisabook_perf_');
    addTearDown(() => folder.delete(recursive: true));
    final file = File(p.join(folder.path, 'db.sqlite'));
    final book = 'b' * 32;
    final db = AppDatabase(encryptedExecutor(file, 'cd' * 32));
    final store = LedgerStore(db);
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
    final log = [for (var i = 1; i <= 2000; i++) created(i, debit(i), at: i)];
    final download = Stopwatch()..start();
    await store.applySnapshot(book, log);
    download.stop();
    for (var i = 1; i <= 100; i++) {
      await store.save(book, created(10000 + i, credit(i)));
    }

    int p95(List<int> micros) =>
        (micros..sort())[(micros.length * 0.95).ceil() - 1] ~/ 1000;

    // From pressing Save to the new list and total being delivered.
    final saves = <int>[];
    for (var i = 0; i < 30; i++) {
      final id = 20000 + i;
      final clock = Stopwatch()..start();
      final visible = Future.wait([
        store
            .watchEntries(book)
            .firstWhere((rows) => rows.any((e) => e.entryId == opId(id))),
        store
            .watchSums(book)
            .firstWhere(
              (s) => s!.provisional.income.toInt() >= 5050 + (i + 1) * 7,
            ),
      ]);
      await store.save(book, created(id, credit(7)));
      await visible;
      saves.add(clock.elapsedMicroseconds);
    }

    final opens = <int>[];
    for (var i = 0; i < 30; i++) {
      final clock = Stopwatch()..start();
      await Future.wait([
        store.watchEntries(book).first,
        store.watchSums(book).first,
        store.watchReplica(book).first,
      ]);
      opens.add(clock.elapsedMicroseconds);
    }

    final repeats = <int>[];
    for (var i = 0; i < 30; i++) {
      final clock = Stopwatch()..start();
      await store.applySnapshot(book, log);
      repeats.add(clock.elapsedMicroseconds);
    }
    await db.close();

    final (save, open, repeat) = (p95(saves), p95(opens), p95(repeats));
    // ignore: avoid_print
    print(
      'PERF p95 ms on this computer: save-to-visible $save, open $open, '
      'unchanged snapshot $repeat; first download '
      '${download.elapsedMilliseconds}',
    );
    expect(save, lessThan(1500));
    expect(open, lessThan(1500));
  });
}
