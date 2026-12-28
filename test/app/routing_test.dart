import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/app/app.dart';
import 'package:paisabook/app/router.dart';
import 'package:paisabook/bootstrap/app_environment.dart';
import 'package:paisabook/bootstrap/safe_log.dart';
import 'package:paisabook/bootstrap/test_people.dart';
import 'package:paisabook/data/local/local_store_exception.dart';
import 'package:paisabook/data/repositories/book_directory.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/domain/book.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/domain/invite.dart';
import 'package:paisabook/domain/person.dart';
import 'package:paisabook/features/members/person_picture.dart';
import 'package:paisabook/ui/app_cover.dart';
import 'package:paisabook/ui/theme.dart';

import '../support/fake_server.dart';
import '../support/fakes.dart';
import '../support/test_app.dart';

void main() {
  late FakeSessions sessions;
  late FakeOpener opener;
  late FakeBookSource source;
  late FakeLedgers ledgers;
  late FakeInvites invites;
  late FakePeople people;
  Object? syncFailure;

  /// As in a build with real accounts, unless a test sets it.
  Future<void> Function()? testVerification;
  Future<void> Function(TestPerson person)? testSignIn;

  setUp(() {
    sessions = FakeSessions();
    opener = FakeOpener();
    source = FakeBookSource();
    ledgers = FakeLedgers();
    invites = FakeInvites();
    people = FakePeople();
    syncFailure = null;
    testVerification = null;
    testSignIn = null;
  });

  Future<void> pumpApp(WidgetTester tester) async {
    useStillDevice(tester);
    await tester.pumpWidget(
      testApp(
        sessions: sessions,
        opener: opener,
        source: source,
        events: FakeDevice(FakeServer()..setRole('alice', 'admin'), 'alice'),
        ledgers: ledgers,
        invites: invites,
        people: people,
        testVerification: testVerification,
        testSignIn: testSignIn,
        syncFailure: syncFailure,
      ),
    );
    await tester.pump();
  }

  Future<void> emit(WidgetTester tester, Session session) async {
    sessions.controller.add(session);
    await tester.pumpAndSettle();
  }

  // Lets Drift finish closing its streams before the test ends.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('waits for the session before showing anything', (tester) async {
    await pumpApp(tester);
    expect(find.text('Checking your account…'), findsOneWidget);
    expect(opener.opened, isEmpty);
    await finish(tester);
  });

  testWidgets('the cover hides books, and looks like the app', (tester) async {
    await pumpApp(tester);
    await emit(tester, const SignedOut());
    void turn(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    // Nothing to hide yet, so choosing an account shows no cover.
    turn(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.byType(AppCover), findsNothing);
    turn(AppLifecycleState.resumed);
    await emit(tester, const VerifiedSession('alice'));
    turn(AppLifecycleState.inactive);
    await tester.pump();
    final name = find.descendant(
      of: find.byType(AppCover),
      matching: find.text('PaisaBook'),
    );
    final style = tester.renderObject<RenderParagraph>(name).text.style!;
    expect(style.color, HeadColors.ink);
    expect(style.decoration ?? TextDecoration.none, TextDecoration.none);
    turn(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byType(AppCover), findsNothing);
    await finish(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  test('a refused app is not taken for a closed choice of Google', () {
    const closed = GoogleSignInException(
      code: GoogleSignInExceptionCode.canceled,
      description: 'activity is cancelled by the user.',
    );
    const refused = GoogleSignInException(
      code: GoogleSignInExceptionCode.canceled,
      description: '[16] Account reauth failed.',
    );
    expect(isGoogleClosed(closed), isTrue);
    expect(isGoogleClosed(refused), isFalse);
    expect(phoneGoogleProblemFrom(refused), AuthProblem.googleRefused);
  });

  testWidgets('signed-out and unverified users never open a database', (
    tester,
  ) async {
    await pumpApp(tester);
    await emit(tester, const SignedOut());
    expect(find.text('Sign in to PaisaBook'), findsOneWidget);
    await emit(tester, const UnverifiedSession('alice'));
    expect(find.text('Verify your email'), findsOneWidget);
    expect(opener.opened, isEmpty);
    await finish(tester);
  });

  testWidgets('a verified user with no books sees the empty screen', (
    tester,
  ) async {
    await pumpApp(tester);
    await emit(tester, const VerifiedSession('empty'));
    // It is not clear yet whether there are any, so nobody is told that there are none.
    expect(find.bySemanticsLabel('Looking for your books…'), findsOneWidget);
    expect(find.textContaining('No books'), findsNothing);
    await tester.pump(const Duration(seconds: 11));
    expect(find.text('No books on this device'), findsOneWidget);
    source.membershipUpdates.add(const []);
    await tester.pumpAndSettle();
    expect(find.textContaining('You have no books yet'), findsOneWidget);
    expect(find.textContaining('₹'), findsNothing);
    await finish(tester);
  });

  testWidgets('without an answer the list says that it is offline', (
    tester,
  ) async {
    await pumpApp(tester);
    await emit(tester, const VerifiedSession('alice'));
    expect(find.byTooltip('Cached · checking connection'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
    expect(find.textContaining('Offline ·'), findsOneWidget);
    expect(find.text('Book of alice'), findsOneWidget);
    source.membershipUpdates.add(const []);
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline ·'), findsNothing);
    await finish(tester);
  });

  testWidgets('switching account closes the first and shows only the second', (
    tester,
  ) async {
    await pumpApp(tester);
    await emit(tester, const VerifiedSession('alice'));
    expect(find.text('Book of alice'), findsOneWidget);
    await emit(tester, const VerifiedSession('bob'));
    expect(find.text('Book of alice'), findsNothing);
    expect(find.text('Book of bob'), findsOneWidget);
    expect(opener.closed, ['alice']);

    await emit(tester, const SignedOut());
    expect(find.text('Book of bob'), findsNothing);
    expect(opener.closed, ['alice', 'bob']);
    await finish(tester);
  });

  testWidgets('a session error locks the open books', (tester) async {
    await pumpApp(tester);
    await emit(tester, const VerifiedSession('alice'));
    sessions.controller.addError(Exception('boom'));
    await tester.pumpAndSettle();
    expect(find.text('We could not check your account'), findsOneWidget);
    expect(find.text('Book of alice'), findsNothing);
    expect(opener.closed, ['alice']);
    await finish(tester);
  });

  testWidgets('a storage failure is explained and can be retried', (
    tester,
  ) async {
    opener.problem = LocalStoreProblem.keyUnavailable;
    await pumpApp(tester);
    await emit(tester, const VerifiedSession('alice'));
    expect(find.text('We could not open your books'), findsOneWidget);
    opener.problem = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Book of alice'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('signing out after a storage failure raises no stray error', (
    tester,
  ) async {
    opener.problem = LocalStoreProblem.keyUnavailable;
    await pumpApp(tester);
    await emit(tester, const VerifiedSession('alice'));
    await emit(tester, const SignedOut());
    expect(find.text('Sign in to PaisaBook'), findsOneWidget);
    await finish(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('screens survive double-size text on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pumpApp(tester);
    for (final session in [
      const SignedOut(),
      const UnverifiedSession('a'),
      const VerifiedSession('empty'),
    ]) {
      await emit(tester, session);
      expect(tester.takeException(), isNull);
    }
    await finish(tester);
  });

  group('account screens', () {
    /// Google comes first, and the way with an email is behind a button.
    Future<void> byEmail(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Use email and password'));
      await tester.tap(find.text('Use email and password'));
      await tester.pumpAndSettle();
    }

    testWidgets('Google comes first and signs in with one press', (
      tester,
    ) async {
      await pumpApp(tester);
      await emit(tester, const SignedOut());
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.textContaining('made-up'), findsNothing);
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(sessions.calls, ['google']);
      // Closing the page of Google is no mistake.
      sessions.choosesGoogle = false;
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Something went wrong'), findsNothing);
      for (final (problem, words) in [
        (AuthProblem.popupBlocked, 'Allow pop-ups for this page'),
        (AuthProblem.otherMethod, 'Sign in with its password'),
        (AuthProblem.googleOff, 'Use your email instead'),
        (AuthProblem.network, 'You are offline'),
      ]) {
        sessions.failure = AuthFailure(problem);
        await tester.tap(find.text('Continue with Google'));
        await tester.pumpAndSettle();
        expect(find.textContaining(words), findsOneWidget);
      }
      // The other way starts without the message of this one.
      await byEmail(tester);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.textContaining('You are offline'), findsNothing);
      await tester.ensureVisible(find.text('Continue with Google instead'));
      await tester.tap(find.text('Continue with Google instead'));
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNothing);
      await finish(tester);
    });

    testWidgets('the local test version offers made-up people instead', (
      tester,
    ) async {
      final chosen = <String>[];
      testSignIn = (person) async => chosen.add(person.email);
      await pumpApp(tester);
      await emit(tester, const SignedOut());
      expect(find.textContaining('no connection to Google'), findsOneWidget);
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.text('Has three example books'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(chosen, isEmpty);
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ravi Shah'));
      await tester.pumpAndSettle();
      expect(chosen, ['ravi@example.test']);
      expect(sessions.calls, isEmpty, reason: 'the real page stays closed');
      await finish(tester);
    });

    Future<void> fill(
      WidgetTester tester,
      String email,
      String password,
    ) async {
      await tester.enterText(find.byType(TextFormField).first, email);
      await tester.enterText(find.byType(TextFormField).last, password);
    }

    testWidgets('sign-in explains a failure without naming the cause', (
      tester,
    ) async {
      sessions.failure = const AuthFailure(AuthProblem.invalidCredentials);
      await pumpApp(tester);
      await emit(tester, const SignedOut());
      await byEmail(tester);
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(sessions.calls, isEmpty);

      await fill(tester, 'a@example.test', 'whatever1');
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(
        find.text('That email and password do not match an account.'),
        findsOneWidget,
      );
      await finish(tester);
    });

    testWidgets('registration asks for a longer password first', (
      tester,
    ) async {
      await pumpApp(tester);
      await emit(tester, const SignedOut());
      await byEmail(tester);
      await tester.ensureVisible(find.text('Create an account'));
      await tester.tap(find.text('Create an account'));
      await tester.pumpAndSettle();
      await fill(tester, 'a@example.test', 'short');
      await tester.ensureVisible(find.text('Create account'));
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(sessions.calls, isEmpty);
      await fill(tester, 'a@example.test', 'long enough');
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(sessions.calls, ['register']);
      await finish(tester);
    });

    for (final sends in [true, false]) {
      testWidgets('it says whether the email was sent: $sends', (tester) async {
        sessions
          ..sendsMail = sends
          ..profile = const AccountProfile(email: 'a@example.test');
        await pumpApp(tester);
        await emit(tester, const SignedOut());
        await byEmail(tester);
        await tester.ensureVisible(find.text('Create an account'));
        await tester.tap(find.text('Create an account'));
        await tester.pumpAndSettle();
        await fill(tester, 'a@example.test', 'long enough');
        await tester.ensureVisible(find.text('Create account'));
        await tester.tap(find.text('Create account'));
        await emit(tester, const UnverifiedSession('alice'));
        expect(
          find.textContaining('We sent an email to a@example.test'),
          sends ? findsOneWidget : findsNothing,
        );
        expect(
          find.textContaining('could not be sent'),
          sends ? findsNothing : findsOneWidget,
        );
        await tester.ensureVisible(find.text('Send the email again'));
        await tester.tap(find.text('Send the email again'));
        await tester.pumpAndSettle();
        expect(find.textContaining('We sent an email to'), findsOneWidget);
        await finish(tester);
      });
    }

    testWidgets('coming back from the email checks it at once', (tester) async {
      await pumpApp(tester);
      await emit(tester, const UnverifiedSession('alice'));
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(sessions.calls, ['refreshVerification']);
      await finish(tester);
    });

    testWidgets('password reset gives the same answer for any email', (
      tester,
    ) async {
      await pumpApp(tester);
      await emit(tester, const SignedOut());
      await byEmail(tester);
      await fill(tester, 'nobody@example.test', '');
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('If this email has an account'),
        findsOneWidget,
      );
      await finish(tester);
    });

    testWidgets('a local test account can be verified without an email', (
      tester,
    ) async {
      final order = <String>[];
      testVerification = () async => order.add('verified');
      await pumpApp(tester);
      await emit(tester, const UnverifiedSession('alice'));
      expect(find.textContaining('no email is sent'), findsOneWidget);
      expect(find.text('Send the email again'), findsNothing);
      await tester.tap(find.text('Verify now'));
      await tester.pumpAndSettle();
      expect(order, ['verified']);
      expect(sessions.calls, ['refreshVerification']);
      expect(opener.opened, isEmpty, reason: 'only the server decides');
      await finish(tester);
    });

    testWidgets('real builds never offer that shortcut', (tester) async {
      await pumpApp(tester);
      await emit(tester, const UnverifiedSession('alice'));
      expect(find.text('Verify now'), findsNothing);
      expect(find.textContaining('Open the link in the email'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('verification stays closed until the server agrees', (
      tester,
    ) async {
      await pumpApp(tester);
      await emit(tester, const UnverifiedSession('alice'));
      await tester.tap(find.text('I have verified my email'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Not verified yet'), findsOneWidget);
      expect(opener.opened, isEmpty);
      await finish(tester);
    });
  });

  group('books', () {
    // alice's own book is in the store; the server confirms these.
    final group = 'a' * 32;
    void confirm({
      MemberRole role = MemberRole.admin,
      bool active = true,
      bool archived = false,
      BookKind kind = BookKind.group,
    }) {
      source.membershipUpdates.add([
        RemoteMembership(ledgerId: group, role: role, active: active),
      ]);
      source.ledgerUpdates.add(
        RemoteLedger(
          id: group,
          name: 'Goa trip',
          kind: kind,
          ownerUid: 'alice',
          archived: archived,
        ),
      );
    }

    Future<void> open(
      WidgetTester tester, {
      MemberRole role = MemberRole.admin,
      bool archived = false,
    }) async {
      await pumpApp(tester);
      await emit(tester, const VerifiedSession('alice'));
      confirm(role: role);
      await tester.pumpAndSettle();
      confirm(role: role, archived: archived);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Goa trip'));
      await tester.pumpAndSettle();
      if (role != MemberRole.admin) return;
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manage book'));
      await tester.pumpAndSettle();
    }

    testWidgets('creating again after a failure reuses the same book ID', (
      tester,
    ) async {
      await pumpApp(tester);
      await emit(tester, const VerifiedSession('alice'));
      await tester.tap(find.bySemanticsLabel('New book'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create book'));
      await tester.pumpAndSettle();
      expect(ledgers.drafts, isEmpty, reason: 'a name is required');

      await tester.enterText(find.byType(TextFormField), 'Home');
      ledgers.failure = const RemoteFailure(RemoteProblem.offline);
      await tester.tap(find.text('Create book'));
      await tester.pumpAndSettle();
      expect(find.textContaining('could not reach the server'), findsOneWidget);
      ledgers.failure = null;
      await tester.tap(find.text('Create book'));
      await tester.pumpAndSettle();
      expect(ledgers.drafts, hasLength(2));
      expect(ledgers.drafts.first.id, ledgers.drafts.last.id);
      expect(find.text('Your books'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('viewers and editors see no owner actions', (tester) async {
      for (final role in [MemberRole.viewer, MemberRole.editor]) {
        await open(tester, role: role);
        await tester.tap(find.text('Menu'));
        await tester.pumpAndSettle();
        expect(find.text('Your books'), findsOneWidget);
        for (final action in [
          'Manage book',
          'Invite someone',
          'Rename',
          'Archive',
          'Invitation code',
        ]) {
          expect(find.text(action), findsNothing, reason: '$role $action');
        }
        await finish(tester);
        sessions = FakeSessions();
        source = FakeBookSource();
      }
    });

    testWidgets('an archived book can be reopened but not shared', (
      tester,
    ) async {
      await open(tester, archived: true);
      expect(find.text('Invitation code'), findsNothing);
      await tester.tap(find.text('Reopen'));
      await tester.pumpAndSettle();
      expect(ledgers.calls, ['archived false']);
      await finish(tester);
    });

    testWidgets('losing access closes the book that is on screen', (
      tester,
    ) async {
      await open(tester, role: MemberRole.editor);
      expect(find.text('Goa trip'), findsOneWidget);
      confirm(role: MemberRole.editor, active: false);
      await tester.pumpAndSettle();
      expect(find.text('Goa trip'), findsNothing);
      expect(find.text('This book is not available'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('sharing: the page names the steps and leads to the members', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.text('Invitation code'));
      await tester.pumpAndSettle();
      invites.status.add(const InviteStatus.none());
      await tester.pumpAndSettle();
      expect(find.text('There is no code yet.'), findsOneWidget);
      for (final step in ['send it to', '“Join a book”', 'an editor']) {
        expect(find.textContaining(step), findsOneWidget);
      }
      await tester.ensureVisible(find.text('Members'));
      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();
      ledgers.members.add(const [
        Member(uid: 'alice', role: MemberRole.admin, active: true),
        Member(uid: 'bobbob99', role: MemberRole.viewer, active: true),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Member bobbob'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('members see each other by name, and only the owner decides', (
      tester,
    ) async {
      sessions.profile = const AccountProfile(email: 'alice@example.test');
      people.put(
        group,
        'bobbob99',
        const Person(name: 'Bob', avatar: Avatar.glasses),
      );
      await open(tester, role: MemberRole.viewer);
      // Nobody has to do anything to be known: at first by their email address.
      expect(people.calls, ['book a alice@example.test']);
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();
      ledgers.members.add(const [
        Member(uid: 'bobbob99', role: MemberRole.admin, active: true),
        Member(uid: 'alice', role: MemberRole.viewer, active: true),
        Member(uid: 'carol777', role: MemberRole.viewer, active: true),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Bob'), findsOneWidget);
      expect(find.text('alice@example.test (you)'), findsOneWidget);
      expect(find.byType(AvatarPicture), findsOneWidget);
      // Whoever has an old app has no name yet.
      expect(find.text('Member carol7'), findsOneWidget);
      expect(find.byIcon(Icons.adaptive.more), findsNothing);
      // Two of the same name are told apart by something nobody can choose.
      people.put(group, 'carol777', const Person(name: 'bob'));
      await tester.pumpAndSettle();
      expect(find.text('Bob (bobbob)'), findsOneWidget);
      expect(find.text('bob (carol7)'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('a name that cannot be told does not disturb the book', (
      tester,
    ) async {
      sessions.profile = const AccountProfile(email: 'alice@example.test');
      people.failure = const RemoteFailure(RemoteProblem.denied);
      await open(tester, role: MemberRole.viewer);
      expect(find.text('Goa trip'), findsOneWidget);
      expect(people.calls, hasLength(1), reason: 'and is not tried forever');
      await finish(tester);
    });

    testWidgets('sharing: a personal book says how to get one for others', (
      tester,
    ) async {
      await pumpApp(tester);
      await emit(tester, const VerifiedSession('alice'));
      confirm(kind: BookKind.personal);
      await tester.pumpAndSettle();
      confirm(kind: BookKind.personal);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Goa trip'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Invite someone'));
      await tester.pumpAndSettle();
      expect(find.text('This book is only for you'), findsOneWidget);
      await tester.tap(find.text('New group book'));
      await tester.pumpAndSettle();
      // Already chosen, so that nobody makes a second personal one by mistake.
      await tester.enterText(find.byType(TextFormField), 'Flat 12');
      await tester.ensureVisible(find.text('Create book'));
      await tester.tap(find.text('Create book'));
      await tester.pumpAndSettle();
      expect(ledgers.drafts.single.kind, BookKind.group);
      await finish(tester);
    });

    testWidgets('members: the owner is fixed and others can be changed', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();
      // Offline this can take long. Nobody may get stuck here.
      expect(find.textContaining('Connect to see the members'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();
      ledgers.members.add(const [
        Member(uid: 'alice', role: MemberRole.admin, active: true),
        Member(uid: 'bobbob99', role: MemberRole.viewer, active: true),
      ]);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.adaptive.more), findsOneWidget);
      await tester.tap(find.byIcon(Icons.adaptive.more));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make editor'));
      await tester.pumpAndSettle();
      expect(ledgers.calls, ['member bobbob99 editor true']);

      ledgers.members.add(const [
        Member(uid: 'alice', role: MemberRole.admin, active: true),
        Member(uid: 'bobbob99', role: MemberRole.editor, active: false),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Suspended'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.adaptive.more));
      await tester.pumpAndSettle();
      expect(find.text('Make editor'), findsNothing);
      await tester.tap(find.text('Restore as viewer'));
      await tester.pumpAndSettle();
      expect(ledgers.calls.last, 'member bobbob99 viewer true');
      await finish(tester);
    });

    testWidgets('invitation: replacing a working code asks first', (
      tester,
    ) async {
      const shown = 'The code is A B C D 2 3 4 5';
      await open(tester);
      await tester.tap(find.text('Invitation code'));
      await tester.pumpAndSettle();
      final live = InviteStatus(
        code: 'ABCD2345',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );
      invites.status.add(live);
      await tester.pumpAndSettle();
      // Nobody can read it over a shoulder.
      expect(find.bySemanticsLabel('The code is hidden'), findsOneWidget);
      expect(find.bySemanticsLabel(shown), findsNothing);
      await tester.tap(find.byTooltip('Show code'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(shown), findsOneWidget);
      await tester.tap(find.text('Replace code'));
      await tester.pumpAndSettle();
      expect(invites.calls, isEmpty);
      await tester.tap(find.text('Replace'));
      await tester.pumpAndSettle();
      expect(invites.calls, ['issue 168 ABCD2345']);

      // Only these three can be chosen.
      for (final days in ['7 days', '30 days', '60 days']) {
        expect(find.text(days), findsWidgets);
      }
      expect(find.text('1 day'), findsNothing);
      await tester.ensureVisible(find.text('60 days'));
      await tester.tap(find.text('60 days'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Replace code'));
      await tester.tap(find.text('Replace code'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Replace'));
      await tester.pumpAndSettle();
      expect(invites.calls.last, 'issue 1440 ABCD2345');

      invites.status.add(
        InviteStatus(
          code: 'ABCD2345',
          expiresAt: DateTime.now().subtract(const Duration(seconds: 1)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(shown), findsNothing);
      expect(find.text('The last code has expired.'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('join: typing mistakes are free and the wait counts down', (
      tester,
    ) async {
      await pumpApp(tester);
      await emit(tester, const VerifiedSession('alice'));
      await tester.tap(find.bySemanticsLabel('Join a book'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ABCD0123');
      await tester.tap(find.text('Join'));
      await tester.pumpAndSettle();
      expect(invites.calls, isEmpty);

      invites.failure = const RemoteFailure(
        RemoteProblem.coolingDown,
        retryAfter: Duration(seconds: 3),
      );
      await tester.enterText(find.byType(TextField), ' abcd2345 ');
      await tester.tap(find.text('Join'));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('in 3 seconds'), findsOneWidget);
      FilledButton button() => tester.widget(find.byType(FilledButton));
      expect(button().onPressed, isNull);
      await tester.pump(const Duration(seconds: 3));
      expect(button().onPressed, isNotNull);

      invites.failure = const RemoteFailure(RemoteProblem.invalidCode);
      await tester.tap(find.text('Join'));
      await tester.pumpAndSettle();
      expect(find.textContaining('This code does not work'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('signing out warns about unsent changes and keeps them', (
      tester,
    ) async {
      opener.unsent = 2;
      await pumpApp(tester);
      await emit(tester, const VerifiedSession('alice'));
      await tester.tap(find.byTooltip('Sign out'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('2 changes have not been sent'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(sessions.calls, isEmpty);
      await tester.tap(find.byTooltip('Sign out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out').last);
      await tester.pumpAndSettle();
      expect(sessions.calls, ['signOut']);
      await finish(tester);
    });

    testWidgets('the web version never promises to keep anything', (
      tester,
    ) async {
      for (final (unsent, text) in [
        (0, 'keeps nothing on this device'),
        (1, '1 change has not been sent. This web version cannot keep them'),
      ]) {
        sessions = FakeSessions();
        opener = FakeOpener()
          ..keepsData = false
          ..unsent = unsent;
        await pumpApp(tester);
        await emit(tester, const VerifiedSession('alice'));
        await tester.tap(find.byTooltip('Sign out'));
        await tester.pumpAndSettle();
        expect(find.textContaining(text), findsOneWidget);
        expect(find.textContaining('stay'), findsNothing);
        await finish(tester);
      }
    });

    testWidgets('a failed sync is reported while saved books stay open', (
      tester,
    ) async {
      syncFailure = const RemoteFailure(RemoteProblem.quota);
      await pumpApp(tester);
      await emit(tester, const VerifiedSession('alice'));
      expect(find.textContaining('daily limit'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Book of alice'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('the app switcher sees a cover, dialogs included', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await pumpApp(tester);
      await emit(tester, const VerifiedSession('alice'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.text('PaisaBook'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('PaisaBook'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
      await finish(tester);
    });
  });

  test('every session has exactly one home', () {
    String? go(Session? s, String at) =>
        redirectFor(s == null ? const AsyncLoading() : AsyncData(s), at);
    expect(go(null, Routes.books), Routes.loading);
    expect(go(const SignedOut(), Routes.books), Routes.signIn);
    expect(go(const UnverifiedSession('a'), Routes.books), Routes.verifyEmail);
    expect(go(const VerifiedSession('a'), Routes.signIn), Routes.books);
    expect(go(const VerifiedSession('a'), Routes.books), isNull);
    expect(go(const VerifiedSession('a'), '/bookshelf'), Routes.books);
    expect(
      redirectFor(AsyncError(Exception(), StackTrace.empty), Routes.books),
      Routes.sessionError,
    );
  });

  group('startup', () {
    testWidgets('no emulator: explains, stays local, and retries', (
      tester,
    ) async {
      var attempts = 0;
      final lines = <String>[];
      await tester.pumpWidget(
        StartupGate(
          log: SafeLog(lines.add),
          start: () async {
            if (attempts++ == 0) throw const EmulatorUnavailableException();
            return testConfig;
          },
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: Text('started'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Local test services are not running'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('started'), findsOneWidget);
      expect(lines, [
        'startupFailed error=emulatorUnavailable',
        'startupReady',
      ]);
    });

    testWidgets('a bad build offers no way past', (tester) async {
      await tester.pumpWidget(
        StartupGate(
          log: SafeLog((_) {}),
          start: () async => throw const ConfigurationException(
            ConfigurationProblem.emulatorInReleaseBuild,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('This build is not set up correctly'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });
  });
}
