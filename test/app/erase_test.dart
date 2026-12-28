import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/data/repositories/book_directory.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/domain/book.dart';
import 'package:paisabook/domain/failures.dart';

import '../support/fake_server.dart';
import '../support/fakes.dart';
import '../support/test_app.dart';

/// Deleting the own account with all that belongs to it.
void main() {
  late FakeSessions sessions;
  late FakeOpener opener;
  late FakeBookSource source;
  late FakeErasure erasure;
  late int cleared;

  setUp(() {
    sessions = FakeSessions();
    opener = FakeOpener();
    source = FakeBookSource();
    erasure = FakeErasure();
    cleared = 0;
  });

  final button = find.byKey(const Key('erase'));
  final word = find.byKey(const Key('erase-word'));
  final password = find.byKey(const Key('erase-password'));

  void books(List<(String, MemberRole, BookKind)> all) {
    String id(String name) => name.codeUnits.first.toRadixString(16) * 16;
    source.membershipUpdates.add([
      for (final (name, role, _) in all)
        RemoteMembership(ledgerId: id(name), role: role, active: true),
    ]);
    for (final (name, role, kind) in all) {
      source.ledgerUpdates.add(
        RemoteLedger(
          id: id(name),
          name: name,
          kind: kind,
          ownerUid: role == MemberRole.admin ? 'alice' : 'bob',
          archived: false,
        ),
      );
    }
  }

  const all = [
    ('Goa trip', MemberRole.admin, BookKind.group),
    ('Home', MemberRole.admin, BookKind.personal),
    ('Flat 12', MemberRole.viewer, BookKind.group),
  ];

  Future<void> open(WidgetTester tester, {bool usesGoogle = true}) async {
    useStillDevice(tester);
    sessions.profile = AccountProfile(
      email: 'asha@example.test',
      usesGoogle: usesGoogle,
    );
    await tester.pumpWidget(
      testApp(
        sessions: sessions,
        opener: opener,
        source: source,
        events: FakeDevice(FakeServer()..setRole('alice', 'admin'), 'alice'),
        erasure: erasure,
        clearCache: () async => cleared++,
      ),
    );
    await tester.pump();
    sessions.controller.add(const VerifiedSession('alice'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      books(all);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.bySemanticsLabel('Your account'));
    await tester.pumpAndSettle();
    final way = find.text('Delete account and erase data');
    await tester.ensureVisible(way);
    await tester.pumpAndSettle();
    await tester.tap(way);
    await tester.pumpAndSettle();
  }

  bool canPress(WidgetTester tester) =>
      tester.widget<FilledButton>(button).onPressed != null;

  Future<void> press(WidgetTester tester) async {
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  // The device waits until everything of the account is closed.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  }

  const goodbye = 'Your account and all its data are deleted.';

  testWidgets('it says what goes and what stays, and wants a word', (
    tester,
  ) async {
    await open(tester);
    for (final words in [
      'asha@example.test, with your username and picture',
      'The 2 books you created, with every entry in them',
      'Goa trip, Home',
      'Goa trip. It disappears for everybody you shared it with.',
      'Nothing of this account stays on it',
      'It cannot be undone. Nobody can bring it back.',
      'Google then asks once more who you are.',
    ]) {
      expect(find.text(words), findsOneWidget, reason: words);
    }
    expect(find.textContaining('Flat 12. The sums there'), findsOneWidget);
    expect(password, findsNothing);
    for (final (typed, isRight) in [
      ('', false),
      ('delete', false),
      ('confirmed', false),
      ('confirm', true),
      // A phone likes to begin with a capital letter, and to add a space.
      ('Confirm ', true),
    ]) {
      await tester.enterText(word, typed);
      await tester.pump();
      expect(canPress(tester), isRight, reason: '“$typed”');
    }
    expect(sessions.calls, isEmpty);
    expect(erasure.started, 0);
    await tester.ensureVisible(find.text('Cancel'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('nothing of the account is left, here or on the server', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(word, 'confirm');
    await tester.pump();
    // Whoever closes the choice of Google changed their mind.
    sessions.confirms = false;
    await press(tester);
    expect(sessions.calls, ['confirm by Google']);
    expect(erasure.started, 0);

    sessions.confirms = true;
    await press(tester);
    expect(erasure.started, 1);
    erasure.step('Goa trip', 0, 4);
    await tester.pumpAndSettle();
    expect(find.text('Deleting “Goa trip”…'), findsOneWidget);
    expect(word, findsNothing);
    // It cannot be left in the middle.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Deleting “Goa trip”…'), findsOneWidget);
    erasure.step(null, 3, 4);
    await tester.pumpAndSettle();
    expect(find.text('Deleting your account…'), findsOneWidget);
    expect(sessions.calls, hasLength(2), reason: 'the account goes last');
    expect(opener.erased, isEmpty);

    unawaited(erasure.finish());
    await settle(tester);
    expect(sessions.calls.last, 'delete account');
    expect(opener.erased, [('alice', wasClosed: true)]);
    expect(cleared, 1);
    expect(find.text('Sign in to PaisaBook'), findsOneWidget);
    expect(find.text(goodbye), findsOneWidget);

    // Said once. The next person has nothing to do with it.
    sessions.controller.add(const VerifiedSession('bob'));
    await tester.pumpAndSettle();
    sessions.controller.add(const SignedOut());
    await tester.pumpAndSettle();
    expect(find.text(goodbye), findsNothing);
    expect(opener.erased, hasLength(1));
    await finish(tester);
  });

  testWidgets('an account with a password asks for that', (tester) async {
    await open(tester, usesGoogle: false);
    expect(find.textContaining('Google'), findsNothing);
    await tester.enterText(word, 'confirm');
    await tester.pump();
    expect(canPress(tester), isFalse);
    await tester.ensureVisible(password);
    await tester.enterText(password, 'wrong one');
    await tester.pump();
    expect(canPress(tester), isTrue);
    sessions.failure = const AuthFailure(AuthProblem.wrongPassword);
    await press(tester);
    expect(find.text('That password is not right.'), findsOneWidget);
    expect(erasure.started, 0);
    sessions.failure = null;
    await tester.enterText(password, 'right one');
    await tester.pump();
    await press(tester);
    expect(sessions.calls, ['confirm wrong one', 'confirm right one']);
    expect(erasure.started, 1);
    unawaited(erasure.finish());
    await settle(tester);
    expect(find.text(goodbye), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a failure in the middle can be gone on from', (tester) async {
    await open(tester);
    await tester.enterText(word, 'confirm');
    await tester.pump();
    await press(tester);
    erasure.step('Goa trip', 0, 4);
    await tester.pumpAndSettle();
    erasure.fail(const RemoteFailure(RemoteProblem.offline));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Not everything is deleted yet'),
      findsOneWidget,
    );
    expect(sessions.calls, isNot(contains('delete account')));
    expect(opener.erased, isEmpty);
    // What is left is listed, and the word is still there.
    books(all.sublist(1));
    await tester.pumpAndSettle();
    expect(
      find.text('The book you created, with every entry in it'),
      findsOneWidget,
    );
    expect(find.textContaining('Goa trip'), findsNothing);

    // All data is gone, and then the account itself cannot be deleted.
    sessions.deletionFailure = const AuthFailure(AuthProblem.network);
    await press(tester);
    expect(erasure.started, 2);
    unawaited(erasure.finish());
    await settle(tester);
    expect(
      find.textContaining('Only the account itself is left'),
      findsOneWidget,
    );
    expect(opener.erased, isEmpty, reason: 'somebody is still signed in');

    sessions.deletionFailure = null;
    await press(tester);
    unawaited(erasure.finish());
    await settle(tester);
    expect(find.text(goodbye), findsOneWidget);
    expect(opener.erased, hasLength(1));
    await finish(tester);
  });

  testWidgets('a phone that cannot clean up still says it is done', (
    tester,
  ) async {
    useStillDevice(tester);
    sessions.profile = const AccountProfile(
      email: 'asha@example.test',
      usesGoogle: true,
    );
    await tester.pumpWidget(
      testApp(
        sessions: sessions,
        opener: opener,
        source: source,
        events: FakeDevice(FakeServer()..setRole('alice', 'admin'), 'alice'),
        erasure: erasure,
        clearCache: () => Completer<void>().future,
      ),
    );
    await tester.pump();
    sessions.controller.add(const VerifiedSession('alice'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Your account'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delete account and erase data'));
    await tester.tap(find.text('Delete account and erase data'));
    await tester.pumpAndSettle();
    await tester.enterText(word, 'confirm');
    await tester.pump();
    await press(tester);
    unawaited(erasure.finish());
    await settle(tester);
    await tester.pump(const Duration(seconds: 10));
    expect(find.text(goodbye), findsOneWidget);
    await finish(tester);
  });

  testWidgets('another device notices that the account is gone', (
    tester,
  ) async {
    await open(tester);
    // The example book of this device went when the server said what there is.
    final before = sessions.checks;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(sessions.checks, before + 1);
    // Losing one book proves nothing. Losing all of them may.
    books(all.sublist(1));
    await tester.pumpAndSettle();
    expect(sessions.checks, before + 1);
    books(const []);
    await tester.pumpAndSettle();
    expect(sessions.checks, before + 2);
    await finish(tester);
  });
}
