import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/place.dart';
import 'package:paisabook/domain/reducer.dart';

import '../support/entry_fixtures.dart';

void main() {
  final now = DateTime(2026, 12, 25, 12);
  Place place(double lat, double lng, [double accuracy = 10]) =>
      Place.measured(lat, lng, accuracy)!;

  /// [metres] north of [from].
  Place north(Place from, double metres, double accuracy) => place(
    from.latE6 / 1000000 + metres / 111195,
    from.lngE6 / 1000000,
    accuracy,
  );
  Fix fix(Place place, [int secondsAgo = 0]) =>
      (place: place, at: now.subtract(Duration(seconds: secondsAgo)));

  test('a measurement is kept to a tenth of a metre', () {
    final random = Random(8);
    for (var i = 0; i < 2000; i++) {
      final lat = random.nextDouble() * 180 - 90;
      final lng = random.nextDouble() * 360 - 180;
      final kept = place(lat, lng, random.nextDouble() * 500);
      expect((kept.latE6 / 1000000 - lat).abs() * 111195, lessThan(0.06));
      expect((kept.lngE6 / 1000000 - lng).abs() * 111195, lessThan(0.06));
      // What Google Maps is asked for is the same number.
      final [shownLat, shownLng] = kept.inGoogleMaps.queryParameters['query']!
          .split(',')
          .map(double.parse)
          .toList();
      expect((shownLat * 1000000).round(), kept.latE6);
      expect((shownLng * 1000000).round(), kept.lngE6);
      expect(
        Place.fromJson(
          jsonDecode(jsonEncode(kept.toJson())) as Map<String, dynamic>,
        ),
        kept,
      );
    }
  });

  test('coordinates are written as people and maps know them', () {
    expect(place(15.299326, 74.123996).coordinates, '15.299326, 74.123996');
    expect(place(-0.05, -73.9).coordinates, '-0.050000, -73.900000');
    expect(
      place(-33.8688197, 151.2092955).coordinates,
      '-33.868820, 151.209296',
    );
    expect(
      place(-0.05, 74.123996).inGoogleMaps.toString(),
      'https://www.google.com/maps/search/?api=1&query=-0.050000%2C74.123996',
    );
  });

  test('nothing that is no place gets through', () {
    expect(Place.measured(91, 0, 1), isNull);
    expect(Place.measured(0, 180.1, 1), isNull);
    expect(Place.measured(double.nan, 0, 1), isNull);
    expect(Place.measured(0, double.infinity, 1), isNull);
    expect(Place.measured(0, 0, -1), isNull);
    expect(Place.measured(0, 0, double.nan), isNull);
    // Rounded up, so that it never promises too much.
    expect(place(0, 0, 12.1).accuracyM, 13);
    expect(place(0, 0, 9e9).accuracyM, Place.maxAccuracyM);
  });

  test('distances are right where people live', () {
    // The Gateway of India and Marine Drive, about 2.3 km.
    final gateway = place(18.921984, 72.834654);
    expect(gateway.distanceTo(place(18.941482, 72.823679)), closeTo(2457, 30));
    expect(gateway.distanceTo(gateway), 0);
    expect(north(gateway, 100, 5).distanceTo(gateway), closeTo(100, 0.2));
    // Across the date line, not around the earth.
    expect(place(0, 179.9995).distanceTo(place(0, -179.9995)), closeTo(111, 1));
  });

  group('the best measurement', () {
    final here = place(15.299326, 74.123996);

    test('is the most exact one, not the newest', () {
      expect(bestPlace([]), isNull);
      final exact = north(here, 5, 12);
      expect(
        bestPlace([
          fix(north(here, 300, 800), 9),
          fix(exact, 5),
          // Indoors a device sometimes jumps back to a rough one.
          fix(north(here, 200, 600), 1),
        ]),
        exact,
      );
    });

    test('is a new one when the person has moved on', () {
      final there = north(here, 400, 60);
      expect(bestPlace([fix(north(here, 0, 5), 20), fix(there)]), there);
      // And nothing from before that counts again.
      final near = north(there, 10, 50);
      expect(
        bestPlace([
          fix(north(there, 0, 4), 40),
          fix(north(here, 0, 5), 20),
          fix(near),
        ]),
        near,
      );
    });

    test('is never useless, however long a device rests', () {
      expect(bestPlace([fix(here, 600)]), here);
      expect(bestPlace([fix(north(here, 0, 1001))]), isNull);
      expect(bestPlace([fix(north(here, 0, 1000))]), isNotNull);
      expect(bestPlace([fix(here, 5), fix(north(here, 0, 5000))]), here);
    });

    test('replaces a kept one only when it is much better', () {
      Place within(double metres) => north(here, 0, metres);
      expect(isWorthReplacing(null, within(900)), isTrue);
      expect(isWorthReplacing(within(100), within(50)), isTrue);
      expect(isWorthReplacing(within(100), within(51)), isFalse);
      expect(isWorthReplacing(within(20), within(400)), isFalse);
    });
  });

  group('an entry', () {
    final here = place(15.299326, 74.123996);

    test('needs no place, but can have one', () {
      expect(full(debit(100)).isComplete, isTrue);
      expect(EntryPatch(place: here).isComplete, isFalse);
      expect(EntryPatch(place: here).isValid, isTrue);
      expect(
        const EntryPatch(place: Place(latE6: 90000001, lngE6: 0, accuracyM: 1))
            .isValid,
        isFalse,
      );
      final without = reduceEntry([created(1, debit(100), at: 1)])!;
      expect(without.values.place, isNull);
      expect(without.winners.containsKey(EntryField.place), isFalse);
    });

    test('keeps its place through every other change', () {
      final log = [
        created(1, debit(100), at: 1),
        changed(2, 1, EntryPatch(place: here), at: 2),
        changed(3, 1, const EntryPatch(note: 'Dinner'), base: 2, at: 3),
        changed(4, 1, EntryPatch(money: debit(200)), base: 3, at: 4),
      ];
      final state = reduceEntry(log)!;
      expect(state.values.place, here);
      expect(state.winners[EntryField.place], opId(2));
      final history = buildHistory(log);
      expect(history[1].inEffect, {EntryField.place});
      // Changing something else never sends the place again.
      final changedNote = full(debit(200), note: 'x');
      expect(changedNote.changedFrom(state.values).place, isNull);
      expect(state.values.withoutPlace.place, isNull);
      expect(state.values.withoutPlace.money, debit(200));
    });

    test('is the same text with the same place on every device', () {
      final event = changed(2, 1, EntryPatch(place: here));
      final copy = EntryEvent.fromPayload(event.opId, event.payload);
      expect(copy.payload, event.payload);
      expect(copy.patch, event.patch);
      expect('$here', 'Place', reason: 'a log never says where');
    });
  });
}
