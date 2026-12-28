import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/domain/place.dart';
import 'package:paisabook/domain/reducer.dart';

import '../support/entry_fixtures.dart';

void main() {
  void matchesOracle(List<EntryEvent> log, {String? reason}) {
    final actual = replay(log);
    final expected = oracle(log);
    expect(actual.totals.income, expected.income, reason: reason);
    expect(actual.totals.expense, expected.expense, reason: reason);
    expect(
      {
        for (final e in actual.entries.values)
          if (!e.isDeleted) e.entryId: describe(e.values),
      },
      expected.live,
      reason: reason,
    );
  }

  test('the worked example gives the balances in the plan', () {
    final log = <EntryEvent>[
      created(1, credit(100000), at: 1),
      created(2, debit(20000), at: 2),
    ];
    void balance(int paise) {
      expect(replay(log).totals.balance, BigInt.from(paise));
      expect(
        replay(log.reversed.followedBy(log)).totals.balance.toInt(),
        paise,
      );
      matchesOracle(log);
    }

    balance(80000);
    log.addAll([
      created(3, credit(50000), by: 'b', at: 3),
      changed(4, 2, const EntryPatch(note: 'Lunch'), by: 'b', at: 4),
      created(5, debit(7550), at: 5),
      changed(6, 2, EntryPatch(money: debit(25000)), at: 6),
    ]);
    balance(117450);
    expect(replay(log).entries[opId(2)]!.values.note, 'Lunch');
    log.addAll([
      changed(7, 2, EntryPatch(money: debit(26000)), base: 6, at: 7),
      changed(8, 2, EntryPatch(money: debit(30000)), base: 6, by: 'b', at: 8),
    ]);
    balance(112450);
    log.addAll([
      removed(9, 2, base: 8, at: 9),
      changed(10, 2, EntryPatch(money: debit(40000)), base: 8, by: 'b', at: 10),
    ]);
    balance(142450);

    final history = buildHistory(log.where((e) => e.entryId == opId(2)));
    expect(history, hasLength(7));
    expect(history.last.event.patch.money, debit(40000));
    expect(history.last.hiddenByDelete, isTrue);
    expect(history.where((h) => h.competed), hasLength(4));
  });

  test('2,000 random logs agree with a separate calculation in any order', () {
    for (var seed = 0; seed < 2000; seed++) {
      final random = Random(seed);
      final log = <EntryEvent>[];
      var next = 1;
      final versions = <int, List<int>>{};
      for (var i = 0; i < 24; i++) {
        final id = next++;
        // Few distinct times, so ties are common.
        final at = 10 + random.nextInt(6);
        final money = Money(
          Direction.values[random.nextInt(2)],
          1 + random.nextInt(maxAmountMinor.clamp(1, 1 << 31)),
        );
        if (versions.isEmpty || random.nextInt(4) == 0) {
          versions[id] = [id];
          log.add(created(id, money, at: at));
          continue;
        }
        final entry = versions.keys.elementAt(random.nextInt(versions.length));
        final bases = versions[entry]!;
        final base = bases[random.nextInt(bases.length)];
        if (random.nextInt(8) == 0) {
          log.add(removed(id, entry, base: base, at: at));
          continue;
        }
        bases.add(id);
        log.add(
          changed(
            id,
            entry,
            switch (random.nextInt(4)) {
              0 => EntryPatch(
                money: money,
                place: random.nextBool()
                    ? null
                    : Place(latE6: id, lngE6: -id, accuracyM: 5),
              ),
              1 => EntryPatch(note: 'n$id'),
              2 => EntryPatch(category: 'c$id', money: money),
              _ => EntryPatch(
                paymentMode: PaymentMode.values[random.nextInt(5)],
                occurredAtMicros: id,
              ),
            },
            base: base,
            at: at,
            nanos: random.nextInt(2),
          ),
        );
      }
      final shuffled = [...log, ...log.take(8)]..shuffle(random);
      matchesOracle(shuffled, reason: 'seed $seed');
      final a = replay(log);
      final b = replay(shuffled);
      expect(b.totals, a.totals, reason: 'seed $seed');
      for (final id in a.entries.keys) {
        expect(b.entries[id]!.winners, a.entries[id]!.winners);
        expect(b.entries[id]!.latestBaseId, a.entries[id]!.latestBaseId);
        expect(b.entries[id]!.deletedBy, a.entries[id]!.deletedBy);
      }
    }
  });

  test('equal times are settled by operation ID, nanoseconds before that', () {
    final root = created(1, debit(100), at: 1);
    final low = changed(2, 1, const EntryPatch(note: 'low'), at: 5);
    final high = changed(3, 1, const EntryPatch(note: 'high'), at: 5);
    expect(reduceEntry([high, low, root])!.values.note, 'high');
    final later = changed(
      2,
      1,
      const EntryPatch(note: 'nano'),
      at: 5,
      nanos: 1,
    );
    expect(reduceEntry([high, later, root])!.values.note, 'nano');
  });

  test('changing direction moves the amount once', () {
    final root = created(1, debit(500), at: 1);
    final flip = changed(2, 1, EntryPatch(money: credit(500)), at: 2);
    expect(replay([root, flip]).totals, Totals(BigInt.from(500), BigInt.zero));
  });

  test('pending changes apply last, once, and in the order made', () {
    final root = created(1, debit(500), at: 1);
    final first = changed(9, 1, EntryPatch(money: debit(600)));
    final second = changed(2, 1, EntryPatch(money: debit(700)), base: 9);
    final state = reduceEntry([root], [first, second])!;
    expect(state.values.money, debit(700));
    expect(state.latestBaseId, opId(2));
    expect(state.pendingCount, 2);
    // The server's copy arrives while the local one is still listed.
    final echoed = reduceEntry(
      [root, first.confirmedAt(const ServerTime(9, 0))],
      [first, second],
    )!;
    expect(echoed.values.money, debit(700));
    expect(echoed.pendingCount, 1);
    final gone = removed(4, 1, base: 2);
    expect(
      contribution(reduceEntry([root], [first, second, gone])),
      Totals.zero,
    );
  });

  test('histories that do not fit together are refused', () {
    final root = created(1, debit(500), at: 1);
    final cases = <String, List<EntryEvent>>{
      'no root': [changed(2, 1, const EntryPatch(note: 'x'), at: 2)],
      'unknown base': [
        root,
        changed(3, 1, const EntryPatch(note: 'x'), base: 2, at: 2),
      ],
      'based on a delete': [
        root,
        removed(2, 1, at: 2),
        changed(3, 1, const EntryPatch(note: 'x'), base: 2, at: 3),
      ],
      'different creator': [
        root,
        changed(2, 1, const EntryPatch(note: 'x'), creator: 'b', at: 2),
      ],
      'confirmed change to an unconfirmed entry': [
        created(1, debit(500)),
        changed(2, 1, const EntryPatch(note: 'x'), at: 2),
      ],
      'empty edit': [root, changed(2, 1, EntryPatch.empty, at: 2)],
    };
    cases.forEach((name, log) {
      expect(
        () => reduceEntry(
          log.where((e) => e.isConfirmed),
          log.where((e) => !e.isConfirmed),
        ),
        throwsA(isA<HistoryException>()),
        reason: name,
      );
    });
  });

  test('an event keeps its exact content through storage', () {
    final event = changed(
      2,
      1,
      EntryPatch(money: credit(maxAmountMinor), note: 'Chai “hot” ☕\n'),
      at: 5,
    );
    final copy = EntryEvent.fromPayload(
      event.opId,
      event.payload,
      event.updatedAt,
    );
    expect(copy.patch, event.patch);
    expect(copy.payload, event.payload);
    expect('$event', isNot(contains('Chai')));
  });

  test('amounts and dates outside the limits are never valid', () {
    bool ok(EntryPatch p) => changed(2, 1, p).isValid;
    expect(ok(EntryPatch(money: debit(0))), isFalse);
    expect(ok(EntryPatch(money: debit(maxAmountMinor + 1))), isFalse);
    expect(ok(EntryPatch(money: debit(maxAmountMinor))), isTrue);
    expect(ok(EntryPatch(occurredAtMicros: minOccurredAtMicros)), isTrue);
    expect(ok(EntryPatch(occurredAtMicros: minOccurredAtMicros - 1)), isFalse);
    expect(ok(EntryPatch(occurredAtMicros: maxOccurredAtMicros - 1)), isTrue);
    expect(ok(EntryPatch(occurredAtMicros: maxOccurredAtMicros)), isFalse);
    expect(ok(const EntryPatch(category: '')), isFalse);
  });

  test('typed text has stricter limits than text already on the server', () {
    for (final (patch, typed) in [
      (const EntryPatch(category: '  '), false),
      (EntryPatch(category: 'x' * 60), true),
      (EntryPatch(category: 'x' * 61), false),
      (EntryPatch(note: 'x' * 500), true),
      (EntryPatch(note: 'x' * 501), false),
    ]) {
      expect(patch.isValidInput, typed);
      expect(changed(2, 1, patch).isValid, isTrue);
    }
  });

  test('only changed fields are sent', () {
    final before = full(debit(100), note: 'a');
    final after = full(debit(100), note: 'b');
    expect(after.changedFrom(before).fields, {EntryField.note});
    expect(before.changedFrom(before).isEmpty, isTrue);
  });
}
