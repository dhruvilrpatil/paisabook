import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/data/remote/event_codec.dart';
import 'package:paisabook/data/remote/firestore_support.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/place.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/domain/reducer.dart';

import '../support/entry_fixtures.dart';

Map<String, dynamic> stored(EntryEvent event) => {
  ...encodeEvent(event),
  'updated_at': Timestamp(1700000000, 123456000),
};

void main() {
  test('an event survives the trip to the server and back exactly', () {
    for (final occurred in [
      DateTime.utc(1900),
      DateTime.utc(1969, 12, 31, 23, 59, 59, 999, 999),
      DateTime.utc(1970),
      DateTime.utc(2026, 12, 22, 9, 30, 15, 123, 456),
      DateTime.utc(2199, 12, 31, 23, 59, 59, 999, 999),
    ]) {
      final event = EntryEvent.create(
        opId: opId(1),
        actor: 'a',
        patch: EntryPatch(
          money: credit(999999999999),
          category: 'Rent',
          paymentMode: PaymentMode.bank,
          note: '',
          occurredAtMicros: occurred.microsecondsSinceEpoch,
        ),
      );
      final back = decodeEvent(event.opId, stored(event));
      expect(back.payload, event.payload, reason: '$occurred');
      expect(back.updatedAt, const ServerTime(1700000000, 123456000));
    }
    final placed = changed(
      4,
      1,
      EntryPatch(place: Place.measured(-15.2993264, 74.1239961, 12)),
    );
    expect((encodeEvent(placed)['patch'] as Map)['place'], {
      'lat_e6': -15299326,
      'lng_e6': 74123996,
      'accuracy_m': 12,
    });
    expect(decodeEvent(placed.opId, stored(placed)).payload, placed.payload);
    final edit = changed(2, 1, const EntryPatch(note: 'only this'));
    expect((encodeEvent(edit)['patch'] as Map).keys, ['note']);
    expect(decodeEvent(edit.opId, stored(edit)).payload, edit.payload);
    final gone = removed(3, 1);
    expect(encodeEvent(gone)['patch'], isEmpty);
    expect(decodeEvent(gone.opId, stored(gone)).payload, gone.payload);
  });

  test('text the server accepts is never called damaged', () {
    // The Rules only ask for one character, and count length their own way.
    for (final (field, text) in [
      ('category', ' '),
      ('category', '😀' * 60),
      ('note', '😀' * 500),
      ('note', '   '),
    ]) {
      final data = stored(created(1, debit(100)));
      (data['patch'] as Map<String, dynamic>)[field] = text;
      expect(decodeEvent(opId(1), data).patch.money, debit(100), reason: field);
    }
  });

  test('anything that could change a total is refused, not guessed', () {
    final good = stored(created(1, debit(100)));
    Map<String, dynamic> without(String key) => {...good}..remove(key);
    Map<String, dynamic> withPatch(String key, Object? value) => {
      ...good,
      'patch': {...good['patch'] as Map<String, dynamic>, key: value},
    };
    for (final (name, data) in <(String, Map<String, dynamic>?)>[
      ('no document', null),
      ('no time yet', {...good, 'updated_at': null}),
      ('no creator', without('created_by')),
      ('unknown kind', {...good, 'kind': 'restore'}),
      ('missing amount', withPatch('money', {'direction': 'debit'})),
      ('half a place', withPatch('place', {'lat_e6': 1, 'lng_e6': 1})),
      (
        'a place that is not on earth',
        withPatch('place', {'lat_e6': 91000000, 'lng_e6': 1, 'accuracy_m': 1}),
      ),
      (
        'fractional amount',
        withPatch('money', {'direction': 'debit', 'amount_minor': 1.5}),
      ),
      (
        'zero amount',
        withPatch('money', {'direction': 'debit', 'amount_minor': 0}),
      ),
      (
        'unknown direction',
        withPatch('money', {'direction': 'gift', 'amount_minor': 1}),
      ),
      ('wrong entry', {...good, 'entry_id': opId(9)}),
      ('empty category', withPatch('category', '')),
      ('date as text', withPatch('occurred_at', '2026-12-22')),
    ]) {
      expect(
        () => decodeEvent(opId(1), data),
        throwsA(isA<HistoryException>()),
        reason: name,
      );
    }
  });

  test('server errors are sorted by what the app should do next', () {
    RemoteProblem problem(String code) =>
        remoteFailure(FirebaseException(plugin: 'cloud_firestore', code: code))
            .problem;
    expect(problem('permission-denied'), RemoteProblem.denied);
    // An expired sign-in: renew it, then ask again, exactly like a refusal.
    expect(problem('unauthenticated'), RemoteProblem.denied);
    expect(problem('unavailable'), RemoteProblem.offline);
    expect(problem('deadline-exceeded'), RemoteProblem.offline);
    expect(problem('resource-exhausted'), RemoteProblem.quota);
    expect(problem('aborted'), RemoteProblem.conflict);
    expect(problem('internal'), RemoteProblem.unknown);
  });
}
