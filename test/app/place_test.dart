import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/data/repositories/book_directory.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/domain/book.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/domain/place.dart';
import 'package:paisabook/features/entries/timeline.dart' show EntryRow;
import 'package:paisabook/ui/light_rays.dart';
import 'package:paisabook/ui/pill_nav.dart';

import '../support/entry_fixtures.dart';
import '../support/fake_server.dart';
import '../support/fakes.dart';
import '../support/test_app.dart';

/// Where entries are made, from the panel to Google Maps.
void main() {
  final book = 'a' * 32;
  late FakeSessions sessions;
  late FakeBookSource source;
  late FakeServer server;
  late FakePlaceDevice phone;
  late List<Uri> opened;
  late bool canOpen;

  setUp(() {
    sessions = FakeSessions();
    source = FakeBookSource();
    server = FakeServer()
      ..setRole('alice', 'admin')
      ..setRole('bob', 'editor');
    phone = FakePlaceDevice();
    opened = [];
    canOpen = true;
  });

  Future<void> open(WidgetTester tester, {bool hasPlace = true}) async {
    useStillDevice(tester);
    await tester.pumpWidget(
      testApp(
        sessions: sessions,
        opener: FakeOpener(),
        source: source,
        events: FakeDevice(server, 'alice'),
        placeDevice: hasPlace ? phone : null,
        linkOpener: (link) async {
          opened.add(link);
          return canOpen;
        },
      ),
    );
    await tester.pump();
    sessions.controller.add(const VerifiedSession('alice'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      source.membershipUpdates.add([
        RemoteMembership(ledgerId: book, role: MemberRole.admin, active: true),
      ]);
      source.ledgerUpdates.add(
        RemoteLedger(
          id: book,
          name: 'Goa trip',
          kind: BookKind.group,
          ownerUid: 'alice',
          archived: false,
        ),
      );
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Goa trip'));
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  }

  Finder nav(String label) => find.descendant(
    of: find.byType(PillNav),
    matching: find.text(label.toUpperCase()),
  );

  Future<void> begin(WidgetTester tester, [String type = 'Expense']) async {
    await tester.tap(nav(type));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('amount')), '250');
    await tester.enterText(find.byKey(const Key('category')), 'Food');
    await tester.pump();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('save')));
    await tester.pumpAndSettle();
  }

  Future<void> openEntry(WidgetTester tester, String category) async {
    final row = find.descendant(
      of: find.byType(EntryRow),
      matching: find.text(category),
    );
    // Away from the bar that floats at the bottom.
    await tester.ensureVisible(row.first);
    await tester.pumpAndSettle();
    await tester.tap(row.first);
    await tester.pumpAndSettle();
  }

  /// Everything the server has, oldest first.
  List<EntryPatch> sent() => [
    for (final event in server.events.values) event.patch,
  ];

  testWidgets('an entry gets the best place that was found', (tester) async {
    await open(tester);
    expect(phone.asked, 0, reason: 'nobody records anything yet');
    await begin(tester);
    expect(phone.isLooking, isTrue);
    expect(find.text('Finding place…'), findsOneWidget);
    phone.find(700, north: 200);
    await tester.pumpAndSettle();
    expect(find.text('Place ±700 m'), findsOneWidget);
    phone.find(12);
    await tester.pumpAndSettle();
    expect(find.text('Place ±12 m'), findsOneWidget);
    phone.find(400, north: 100);
    await tester.pumpAndSettle();
    expect(find.text('Place ±12 m'), findsOneWidget);
    await save(tester);
    expect(phone.isLooking, isFalse, reason: 'exact enough');
    expect(sent().single.place!.coordinates, '15.299326, 74.123996');
    expect(sent().single.place!.accuracyM, 12);

    // The list has a sign for it, and a button behind the row.
    final row = find.descendant(
      of: find.byType(EntryRow),
      matching: find.text('Food'),
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.drag(row, const Offset(-160, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();
    expect(opened.single, sent().single.place!.inGoogleMaps);
    opened.clear();
    // The entry has a button as well.
    expect(
      find.descendant(
        of: find.byType(EntryRow),
        matching: find.byIcon(Icons.location_on_outlined),
      ),
      findsOneWidget,
    );
    await openEntry(tester, 'Food');
    expect(find.text('15.299326, 74.123996'), findsOneWidget);
    expect(find.text('Within 12 m'), findsOneWidget);
    await tester.ensureVisible(find.text('Open in Google Maps'));
    await tester.tap(find.text('Open in Google Maps'));
    await tester.pumpAndSettle();
    expect(opened.map((link) => '$link'), [
      'https://www.google.com/maps/search/?api=1&query=15.299326%2C74.123996',
    ]);
    canOpen = false;
    await tester.tap(find.text('Open in Google Maps'));
    await tester.pumpAndSettle();
    expect(find.text('Google Maps could not be opened.'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('saving never waits, and the place comes a moment later', (
    tester,
  ) async {
    await open(tester);
    await begin(tester);
    await save(tester);
    expect(sent().single.place, isNull);
    expect(phone.isLooking, isTrue);
    await tester.pump(const Duration(seconds: 5));
    phone.find(18);
    await tester.pumpAndSettle();
    expect(phone.isLooking, isFalse);
    expect(sent(), hasLength(2));
    expect(sent().last.fields, {EntryField.place});
    expect(sent().last.place!.accuracyM, 18);
    await openEntry(tester, 'Food');
    expect(find.text('You added the place'), findsOneWidget);
    expect(find.text('Open in Google Maps'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a rough place is replaced by an exact one, once', (
    tester,
  ) async {
    await open(tester);
    await begin(tester);
    phone.find(400, north: 150);
    await tester.pumpAndSettle();
    await save(tester);
    expect(sent().single.place!.accuracyM, 400);
    phone.find(300, north: 100);
    await tester.pumpAndSettle();
    expect(sent(), hasLength(1), reason: 'there may be a better one');
    phone.find(9);
    await tester.pumpAndSettle();
    expect(sent(), hasLength(2));
    expect(sent().last.place!.accuracyM, 9);
    expect(phone.isLooking, isFalse);
    // An older place is not offered again.
    await openEntry(tester, 'Food');
    expect(find.textContaining('(replaced later)'), findsOneWidget);
    expect(find.text('Use these values again'), findsNothing);
    await finish(tester);
  });

  testWidgets('driving away moves no entry', (tester) async {
    await open(tester);
    await begin(tester);
    phone.find(100);
    await tester.pumpAndSettle();
    await save(tester);
    phone.find(8, north: 450);
    await tester.pumpAndSettle();
    expect(sent().single.place!.accuracyM, 100);
    expect(phone.isLooking, isFalse);
    await finish(tester);
  });

  testWidgets('the first place after saving counts for somebody who drives', (
    tester,
  ) async {
    await open(tester);
    await begin(tester);
    await save(tester);
    phone.find(60);
    await tester.pumpAndSettle();
    expect(sent(), hasLength(1), reason: 'there may be a better one');
    phone.find(8, north: 400);
    await tester.pumpAndSettle();
    expect(sent(), hasLength(2));
    expect(sent().last.place!.accuracyM, 60);
    expect(phone.isLooking, isFalse);
    await finish(tester);
  });

  testWidgets('it stops looking after a while', (tester) async {
    await open(tester);
    await begin(tester);
    await save(tester);
    await tester.pump(const Duration(seconds: 19));
    expect(phone.isLooking, isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(phone.isLooking, isFalse);
    expect(sent().single.place, isNull);

    // What it has by then is better than nothing.
    await begin(tester);
    await save(tester);
    phone.find(250);
    await tester.pump(const Duration(seconds: 21));
    await tester.pumpAndSettle();
    expect(sent().last.place!.accuracyM, 250);
    expect(phone.isLooking, isFalse);

    // Closing the panel is the end at once.
    await begin(tester);
    expect(phone.isLooking, isTrue);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(phone.isLooking, isFalse);
    await finish(tester);
  });

  testWidgets('says when the place is blocked, and saves without it', (
    tester,
  ) async {
    await open(tester);
    await begin(tester);
    phone.fail(PlaceProblem.denied);
    await tester.pumpAndSettle();
    expect(find.text('Place blocked'), findsOneWidget);
    await tester.tap(find.text('Place blocked'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Allow “Location”'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    phone.fail(PlaceProblem.off);
    await tester.pumpAndSettle();
    expect(find.text('Location is off'), findsOneWidget);
    // Switched on meanwhile.
    phone.find(20);
    await tester.pumpAndSettle();
    expect(find.text('Place ±20 m'), findsOneWidget);
    await save(tester);
    expect(sent().single.place!.accuracyM, 20);
    await finish(tester);
  });

  testWidgets('can be switched off for a book, and stays off', (tester) async {
    await open(tester);
    await begin(tester);
    phone.find(12);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Everyone in this book'), findsOneWidget);
    await tester.tap(find.text('Add the place where I am to new entries'));
    await tester.pumpAndSettle();
    expect(phone.isLooking, isFalse);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('No place'), findsOneWidget);
    await save(tester);
    expect(sent().single.place, isNull);
    final asked = phone.asked;
    await begin(tester);
    expect(phone.asked, asked, reason: 'the device is not even asked');
    expect(find.text('No place'), findsOneWidget);
    // The server confirms the book again, which must not switch it on.
    source.ledgerUpdates.add(
      RemoteLedger(
        id: book,
        name: 'Goa trip',
        kind: BookKind.group,
        ownerUid: 'alice',
        archived: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No place'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('an entry keeps its place when it is changed, a copy does not', (
    tester,
  ) async {
    await open(tester);
    await begin(tester);
    phone.find(12);
    await tester.pumpAndSettle();
    await save(tester);
    await openEntry(tester, 'Food');
    final asked = phone.asked;
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    expect(phone.asked, asked, reason: 'it was made somewhere else');
    expect(find.byKey(const Key('place')), findsNothing);
    await tester.enterText(find.byKey(const Key('note')), 'Dinner');
    await save(tester);
    expect(sent().last.fields, {EntryField.note});
    expect(find.text('Within 12 m'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('others see the place, also on a device that finds none', (
    tester,
  ) async {
    server.write(
      'bob',
      EntryEvent.create(
        opId: opId(9),
        actor: 'bob',
        patch: EntryPatch(
          money: debit(500),
          category: 'Taxi',
          paymentMode: PaymentMode.cash,
          note: '',
          occurredAtMicros: DateTime.now().microsecondsSinceEpoch,
          place: Place.measured(-33.86882, 151.209296, 35),
        ),
      ),
    );
    await open(tester, hasPlace: false);
    await openEntry(tester, 'Taxi');
    expect(find.text('-33.868820, 151.209296'), findsOneWidget);
    await tester.tap(find.text('Open in Google Maps'));
    expect(opened.single.queryParameters['query'], '-33.868820,151.209296');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await begin(tester);
    expect(find.byKey(const Key('place')), findsNothing);
    await finish(tester);
  });

  testWidgets('an entry without a place says so and can still get one', (
    tester,
  ) async {
    server.write(
      'bob',
      EntryEvent.create(opId: opId(9), actor: 'bob', patch: full(debit(500))),
    );
    await open(tester);
    await begin(tester);
    await save(tester);
    await tester.pump(const Duration(seconds: 21));
    await openEntry(tester, 'Food');
    expect(find.text('Not saved'), findsOneWidget);
    expect(find.text('Open in Google Maps'), findsNothing);
    Future<void> add() async {
      await tester.ensureVisible(find.text('Add the place where I am'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add the place where I am'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Everyone in this book'), findsOneWidget);
      await tester.tap(find.text('Add'));
      await tester.pump();
      await tester.pump();
    }

    // It says at once when it is not allowed.
    await add();
    expect(find.text('Finding place…'), findsOneWidget);
    phone.fail(PlaceProblem.denied);
    await tester.pumpAndSettle();
    expect(phone.isLooking, isFalse);
    expect(find.textContaining('Allow “Location”'), findsOneWidget);

    await add();
    phone.find(14);
    await tester.pumpAndSettle();
    expect(phone.isLooking, isFalse);
    expect(find.text('15.299326, 74.123996'), findsOneWidget);
    expect(find.text('Open in Google Maps'), findsOneWidget);
    expect(find.text('You added the place'), findsOneWidget);
    expect(sent().last.place!.accuracyM, 14);

    // Nobody says where somebody else was.
    await tester.pageBack();
    await tester.pumpAndSettle();
    final other = find.descendant(
      of: find.byType(EntryRow),
      matching: find.text('−₹5.00'),
    );
    await tester.scrollUntilVisible(
      other,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(other);
    await tester.pumpAndSettle();
    await tester.tap(other);
    await tester.pumpAndSettle();
    expect(find.text('Not saved'), findsOneWidget);
    expect(find.text('Add the place where I am'), findsNothing);
    await finish(tester);
  });

  testWidgets('signing out forgets where somebody was', (tester) async {
    await open(tester);
    await begin(tester);
    phone.find(400);
    await tester.pumpAndSettle();
    await save(tester);
    expect(phone.isLooking, isTrue);
    sessions.controller.add(const SignedOut());
    await tester.pumpAndSettle();
    expect(phone.isLooking, isFalse);
    await finish(tester);
  });

  testWidgets('the light answers what was added, not what was changed', (
    tester,
  ) async {
    await open(tester, hasPlace: false);
    LightSignal? signal() =>
        tester.widget<LightRays>(find.byType(LightRays)).signal;
    expect(signal(), isNull);
    await begin(tester, 'Income');
    await save(tester);
    expect(signal()!.tone, RayTone.income);
    await begin(tester);
    await save(tester);
    expect(signal()!.tone, RayTone.expense);
    final before = signal();
    await openEntry(tester, 'Food');
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('note')), 'x');
    await save(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(signal(), before);
    expect(server.events.values.map((e) => e.patch.money?.direction).nonNulls, [
      Direction.credit,
      Direction.debit,
    ]);
    await finish(tester);
  });
}
