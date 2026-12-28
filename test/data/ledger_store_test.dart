import 'dart:math';

import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/data/local/app_database.dart';
import 'package:paisabook/data/local/ledger_store.dart';
import 'package:paisabook/domain/category.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/domain/pending_change.dart';
import 'package:paisabook/domain/place.dart';

import '../support/entry_fixtures.dart';

final book = 'b' * 32;

Matcher failsWith(SaveProblem problem) =>
    throwsA(isA<SaveFailure>().having((e) => e.problem, 'problem', problem));

Future<void> addBook(
  AppDatabase db, {
  String role = 'editor',
  bool archived = false,
}) => db
    .into(db.books)
    .insertOnConflictUpdate(
      BooksCompanion.insert(
        ledgerId: book,
        kind: 'group',
        name: 'Trip',
        ownerUid: 'a',
        role: role,
        active: true,
        archived: Value(archived),
      ),
    );

class _Counter extends QueryInterceptor {
  _Counter(this.asked);

  final List<String> asked;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    asked.add(statement);
    return super.runSelect(executor, statement, args);
  }
}

void main() {
  late AppDatabase db;
  late LedgerStore store;
  var clock = DateTime(2026, 12, 22);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    store = LedgerStore(db, now: () => clock);
    await addBook(db);
  });
  tearDown(() => db.close());

  Future<int?> balance() async =>
      (await store.watchSums(book).first)?.provisional.balance.toInt();
  Future<int?> confirmedBalance() async =>
      (await store.watchSums(book).first)?.confirmed.balance.toInt();
  Future<PendingChange> pending(int id) async =>
      (await store.watchPending().first).firstWhere(
        (c) => c.event.opId == opId(id),
      );

  test(
    'a book that was never downloaded has no total and takes no entries',
    () async {
      expect(await store.watchSums(book).first, isNull);
      await expectLater(
        store.save(book, created(1, credit(1))),
        failsWith(SaveProblem.notDownloaded),
      );
      await store.applySnapshot(book, const []);
      expect(await balance(), 0);
    },
  );

  test('the place of an entry is stored with it, and follows it', () async {
    final rough = Place.measured(15.3, 74.1, 400)!;
    final exact = Place.measured(-15.2993264, -74.1239961, 9)!;
    Future<Place?> shown() async =>
        (await store.watchEntries(book).first).single.values.place;
    await store.applySnapshot(book, const []);
    await store.save(book, created(1, debit(100)));
    expect(await shown(), isNull);
    await store.save(book, changed(2, 1, EntryPatch(place: rough)));
    expect(await shown(), rough);
    await store.save(book, changed(3, 1, EntryPatch(place: exact), base: 2));
    expect(await shown(), exact);
    expect(await store.matchesReplay(book), isTrue);
    // As confirmed by the server, in the other order of arrival.
    await store.applySnapshot(book, [
      changed(3, 1, EntryPatch(place: exact), base: 2, at: 3),
      changed(2, 1, EntryPatch(place: rough), at: 2),
      created(1, debit(100), at: 1),
    ]);
    expect(await shown(), exact);
    expect(await store.matchesReplay(book), isTrue);
    expect(await balance(), -100);
  });

  test('the sums of all books leave out every incomplete one', () async {
    Future<Map<String, int>> all() async => {
      for (final MapEntry(:key, :value)
          in (await store.watchAllSums().first).entries)
        key: value.provisional.balance.toInt(),
    };
    expect(await all(), isEmpty, reason: 'nothing was downloaded');
    await store.applySnapshot(book, [created(1, credit(1000), at: 1)]);
    await store.save(book, created(2, debit(300)));
    expect(await all(), {book: 700});
    await store.markNeedsRepair(book);
    expect(await all(), isEmpty, reason: 'its history does not fit together');
  });

  test(
    'add, edit twice and delete offline leave nothing in the total',
    () async {
      await store.applySnapshot(book, [created(1, credit(1000), at: 1)]);
      await store.save(book, created(2, debit(300)));
      expect(await balance(), 700);
      await store.save(book, changed(3, 2, EntryPatch(money: debit(400))));
      expect(await balance(), 600);
      await store.save(
        book,
        changed(4, 2, EntryPatch(money: credit(50)), base: 3),
      );
      expect(await balance(), 1050);
      await store.save(book, removed(5, 2, base: 4));
      expect(await balance(), 1000);
      expect(await confirmedBalance(), 1000);
      expect(await store.countUnsent(), 4);
      expect(await store.matchesReplay(book), isTrue);
      await expectLater(
        store.save(book, changed(6, 2, EntryPatch(money: debit(1)), base: 4)),
        failsWith(SaveProblem.alreadyDeleted),
      );
    },
  );

  test('saving the same action twice counts once', () async {
    await store.applySnapshot(book, const []);
    final event = created(1, credit(500));
    await Future.wait([store.save(book, event), store.save(book, event)]);
    expect(await balance(), 500);
    expect(await store.countUnsent(), 1);
    await expectLater(
      store.save(book, created(1, credit(501))),
      failsWith(SaveProblem.invalid),
    );
  });

  test('viewers and archived books are read only', () async {
    await store.applySnapshot(book, const []);
    await addBook(db, role: 'viewer');
    await expectLater(
      store.save(book, created(1, credit(1))),
      failsWith(SaveProblem.readOnly),
    );
    await addBook(db, archived: true);
    await expectLater(
      store.save(book, created(1, credit(1))),
      failsWith(SaveProblem.archived),
    );
  });

  test('a failed save leaves nothing behind', () async {
    await store.applySnapshot(book, const []);
    await db.customStatement(
      'CREATE TRIGGER full BEFORE INSERT ON book_totals '
      "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
    );
    await expectLater(
      store.save(book, created(1, credit(1))),
      failsWith(SaveProblem.storage),
    );
    expect(await store.countUnsent(), 0);
    expect(await store.watchEntries(book).first, isEmpty);
  });

  test('confirmation, repeats and echoes never count twice', () async {
    await store.applySnapshot(book, const []);
    final event = created(1, credit(500));
    await store.save(book, event);
    final confirmed = event.confirmedAt(const ServerTime(9, 0));
    for (var i = 0; i < 3; i++) {
      expect(await store.applySnapshot(book, [confirmed]), isTrue);
      await store.acceptOne(book, confirmed);
    }
    expect(await balance(), 500);
    expect(await confirmedBalance(), 500);
    expect(await store.countUnsent(), 0);
    expect(await store.matchesReplay(book), isTrue);
  });

  test(
    'only the oldest change of an entry is sent, after its parent',
    () async {
      await store.applySnapshot(book, const []);
      final root = created(1, credit(500));
      await store.save(book, root);
      await store.save(book, changed(2, 1, const EntryPatch(note: 'x')));
      await store.save(book, created(3, credit(5)));
      Future<List<String>> next() async => [
        for (final c in await store.sendable()) c.event.opId,
      ];
      expect(await next(), [opId(1), opId(3)]);
      expect(await store.markSubmitted((await pending(1)).sequence), isTrue);
      expect(await store.markSubmitted((await pending(1)).sequence), isFalse);
      expect(await next(), [opId(3)]);
      await store.acceptOne(book, root.confirmedAt(const ServerTime(1, 0)));
      expect(await next(), [opId(2), opId(3)]);
    },
  );

  test('waiting changes keep their place until they are due', () async {
    await store.applySnapshot(book, const []);
    await store.save(book, created(1, credit(500)));
    final sequence = (await pending(1)).sequence;
    await store.markSubmitted(sequence);
    await store.retryLater(
      sequence,
      const Duration(seconds: 30),
      OutboxReason.network,
    );
    expect(await store.sendable(), isEmpty);
    expect(await store.nextRetry(), clock.add(const Duration(seconds: 30)));
    expect(await balance(), 500, reason: 'still shown');
    await store.retryNow();
    expect(await store.sendable(), hasLength(1));
    clock = clock.add(const Duration(minutes: 1));
    expect((await store.sendable()).single.attempts, 1);
  });

  test('setting the clock back does not leave a change stuck', () async {
    await store.applySnapshot(book, const []);
    await store.save(book, created(1, credit(500)));
    final sequence = (await pending(1)).sequence;
    await store.markSubmitted(sequence);
    await store.retryLater(
      sequence,
      const Duration(minutes: 40),
      OutboxReason.quota,
    );
    expect(await store.sendable(), isEmpty);
    final before = clock;
    clock = clock.subtract(const Duration(days: 3));
    expect(await store.sendable(), hasLength(1));
    clock = before;
  });

  test('a wrong phone clock cannot change who wins', () async {
    clock = DateTime(1999);
    final root = created(1, debit(100), at: 50);
    await store.applySnapshot(book, [
      root,
      changed(2, 1, EntryPatch(money: debit(200)), at: 60),
    ]);
    clock = DateTime(2150);
    await store.applySnapshot(book, [
      root,
      changed(2, 1, EntryPatch(money: debit(200)), at: 60),
      changed(3, 1, EntryPatch(money: debit(300)), at: 55, by: 'b'),
    ]);
    expect(await balance(), -200);
    clock = DateTime(2026, 12, 22);
  });

  test('a refused change and those built on it leave the total', () async {
    await store.applySnapshot(book, [created(1, credit(1000), at: 1)]);
    await store.save(book, changed(2, 1, EntryPatch(money: credit(2000))));
    await store.save(
      book,
      changed(3, 1, EntryPatch(money: credit(3000)), base: 2),
    );
    await store.save(book, created(4, credit(7)));
    await store.setAside(
      (await pending(2)).sequence,
      OutboxState.rejected,
      OutboxReason.refused,
    );
    expect(await balance(), 1007);
    expect((await pending(3)).state, OutboxState.blocked);
    expect((await pending(3)).reason, OutboxReason.dependsOnOther);
    expect((await pending(3)).event.patch.money, credit(3000));
    expect((await pending(4)).state, OutboxState.queued);
    expect(await store.matchesReplay(book), isTrue);

    await expectLater(
      store.resume((await pending(3)).sequence),
      failsWith(SaveProblem.invalid),
      reason: 'its parent was refused',
    );
    await store.discard((await pending(4)).sequence);
    expect(await store.countUnsent(), 3, reason: 'a live change is kept');
    await store.discard((await pending(2)).sequence);
    await store.discard((await pending(3)).sequence);
    expect(await store.countUnsent(), 1);
  });

  test(
    'looking for what to send takes the same few queries for 1 or 60',
    () async {
      final asked = <String>[];
      final counted = AppDatabase(
        NativeDatabase.memory().interceptWith(_Counter(asked)),
      );
      addTearDown(counted.close);
      await addBook(counted);
      final many = LedgerStore(counted, now: () => clock);
      await many.applySnapshot(book, [
        for (var i = 1; i <= 60; i++) created(i, credit(100), at: i),
      ]);
      Future<int> cost(int limit) async {
        asked.clear();
        expect(await many.sendable(limit: limit), hasLength(limit));
        return asked.length;
      }

      await many.save(book, changed(101, 1, const EntryPatch(note: 'x')));
      final one = await cost(1);
      for (var i = 2; i <= 60; i++) {
        await many.save(book, changed(100 + i, i, const EntryPatch(note: 'x')));
      }
      expect(await cost(60), one);
      expect(one, lessThanOrEqualTo(2));
    },
  );

  test('news of a closed book is added, and only what fits', () async {
    // Without a complete copy there is nothing to add to.
    expect(await store.newestTime(book), isNull);
    await store.acceptNewer(book, [created(1, credit(500), at: 10)]);
    expect(await balance(), isNull);

    final first = created(1, credit(500), at: 10);
    await store.applySnapshot(book, [first]);
    expect(await store.newestTime(book), const ServerTime(10, 0));
    final second = created(2, debit(200), at: 20);
    await store.acceptNewer(book, [first, second]);
    await store.acceptNewer(book, [second]);
    expect(await confirmedBalance(), 300);
    expect(await store.newestTime(book), const ServerTime(20, 0));

    // A change of an entry that this device does not know proves nothing. The sums stay,
    // and opening the book brings everything.
    final stranger = changed(4, 3, EntryPatch(money: credit(9)), at: 30);
    await store.acceptNewer(book, [stranger]);
    expect(await confirmedBalance(), 300);
    expect((await store.watchReplica(book).first).needsRepair, isFalse);
    expect(await store.matchesReplay(book), isTrue);
  });

  test('categories are kept per book, and go when access ends', () async {
    const tea = Category('Tea', tone: 30, upper: 'Food', sign: 'coffee');
    const loud = Category('TEA', tone: 30, limitMinor: 100);
    await store.saveCategories(book, keep: [tea]);
    await store.saveCategories(book, keep: [loud]);
    // Written differently, it is still the same one. What it no longer has is
    // gone.
    expect(await store.watchCategories(book).first, [loud]);
    expect(await store.watchCategories('f' * 32).first, isEmpty);
    await expectLater(
      store.saveCategories('f' * 32, keep: [tea]),
      throwsA(isA<SaveFailure>()),
    );
    await store.saveCategories(book, gone: [tea]);
    expect(await store.watchCategories(book).first, isEmpty);
    await store.saveCategories(book, keep: [tea]);
    await store.seal(book);
    expect(await store.watchCategories(book).first, isEmpty);
  });

  test('categories change together or not at all', () async {
    const food = Category('Food', tone: 12);
    const lunch = Category('Food › Lunch', tone: 31, upper: 'Food');
    const wrong = Category('', tone: 32);
    await store.saveCategories(book, keep: [lunch]);
    await expectLater(
      store.saveCategories(book, keep: [food.removed, wrong], gone: [lunch]),
      failsWith(SaveProblem.invalid),
    );
    expect(await store.watchCategories(book).first, [lunch]);
    await store.saveCategories(book, keep: [food.removed], gone: [lunch]);
    final kept = (await store.watchCategories(book).first).single;
    expect(kept, food.removed);
    expect(kept.hidden, isTrue);
  });

  test(
    '“send again” on any change of an entry sends all of them, in order',
    () async {
      for (final pressed in [1, 2, 3]) {
        await db.delete(db.outbox).go();
        await store.applySnapshot(book, const []);
        await store.save(book, created(1, credit(100)));
        await store.save(book, changed(2, 1, EntryPatch(money: credit(200))));
        await store.save(
          book,
          changed(3, 1, const EntryPatch(note: 'x'), base: 2),
        );
        await store.save(book, created(4, credit(7)));
        await store.seal(book);
        await store.applySnapshot(book, const []);
        expect(await balance(), 0);

        await store.resume((await pending(pressed)).sequence);
        expect(await balance(), 200, reason: 'pressed $pressed');
        expect(
          [for (final c in await store.sendable()) c.event.opId],
          [opId(1)],
          reason: 'the parent goes first',
        );
        expect((await pending(3)).state, OutboxState.queued);
        expect((await pending(4)).state, OutboxState.blocked);
        expect(await store.matchesReplay(book), isTrue);
      }
    },
  );

  test('“send again” cannot revive what builds on a refused change', () async {
    await store.applySnapshot(book, const []);
    await store.save(book, created(1, credit(100)));
    await store.save(book, changed(2, 1, const EntryPatch(note: 'x')));
    await store.setAside(
      (await pending(1)).sequence,
      OutboxState.rejected,
      OutboxReason.refused,
    );
    await expectLater(
      store.resume((await pending(2)).sequence),
      failsWith(SaveProblem.invalid),
    );
    expect((await pending(2)).state, OutboxState.blocked);
    expect(await balance(), 0);
  });

  test('a different event under my ID is never overwritten', () async {
    await store.applySnapshot(book, const []);
    await store.save(book, created(1, credit(500)));
    await store.applySnapshot(book, [created(1, credit(900), at: 1)]);
    expect(await balance(), 900);
    expect((await pending(1)).reason, OutboxReason.mismatch);
    expect((await pending(1)).event.patch.money, credit(500));
  });

  test(
    'an incomplete or altered history withholds the total until repaired',
    () async {
      final log = [
        created(1, credit(1000), at: 1),
        created(2, debit(300), at: 2),
      ];
      await store.applySnapshot(book, log);
      for (final (name, bad) in [
        ('missing event', [log.first]),
        ('altered event', [log.first, created(2, debit(301), at: 2)]),
        (
          'orphan edit',
          [...log, changed(9, 8, const EntryPatch(note: 'x'), at: 3)],
        ),
      ]) {
        expect(await store.applySnapshot(book, bad), isFalse, reason: name);
        expect(await store.watchSums(book).first, isNull, reason: name);
        expect(await db.select(db.acceptedEvents).get(), hasLength(2));
        await expectLater(
          store.save(book, created(5, credit(1))),
          failsWith(SaveProblem.needsRepair),
        );
        expect(await store.applySnapshot(book, log), isTrue);
        expect(await balance(), 700, reason: name);
      }
    },
  );

  test('odd text from another app never hides the totals', () async {
    EntryEvent withText(int id, {String? category, String? note}) => EntryEvent(
      opId: opId(id),
      entryId: opId(id),
      baseId: '',
      kind: EventKind.create,
      patch: EntryPatch(
        money: credit(100),
        category: category ?? 'Food',
        paymentMode: PaymentMode.cash,
        note: note ?? '',
        occurredAtMicros: 0,
      ),
      createdBy: 'b',
      updatedBy: 'b',
      updatedAt: ServerTime(id, 0),
    );
    expect(
      await store.applySnapshot(book, [
        withText(1, category: ' '),
        withText(2, category: '😀' * 60),
        withText(3, note: '😀' * 500),
      ]),
      isTrue,
    );
    expect(await balance(), 300);
    // This app still never creates such text itself.
    for (final patch in [
      const EntryPatch(category: '  '),
      EntryPatch(category: 'x' * 61),
      EntryPatch(note: 'x' * 501),
    ]) {
      await expectLater(
        store.save(book, changed(9, 1, patch, creator: 'b')),
        failsWith(SaveProblem.invalid),
      );
    }
  });

  test('an event still being sent is not reported as missing', () async {
    final root = created(1, credit(5), at: 1);
    await store.applySnapshot(book, [root]);
    expect(
      await store.applySnapshot(book, const [], present: {opId(1)}),
      isTrue,
    );
  });

  test('the history lists every change with what is in effect', () async {
    await store.applySnapshot(book, [
      created(1, debit(100), at: 1),
      changed(2, 1, EntryPatch(money: debit(200)), at: 2, by: 'b'),
    ]);
    await store.save(
      book,
      changed(3, 1, const EntryPatch(note: 'mine'), base: 2),
    );
    final detail = (await store.watchEntry(book, opId(1)).first)!;
    expect(detail.history.map((h) => h.event.opId), [
      opId(1),
      opId(2),
      opId(3),
    ]);
    expect(detail.history[1].inEffect, {EntryField.money});
    expect(detail.history[0].replaced, {EntryField.money, EntryField.note});
    expect(detail.history[2].event.isConfirmed, isFalse);
  });

  test(
    '300 random sessions: stored totals always equal a full replay',
    () async {
      for (var seed = 0; seed < 300; seed++) {
        final random = Random(seed);
        await db.delete(db.books).go();
        await db.delete(db.acceptedEvents).go();
        await db.delete(db.entryViews).go();
        await db.delete(db.bookTotals).go();
        await db.delete(db.outbox).go();
        await addBook(db);
        await store.applySnapshot(book, const []);
        final server = <EntryEvent>[];
        var id = 1;
        var time = 1;
        for (var step = 0; step < 14; step++) {
          final items = (await store.watchEntries(book).first)
              .where((e) => !e.deleted)
              .toList();
          final waiting = await store.watchPending().first;
          final money = Money(
            Direction.values[random.nextInt(2)],
            1 + random.nextInt(100000),
          );
          final target = items.isEmpty
              ? null
              : items[random.nextInt(items.length)];
          int number(String op) => int.parse(op, radix: 16);
          switch (random.nextInt(6)) {
            case 0 || 1:
              await store.save(book, created(id++, money));
            case 2 when target != null:
              await store.save(
                book,
                changed(
                  id++,
                  number(target.entryId),
                  random.nextBool()
                      ? EntryPatch(money: money)
                      : EntryPatch(note: 'n$step'),
                  base: number(target.latestBaseId),
                ),
              );
            case 3 when target != null:
              await store.save(
                book,
                removed(
                  id++,
                  number(target.entryId),
                  base: number(target.latestBaseId),
                ),
              );
            case 4 when waiting.any((c) => c.state.isLive):
              final ready = await store.sendable(limit: 50);
              final change = ready[random.nextInt(ready.length)];
              if (random.nextInt(4) == 0) {
                await store.setAside(
                  change.sequence,
                  OutboxState.rejected,
                  OutboxReason.refused,
                );
              } else {
                final done = change.event.confirmedAt(ServerTime(time++, 0));
                server.add(done);
                if (random.nextBool()) {
                  await store.acceptOne(book, done);
                } else {
                  await store.applySnapshot(book, [...server]..shuffle(random));
                }
              }
            default:
              // Someone else changes something this device may be editing.
              if (server.isEmpty) continue;
              final base = server[random.nextInt(server.length)];
              if (base.kind == EventKind.delete) continue;
              server.add(
                changed(
                  1000000 + id++,
                  number(base.entryId),
                  EntryPatch(money: money),
                  base: number(base.opId),
                  by: 'b',
                  at: time++,
                ),
              );
              expect(await store.applySnapshot(book, server), isTrue);
          }
          expect(
            await store.matchesReplay(book),
            isTrue,
            reason: 'seed $seed step $step',
          );
        }
        final truth = oracle(server);
        expect(
          await confirmedBalance(),
          (truth.income - truth.expense).toInt(),
          reason: 'seed $seed',
        );
      }
    },
  );
}
