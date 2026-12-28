import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/data/place/place_device.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/domain/person.dart';
import 'package:paisabook/features/members/person_picture.dart';

import '../support/fake_server.dart';
import '../support/fakes.dart';
import '../support/test_app.dart';

/// The question at the first start, and the page about somebody's own account.
void main() {
  late FakeSessions sessions;
  late FakePlaceDevice phone;
  late FakePeople people;

  setUp(() {
    sessions = FakeSessions();
    people = FakePeople();
    phone = FakePlaceDevice()
      ..explained = false
      ..state = PlacePermission.notAsked;
  });

  Future<void> start(
    WidgetTester tester,
    Session session, {
    bool hasPlace = true,
  }) async {
    useStillDevice(tester);
    await tester.pumpWidget(
      testApp(
        sessions: sessions,
        opener: FakeOpener(),
        source: FakeBookSource(),
        events: FakeDevice(FakeServer()..setRole('alice', 'admin'), 'alice'),
        placeDevice: hasPlace ? phone : null,
        people: people,
      ),
    );
    await tester.pump();
    sessions.controller.add(session);
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  final question = find.text('Save where entries are made?');

  testWidgets('the first start explains and asks for the location, once', (
    tester,
  ) async {
    await start(tester, const SignedOut());
    expect(question, findsOneWidget);
    expect(phone.questions, isEmpty, reason: 'first the reason');
    expect(phone.asked, 0);
    await tester.tap(find.text('Allow location'));
    await tester.pumpAndSettle();
    expect(phone.questions, ['asked']);
    expect(find.text('New entries now get their place.'), findsOneWidget);
    // Signing in is no second start.
    sessions.controller.add(const VerifiedSession('alice'));
    await tester.pumpAndSettle();
    expect(find.text('Your books'), findsOneWidget);
    expect(question, findsNothing);
    await finish(tester);

    await start(tester, const VerifiedSession('alice'));
    expect(question, findsNothing);
    await finish(tester);
  });

  testWidgets('somebody who is signed in is asked as well', (tester) async {
    await start(tester, const VerifiedSession('alice'));
    expect(question, findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(phone.questions, isEmpty);
    expect(phone.explained, isTrue);
    await finish(tester);
  });

  testWidgets('says how to allow it when that is refused', (tester) async {
    phone.answer = PlacePermission.denied;
    await start(tester, const SignedOut());
    await tester.tap(find.text('Allow location'));
    await tester.pumpAndSettle();
    expect(find.text('Your location is blocked'), findsOneWidget);
    expect(find.textContaining('Allow “Location”'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Your location is blocked'), findsNothing);
    await finish(tester);
  });

  testWidgets('closing the question of the device is no refusal', (
    tester,
  ) async {
    phone.answer = PlacePermission.notAsked;
    await start(tester, const SignedOut());
    await tester.tap(find.text('Allow location'));
    await tester.pumpAndSettle();
    expect(phone.questions, ['asked']);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('New entries now get their place.'), findsNothing);
    await finish(tester);
  });

  testWidgets('a blocked device is told once, and an open one not asked', (
    tester,
  ) async {
    phone.state = PlacePermission.denied;
    await start(tester, const SignedOut());
    expect(question, findsNothing);
    expect(find.text('Your location is blocked'), findsOneWidget);
    await finish(tester);

    phone
      ..explained = false
      ..state = PlacePermission.granted;
    await start(tester, const SignedOut());
    expect(find.byType(AlertDialog), findsNothing);
    await finish(tester);

    phone.explained = false;
    await start(tester, const SignedOut(), hasPlace: false);
    expect(find.byType(AlertDialog), findsNothing);
    await finish(tester);
  });

  testWidgets('the account is one press away from the books', (tester) async {
    phone.explained = true;
    sessions.profile = const AccountProfile(
      name: 'Asha Patil',
      email: 'asha@example.test',
      usesGoogle: true,
    );
    await start(tester, const VerifiedSession('alice'));
    await tester.tap(find.bySemanticsLabel('Your account'));
    await tester.pumpAndSettle();
    // The name at Google is nobody's business until somebody chooses it.
    expect(find.text('Asha Patil'), findsNothing);
    expect(find.text('asha@example.test'), findsOneWidget);
    expect(find.text('Signed in with Google'), findsOneWidget);
    expect(find.text('1 on this device, 1 of them yours'), findsOneWidget);
    expect(find.text('Everything is sent'), findsOneWidget);
    expect(find.text('Not allowed yet'), findsOneWidget);
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Allowed'), findsOneWidget);

    await tester.ensureVisible(find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(sessions.calls, isEmpty, reason: 'it asks first');
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    expect(sessions.calls, ['signOut']);
    await finish(tester);
  });

  testWidgets('username and picture can be changed', (tester) async {
    phone.explained = true;
    sessions.profile = const AccountProfile(email: 'asha@example.test');
    await start(tester, const VerifiedSession('alice'));
    await tester.tap(find.bySemanticsLabel('Your account'));
    await tester.pumpAndSettle();
    expect(find.text('Others see you as “asha@example.test”.'), findsOneWidget);
    final change = find.text('Change username and picture');
    final name = find.byKey(const Key('username'));
    final save = find.text('Save');
    await tester.tap(change);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextFormField>(name).controller!.text,
      'asha@example.test',
    );
    // Every picture can be chosen.
    for (final each in Avatar.values) {
      expect(find.bySemanticsLabel(each.label), findsOneWidget);
    }
    await tester.enterText(name, '   ');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Enter a username.'), findsOneWidget);
    expect(people.calls, isEmpty);

    // A failure keeps what was typed.
    people.failure = const RemoteFailure(RemoteProblem.offline);
    await tester.enterText(name, '  Asha   P ');
    await tester.ensureVisible(find.bySemanticsLabel('Glasses'));
    await tester.tap(find.bySemanticsLabel('Glasses'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.textContaining('could not reach the server'), findsOneWidget);
    people.failure = null;
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(people.mine, const Person(name: 'Asha P', avatar: Avatar.glasses));
    expect(name, findsNothing);
    expect(find.text('Asha P'), findsOneWidget);
    expect(find.text('asha@example.test'), findsOneWidget);
    expect(find.text('Others see you as “Asha P”.'), findsOneWidget);
    expect(find.byType(AvatarPicture), findsOneWidget);
    // The personal book of the example is told nothing.
    expect(people.calls.where((call) => call.startsWith('book')), isEmpty);
    await finish(tester);
  });

  testWidgets('the username can be changed whatever the server says', (
    tester,
  ) async {
    phone.explained = true;
    sessions.profile = const AccountProfile(
      email: 'asha@example.test',
      usesGoogle: true,
    );
    people.refusal = const RemoteFailure(RemoteProblem.denied);
    await start(tester, const VerifiedSession('alice'));
    await tester.tap(find.bySemanticsLabel('Your account'));
    await tester.pumpAndSettle();
    final change = find.widgetWithText(
      OutlinedButton,
      'Change username and picture',
    );
    expect(tester.widget<OutlinedButton>(change).onPressed, isNotNull);
    // The picture does the same.
    await tester.tapAt(tester.getCenter(find.byIcon(Icons.edit)));
    await tester.pumpAndSettle();
    final name = find.byKey(const Key('username'));
    expect(
      tester.widget<TextFormField>(name).controller!.text,
      'asha@example.test',
    );
    await tester.enterText(name, 'Asha');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(people.mine, const Person(name: 'Asha'));
    await finish(tester);
  });

  testWidgets('an answer that comes late never replaces what was typed', (
    tester,
  ) async {
    phone.explained = true;
    sessions.profile = const AccountProfile(email: 'asha@example.test');
    for (final isTyping in [false, true]) {
      people = FakePeople()
        ..isConnected = false
        ..mine = const Person(name: 'Asha', avatar: Avatar.glasses);
      sessions = FakeSessions()
        ..profile = const AccountProfile(email: 'asha@example.test');
      await start(tester, const VerifiedSession('alice'));
      await tester.tap(find.bySemanticsLabel('Your account'));
      await tester.pumpAndSettle();
      expect(find.text('Connect to see your username.'), findsOneWidget);
      await tester.tap(find.text('Change username and picture'));
      await tester.pumpAndSettle();
      final name = find.byKey(const Key('username'));
      if (isTyping) await tester.enterText(name, 'Ash');
      people.connect();
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextFormField>(name).controller!.text,
        isTyping ? 'Ash' : 'Asha',
      );
      await finish(tester);
    }
  });

  testWidgets('an account with an email has no other name', (tester) async {
    phone
      ..explained = true
      ..state = PlacePermission.denied;
    sessions.profile = const AccountProfile(email: 'a@example.test');
    tester.view
      ..physicalSize = const Size(320, 700)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final semantics = tester.ensureSemantics();
    await start(tester, const VerifiedSession('alice'));
    await tester.tap(find.bySemanticsLabel('Your account'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('a@example.test'), findsOneWidget);
    expect(find.text('Signed in with email and password'), findsOneWidget);
    await tester.ensureVisible(find.text('Location'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Allow “Location”'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
    await finish(tester);
  });
}
