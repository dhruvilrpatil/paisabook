import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/data/local/app_database.dart';
import 'package:paisabook/data/local/ledger_store.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/domain/pending_change.dart';
import 'package:paisabook/domain/sync_status.dart';
import 'package:paisabook/sync/book_feed.dart';
import 'package:paisabook/sync/outbox_worker.dart';

import '../support/entry_fixtures.dart';
import '../support/fake_server.dart';

final book = 'b' * 32;

class CountingStore extends LedgerStore {
  CountingStore(super.db);

  int looks = 0;

  @override
  Future<DateTime?> nextRetry() {
    looks++;
    return super.nextRetry();
  }
}

/// A phone: its own database, connection and worker.
class Phone {
  Phone(this.server, this.uid, {this.echoWait = Duration.zero})
    : device = FakeDevice(server, uid);

  final FakeServer server;
  final String uid;
  final FakeDevice device;
  final Duration echoWait;
  final db = AppDatabase(NativeDatabase.memory());
  late final store = CountingStore(db);
  final errors = <Object>[];
  final feed = <FeedState>[];
  var renewals = 0;
  late final OutboxWorker worker = OutboxWorker(
    store,
    device,
    renewToken: () async => renewals++,
    random: Random(1),
    echoWait: echoWait,
    onError: errors.add,
  );

  Future<void> open({String role = 'editor', bool listen = true}) async {
    server.setRole(uid, role);
    await db
        .into(db.books)
        .insert(
          BooksCompanion.insert(
            ledgerId: book,
            kind: 'group',
            name: 'Trip',
            ownerUid: 'a',
            role: role,
            active: true,
          ),
        );
    if (listen) {
      BookFeed(
        store,
        device,
        patience: const Duration(milliseconds: 30),
      ).run(book).listen(feed.add, onError: errors.add);
    } else {
      await store.applySnapshot(book, server.events.values.toList());
    }
    worker.start();
    await settle();
  }

  Future<void> save(EntryEvent event) async {
    await store.save(book, event);
    worker.kick();
  }

  Future<List<PendingChange>> outbox() => store.watchPending().first;

  Future<int> balance() async =>
      (await store.watchSums(book).first)!.provisional.balance.toInt();

  Future<void> close() async {
    worker.stop();
    await db.close();
  }
}

Future<void> settle([int ms = 60]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

Future<void> until(Future<bool> Function() test, {int seconds = 8}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (!await test()) {
    if (DateTime.now().isAfter(end)) fail('timed out');
    await settle(20);
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late FakeServer server;
  final phones = <Phone>[];

  Phone phone(String uid, {Duration echoWait = Duration.zero}) {
    final created = Phone(server, uid, echoWait: echoWait);
    phones.add(created);
    return created;
  }

  setUp(() => server = FakeServer());
  tearDown(() async {
    for (final p in phones) {
      await p.close();
    }
    phones.clear();
  });

  test('parents go before children, each exactly once', () async {
    final a = phone('a');
    await a.open();
    a.device.connect(value: false);
    await a.save(created(1, debit(100)));
    await a.save(changed(2, 1, EntryPatch(money: debit(200))));
    await a.save(changed(3, 1, EntryPatch(money: debit(300)), base: 2));
    await a.save(removed(4, 1, base: 3));
    await settle();
    expect(a.device.sent, [opId(1)], reason: 'children wait for the parent');
    expect(await a.balance(), 0);
    a.device.connect(value: true);
    await until(() async => (await a.outbox()).isEmpty);
    expect(a.device.sent, [for (var i = 1; i <= 4; i++) opId(i)]);
    expect(server.events, hasLength(4));
    expect(await a.balance(), 0);
    expect(a.errors, isEmpty);
  });

  test('at most four independent entries are in flight', () async {
    final a = phone('a');
    await a.open();
    a.device.connect(value: false);
    for (var i = 1; i <= 9; i++) {
      await a.save(created(i, credit(i)));
    }
    await settle();
    expect(a.device.sent, hasLength(4));
    a.device.connect(value: true);
    await until(() async => (await a.outbox()).isEmpty);
    expect(server.events, hasLength(9));
    expect(await a.balance(), 45);
  });

  test(
    'a network failure keeps the ID and the total, then goes through',
    () async {
      final a = phone('a');
      await a.open();
      a.device.sendProblem = RemoteProblem.offline;
      await a.save(created(1, credit(500)));
      await settle();
      expect((await a.outbox()).single.state, OutboxState.retryWait);
      expect(await a.balance(), 500);
      a.device.sendProblem = null;
      a.worker.connectionReturned();
      await until(() async => (await a.outbox()).isEmpty);
      expect(server.events.keys, [opId(1)]);
      expect(await a.balance(), 500);
    },
  );

  test('the daily limit waits far longer and ignores reconnections', () async {
    final a = phone('a');
    await a.open();
    a.device.sendProblem = RemoteProblem.quota;
    await a.save(created(1, credit(500)));
    await settle();
    expect((await a.outbox()).single.reason, OutboxReason.quota);
    final wait = (await a.store.nextRetry())!.difference(DateTime.now());
    expect(wait, greaterThan(const Duration(minutes: 2)));
    a.worker.connectionReturned();
    await settle();
    expect(a.device.sent, hasLength(1));
    expect(await a.balance(), 500);
  });

  test('a refusal is believed only after a new token and a check', () async {
    final a = phone('a');
    await a.open();
    a.device.connect(value: false);
    await a.save(created(1, credit(500)));
    await a.save(changed(2, 1, EntryPatch(money: credit(900))));
    await settle();
    server.setRole('a', 'viewer');
    a.device.connect(value: true);
    await until(
      () async => (await a.outbox()).first.state == OutboxState.rejected,
    );
    expect(a.renewals, 1);
    final rows = await a.outbox();
    expect(rows.map((r) => r.reason), [
      OutboxReason.refused,
      OutboxReason.dependsOnOther,
    ]);
    expect(rows.last.event.patch.money, credit(900), reason: 'input is kept');
    expect(await a.balance(), 0);
    expect(server.events, isEmpty);
  });

  test('an expired token recovers by itself', () async {
    final a = phone('a');
    await a.open();
    a.device.sendProblem = RemoteProblem.denied;
    await a.save(created(1, credit(500)));
    await until(() async => a.renewals == 1);
    a.device.sendProblem = null;
    await until(() async => (await a.outbox()).isEmpty);
    expect(await a.balance(), 500);
  });

  test('a duplicate refusal for something already stored is success', () async {
    final a = phone('a');
    await a.open(listen: false);
    final event = created(1, credit(500));
    server.write('a', event);
    await a.save(event);
    await until(() async => (await a.outbox()).isEmpty);
    expect(server.events, hasLength(1));
    expect(await a.balance(), 500);
  });

  test('lost access seals the change instead of rejecting it', () async {
    final a = phone('a');
    await a.open(listen: false);
    server.setRole('a', null);
    await a.save(created(1, credit(500)));
    await until(
      () async => (await a.outbox()).single.state == OutboxState.blocked,
    );
    expect((await a.outbox()).single.reason, OutboxReason.access);
    expect(await a.balance(), 0);
  });

  test('an unreachable check is not taken as “absent”', () async {
    final a = phone('a');
    await a.open(listen: false);
    a.device.fetchProblem = RemoteProblem.offline;
    await a.save(created(1, credit(500)));
    await settle();
    expect(server.events, hasLength(1));
    expect((await a.outbox()).single.state, OutboxState.submitted);
    expect(a.device.sent, hasLength(1), reason: 'not sent again');
    a.device.fetchProblem = null;
    await until(() async => (await a.outbox()).isEmpty);
    expect(a.device.sent, hasLength(1));
  });

  test('a chain of edits does not pause between confirmations', () async {
    // The open book's own listener reports each one straight away.
    final a = phone('a', echoWait: const Duration(seconds: 2));
    await a.open();
    a.device.connect(value: false);
    await a.save(created(1, debit(100)));
    for (var i = 2; i <= 5; i++) {
      await a.save(
        changed(i, 1, EntryPatch(money: debit(i * 100)), base: i - 1),
      );
    }
    a.device.connect(value: true);
    final clock = Stopwatch()..start();
    await until(() async => (await a.outbox()).isEmpty);
    expect(clock.elapsed, lessThan(const Duration(seconds: 2)));
    expect(a.device.fetches, 0, reason: 'nothing had to be fetched');
    expect(await a.balance(), -500);
  });

  test('waiting with a full queue does not spin', () async {
    final a = phone('a');
    await a.open();
    a.device.sendProblem = RemoteProblem.offline;
    await a.save(created(1, credit(1)));
    await until(
      () async => (await a.outbox()).first.state == OutboxState.retryWait,
    );
    // Four more hang, so the first cannot go even once it is due.
    a.device.sendProblem = null;
    a.device.connect(value: false);
    for (var i = 2; i <= 5; i++) {
      await a.save(created(i, credit(1)));
    }
    await until(
      () async => (await a.store.nextRetry())!.isBefore(DateTime.now()),
    );
    final before = a.store.looks;
    await settle(1000);
    expect(a.store.looks - before, lessThan(4));
    a.device.connect(value: true);
    await until(() async => (await a.outbox()).isEmpty);
    expect(server.events, hasLength(5));
  });

  test('stopping sends nothing more', () async {
    final a = phone('a');
    await a.open();
    a.device.connect(value: false);
    await a.save(created(1, credit(500)));
    await a.save(changed(2, 1, const EntryPatch(note: 'x')));
    await settle();
    a.worker.stop();
    a.device.connect(value: true);
    await settle();
    expect(a.device.sent, [opId(1)]);
    expect((await a.outbox()).last.state, OutboxState.queued);
  });

  test('the feed tells connecting, offline and live apart', () async {
    final a = phone('a');
    a.device.online = false;
    await a.open();
    expect(a.feed.first, FeedState.connecting);
    await settle();
    expect(a.feed.last, FeedState.offline);
    expect((await a.store.watchReplica(book).first).downloaded, isFalse);
    a.device.connect(value: true);
    await settle();
    expect(a.feed.last, FeedState.live);
    expect((await a.store.watchReplica(book).first).downloaded, isTrue);
  });

  test('saving while offline does not flicker back to “connecting”', () async {
    server.setRole('a', 'editor');
    final a = phone('a');
    await a.open();
    a.device.connect(value: false);
    await settle(100);
    expect(a.feed.last, FeedState.offline);
    final seen = a.feed.length;
    // The library repeats its cached copy after every local change.
    a.device.connect(value: false);
    await settle(100);
    expect(a.feed.skip(seen), isEmpty);
  });

  test(
    'an edit of my entry that arrives before my own reply is no alarm',
    () async {
      server.setRole('b', 'editor');
      final a = phone('a');
      await a.open();
      await a.save(created(1, credit(500)));
      await until(() async => (await a.outbox()).isEmpty);

      // The next entry reaches the server, but the answer is lost.
      final mine = created(2, credit(70));
      a.device.stillSending.add(mine);
      a.device.fetchProblem = RemoteProblem.offline;
      await a.store.save(book, mine);
      server.write('a', mine);
      // Someone else has already seen it and changed it.
      server.write('b', changed(3, 2, EntryPatch(money: credit(90)), by: 'b'));
      await settle();
      expect((await a.store.watchReplica(book).first).needsRepair, isFalse);
      expect(await a.balance(), 570, reason: 'still the last checked version');
      expect(a.feed.last, FeedState.sending);

      a.device.stillSending.clear();
      a.device.connect(value: true);
      await until(() async => (await a.outbox()).isEmpty);
      expect(await a.balance(), 590);
      expect(await a.store.matchesReplay(book), isTrue);
    },
  );

  test('a first download waits until nothing is still being sent', () async {
    server
      ..setRole('a', 'editor')
      ..write('a', created(1, credit(5)));
    final a = phone('a');
    // Left over from an earlier run and not yet answered.
    final leftover = changed(2, 1, const EntryPatch(note: 'x'));
    a.device.stillSending.add(leftover);
    await a.open();
    expect(a.feed.last, FeedState.sending);
    expect((await a.store.watchReplica(book).first).downloaded, isFalse);
    a.device.stillSending.clear();
    a.device.connect(value: true);
    await settle();
    expect(a.feed.last, FeedState.live);
    expect((await a.store.watchReplica(book).first).downloaded, isTrue);
  });

  test('a cache-only snapshot never removes anything', () async {
    server.setRole('a', 'editor');
    server.write('a', created(1, credit(5)));
    final a = phone('a');
    await a.open();
    expect(await a.balance(), 5);
    a.device.connect(value: false);
    await settle();
    expect(await a.balance(), 5);
    expect((await a.store.watchReplica(book).first).needsRepair, isFalse);
  });

  for (final firstBack in ['a', 'b']) {
    test('worked example on three phones, $firstBack back first', () async {
      server.setRole('a', 'admin');
      server.write('a', created(1, credit(100000)));
      server.write('a', created(2, debit(20000)));
      final a = phone('a');
      final b = phone('b');
      final c = phone('c');
      await a.open(role: 'admin');
      await b.open();
      await c.open(role: 'viewer');
      final order = firstBack == 'a' ? [a, b] : [b, a];

      Future<void> round(
        List<EntryEvent> fromA,
        List<EntryEvent> fromB, {
        List<Phone>? back,
      }) async {
        a.device.connect(value: false);
        b.device.connect(value: false);
        for (final e in fromA) {
          await a.save(e);
        }
        for (final e in fromB) {
          await b.save(e);
        }
        for (final p in back ?? order) {
          p.device.connect(value: true);
          await until(() async => (await p.outbox()).isEmpty);
        }
        await until(() async {
          final truth = oracle(server.events.values);
          final expected = (truth.income - truth.expense).toInt();
          return await a.balance() == expected &&
              await b.balance() == expected &&
              await c.balance() == expected;
        });
        for (final p in [a, b, c]) {
          expect(await p.store.matchesReplay(book), isTrue);
          expect(
            await p.db.select(p.db.acceptedEvents).get(),
            hasLength(server.events.length),
          );
        }
      }

      expect(await c.balance(), 80000);
      await round(
        [
          created(5, debit(7550)),
          changed(6, 2, EntryPatch(money: debit(25000))),
        ],
        [
          created(3, credit(50000), by: 'b'),
          changed(4, 2, const EntryPatch(note: 'Lunch'), by: 'b'),
        ],
      );
      expect(await c.balance(), 117450);
      // Whoever arrives last wins, so these two rounds fix the order.
      await round(
        [changed(7, 2, EntryPatch(money: debit(26000)), base: 6)],
        [changed(8, 2, EntryPatch(money: debit(30000)), base: 6, by: 'b')],
        back: [a, b],
      );
      expect(await c.balance(), 112450);
      await round(
        [removed(9, 2, base: 8)],
        [changed(10, 2, EntryPatch(money: debit(40000)), base: 8, by: 'b')],
        back: order,
      );
      expect(await c.balance(), 142450);
      expect(server.events, hasLength(10));
      final history = (await c.store.watchEntry(book, opId(2)).first)!.history;
      expect(history.any((h) => h.event.patch.money == debit(40000)), isTrue);
      expect(history.any((h) => h.event.patch.note == 'Lunch'), isTrue);
      expect([...a.errors, ...b.errors, ...c.errors], isEmpty);
    });
  }
}
