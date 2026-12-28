import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/app/routes.dart';
import 'package:paisabook/data/place/place_device.dart';
import 'package:paisabook/data/repositories/book_directory.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/domain/book.dart';
import 'package:paisabook/domain/book_picture.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/domain/invite.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/domain/person.dart';
import 'package:paisabook/domain/place.dart';
import 'package:paisabook/features/books/book_head.dart';
import 'package:paisabook/features/books/book_switcher.dart';
import 'package:paisabook/sync/event_source.dart';

import 'entry_fixtures.dart';
import 'fake_server.dart';
import 'fakes.dart';
import 'test_app.dart';

/// The screen of a device, and what its own bars cover of it.
@immutable
class PhoneShape {
  const PhoneShape(this.name, this.size, this.bars);

  final String name;
  final Size size;
  final EdgeInsets bars;

  static const gestures = PhoneShape(
    'Android with gestures',
    Size(412, 915),
    EdgeInsets.only(top: 40, bottom: 24),
  );
  static const buttons = PhoneShape(
    'Android with three buttons',
    Size(360, 780),
    EdgeInsets.only(top: 28, bottom: 48),
  );
  static const island = PhoneShape(
    'iPhone with an island',
    Size(393, 852),
    EdgeInsets.only(top: 59, bottom: 34),
  );
  static const lying = PhoneShape(
    'phone lying on its side',
    Size(844, 390),
    EdgeInsets.fromLTRB(47, 0, 48, 21),
  );
  static const tablet = PhoneShape(
    'tablet',
    Size(800, 1280),
    EdgeInsets.only(top: 24, bottom: 24),
  );
  static const window = PhoneShape('window', Size(1280, 800), EdgeInsets.zero);
}

/// Walks through every screen of the app with a filled book, and calls [look] at each.
class Tour {
  Tour(this.tester, {required this.look, this.around});

  final WidgetTester tester;

  /// Gets the name of the screen that is open. Nothing moves any more.
  final Future<void> Function(String screen) look;

  /// What stands around the app, such as a frame to take pictures of.
  final Widget Function(Widget app)? around;

  final sessions = FakeSessions();
  final source = FakeBookSource();
  final ledgers = FakeLedgers();
  final invites = FakeInvites();
  final people = FakePeople();
  final erasure = FakeErasure();
  final events = _Books();
  final place = FakePlaceDevice()
    ..explained = false
    ..state = PlacePermission.notAsked;

  static final _beach = Place.measured(15.2993264, 74.1239961, 12)!;
  static final goa = 'a' * 32;
  static final home = '3b' * 16;
  static final shop = '7c' * 16;

  Future<void> start(
    PhoneShape phone,
    Brightness brightness,
    double scale,
  ) async {
    useStillDevice(tester);
    final bars = FakeViewPadding(
      left: phone.bars.left * 2,
      top: phone.bars.top * 2,
      right: phone.bars.right * 2,
      bottom: phone.bars.bottom * 2,
    );
    tester.view
      ..devicePixelRatio = 2
      ..physicalSize = phone.size * 2
      ..padding = bars
      ..viewPadding = bars;
    tester.platformDispatcher
      ..platformBrightnessTestValue = brightness
      ..textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    _fill();
    final app = testApp(
      sessions: sessions,
      opener: FakeOpener(),
      source: source,
      events: events,
      ledgers: ledgers,
      invites: invites,
      people: people,
      erasure: erasure,
      photoSource: () async => null,
      placeDevice: place,
    );
    await tester.pumpWidget(around?.call(app) ?? app);
    await tester.pump();
  }

  void _fill() {
    final now = DateTime.now();
    var id = 1;
    void add(
      String book,
      int daysAgo,
      int rupees,
      String category, {
      PaymentMode mode = PaymentMode.upi,
      String note = '',
      String by = 'alice',
      Place? place,
    }) => events
        .of(book)
        .server
        .write(
          by,
          EntryEvent.create(
            opId: opId(id++),
            actor: by,
            patch: EntryPatch(
              money: rupees > 0 ? credit(rupees * 100) : debit(-rupees * 100),
              category: category,
              paymentMode: mode,
              note: note,
              place: place,
              occurredAtMicros: DateTime(
                now.year,
                now.month,
                now.day - daysAgo,
                9 + id % 9,
              ).microsecondsSinceEpoch,
            ),
          ),
        );

    add(goa, 26, 42000, 'Salary', mode: PaymentMode.bank, note: 'Trip fund');
    add(goa, 22, -8400, 'Travel', note: 'Train tickets, Mumbai to Madgaon');
    add(goa, 17, -12500, 'Rent', mode: PaymentMode.card, note: 'Villa deposit');
    add(goa, 12, 6000, 'Priya', note: 'Her share');
    add(goa, 6, -2350, 'Shopping', mode: PaymentMode.cash);
    add(
      goa,
      1,
      -1840,
      'Food › Lunch',
      note: 'Fish thali for four',
      by: 'bobbob99',
      place: _beach,
    );
    add(goa, 1, -640, 'Taxi', mode: PaymentMode.cash);
    add(goa, 0, -1275, 'Food › Dinner', note: 'Beach shack', by: 'bobbob99');
    add(home, 20, 85000, 'Salary', mode: PaymentMode.bank);
    add(home, 18, -24000, 'Rent', mode: PaymentMode.bank);
    add(home, 9, -3180, 'Bills', note: 'Electricity');
    add(home, 2, -1460, 'Food');
    add(shop, 40, 1200, 'Sales');
  }

  void _confirmBooks() {
    source.membershipUpdates.add([
      for (final id in [goa, home, shop])
        RemoteMembership(ledgerId: id, role: MemberRole.admin, active: true),
    ]);
    for (final (id, bookName, kind, archived, scene) in [
      (goa, 'Goa trip', BookKind.group, false, Scene.beach),
      (home, 'Home', BookKind.personal, false, null),
      (shop, 'Old shop', BookKind.group, true, Scene.shop),
    ]) {
      source.ledgerUpdates.add(
        RemoteLedger(
          id: id,
          name: bookName,
          kind: kind,
          ownerUid: 'alice',
          archived: archived,
          picture: scene == null ? null : ScenePicture(scene),
        ),
      );
    }
  }

  /// Signs in at once, for whoever wants to walk around alone.
  Future<void> enter() async {
    place.explained = true;
    // A skeleton moves until the books are there, so nothing settles before.
    Future<void> wait() async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    sessions.controller.add(const VerifiedSession('alice'));
    await wait();
    _confirmBooks();
    await wait();
    _confirmBooks();
    await wait();
    await tester.pumpAndSettle();
  }

  Future<void> goTo(String location) => _go(location);

  /// The server says once more which books there are.
  void confirmBooks() => _confirmBooks();

  Future<void> play() async {
    sessions.controller.add(const SignedOut());
    await _look('00-first-start');
    await _tap(find.text('Allow location'));
    await tester.pumpAndSettle();
    // Until the message about it has left.
    await tester.pump(const Duration(seconds: 6));
    await _look('01-sign-in');
    await _tap(find.text('Use email and password'));
    await _look('01b-email');
    await _tap(find.text('Create an account'));
    await _look('01c-register');
    sessions.controller.add(const UnverifiedSession('alice'));
    await _look('01d-verify');
    sessions.controller.addError(Exception('broken'));
    await _look('01e-error');
    sessions.profile = const AccountProfile(
      name: 'Asha Patil',
      email: 'asha@example.test',
      usesGoogle: true,
    );
    sessions.controller.add(const VerifiedSession('alice'));
    await tester.pumpAndSettle();
    _confirmBooks();
    await tester.pumpAndSettle();
    _confirmBooks();
    await _go(Routes.book(shop));
    await _look('02-empty');
    for (final book in [home, goa]) {
      await _go(Routes.book(book));
      await tester.pump(const Duration(seconds: 1));
      await _go(Routes.books);
    }
    await _look('03-books');
    await _go(Routes.account);
    await _look('03b-account');
    await _tap(find.text('Change username and picture'));
    await _look('03d-profile');
    await _tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await _tap(find.text('Delete account and erase data'));
    await _look('03e-delete');
    await tester.enterText(find.byKey(const Key('erase-word')), 'confirm');
    await tester.pumpAndSettle();
    await _tap(find.byKey(const Key('erase')));
    erasure.step('Goa trip', 1, 4);
    await tester.pumpAndSettle();
    await _look('03f-deleting');
    erasure.fail(const RemoteFailure(RemoteProblem.offline));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('erase')));
    await _look('03g-stopped');
    await _go(Routes.account);
    await _tap(find.text('Sign out'));
    await _look('03c-sign-out');
    await _tap(find.text('Cancel'));
    await _go(Routes.book(goa));
    await tester.pump(const Duration(seconds: 1));
    await _look('04-transactions');
    for (final (number, sign) in [
      ('05-balance', 'Balance'),
      ('06-trend', 'Balance over time'),
      ('07-calendar', 'Calendar'),
      ('08-bars', 'Month by month'),
      ('04b-categories', 'Categories of a month'),
    ]) {
      await _tap(find.byTooltip(sign));
      await _look(number);
    }
    await _tap(find.byType(BookPill));
    await _look('08b-switcher');
    await tester.tapAt(const Offset(100, 70));
    await tester.pumpAndSettle();
    final food = find.descendant(
      of: find.byType(BookHead),
      matching: find.text('Food'),
    );
    await _tap(food);
    await _look('04c-parts');
    await _tap(find.bySemanticsLabel('Category distribution'));
    await _look('26-distribution');
    final row = find.bySemanticsLabel(RegExp('^Food, '));
    await _tap(row);
    await _look('27-history');
    await _tap(find.byTooltip('Show all entries'));
    await _look('28-history-all');
    await _go(Routes.book(goa));
    await _tap(find.bySemanticsLabel('Accounts'));
    await _look('09-accounts');
    await _go(Routes.money(goa, PaymentMode.cash));
    await _look('09b-cash');
    await tester.enterText(find.byKey(const Key('quick-amount')), '1840÷4');
    await _look('09c-cash-typed');
    await _go(Routes.book(goa));
    await _tap(find.bySemanticsLabel('Transactions'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, -520),
    );
    await _look('10-scrolled');
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 900));
    await tester.pumpAndSettle();
    await _tap(find.bySemanticsLabel('Expense').last);
    await tester.pumpAndSettle();
    place.find(12);
    await _look('11-expense');
    await _tap(find.byKey(const Key('place')));
    await _look('11b-place');
    await _tap(find.text('Done'));
    await _tap(find.byKey(const Key('save')));
    await _look('11c-mistake');
    await tester.enterText(find.byKey(const Key('category')), 'Food');
    await tester.enterText(find.byKey(const Key('note')), 'Fish thali');
    await tester.enterText(find.byKey(const Key('amount')), '1840÷4');
    await _tap(find.bySemanticsLabel('Calculator'));
    await _look('12-expense-sum');
    await _tap(find.text('All'));
    await _look('12b-categories');
    await tester.enterText(find.byKey(const Key('category-search')), 'food');
    await tester.pumpAndSettle();
    await _tap(find.byTooltip('More for Food'));
    await tester.pumpAndSettle();
    await _look('12d-hold');
    await _tap(find.text('Add subcategory'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('category-name')), 'Breakfast');
    await _look('12e-subcategory');
    await _tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('category-search')), '');
    await tester.pumpAndSettle();
    await _tap(find.byTooltip('New category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('category-name')), 'Petrol');
    await _look('12c-new-category');
    for (var i = 0; i < 2; i++) {
      await _tap(find.byTooltip('Close').last);
      await tester.pumpAndSettle();
    }
    await _go(Routes.newEntry(goa, direction: Direction.credit));
    await _look('13-income');
    await _go(Routes.book(goa));
    await _tap(find.text('Menu'));
    await _look('14-menu');
    await tester.tapAt(tester.view.physicalSize.bottomRight(Offset.zero) / 2.1);
    await tester.pumpAndSettle();
    await _tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'food');
    await _look('15-search');
    await _tap(find.byTooltip('Filter entries'));
    await _look('16-filter');
    await _tap(find.text('Apply'));
    await tester.pumpAndSettle();
    await _go(Routes.entry(goa, opId(6)));
    await _look('17-entry');
    await _go(Routes.entry(goa, opId(7)));
    await _look('17b-no-place');
    await _go(Routes.editEntry(goa, opId(7)));
    await _look('17c-edit');
    await _go(Routes.categories(goa));
    await _look('17d-all-categories');
    await _go(Routes.join);
    await tester.enterText(find.byType(TextField), 'abcd2');
    await _look('18-join');
    await _go(Routes.manage(goa));
    await _look('19-manage');
    await _tap(find.text('Change photo'));
    await _look('19b-photo');
    await tester.tapAt(const Offset(20, 60));
    await tester.pumpAndSettle();
    await _go(Routes.invite(goa));
    invites.status.add(
      InviteStatus(
        code: 'K7PM4XQ9',
        expiresAt: DateTime.now().add(const Duration(hours: 24)),
      ),
    );
    await tester.pumpAndSettle();
    await _tap(find.byTooltip('Show code'));
    await _look('20-invite');
    await _go(Routes.members(goa));
    await _look('21-waiting');
    ledgers.members.add(const [
      Member(uid: 'alice', role: MemberRole.admin, active: true),
      Member(uid: 'bobbob99', role: MemberRole.editor, active: true),
      Member(uid: 'xk2priya', role: MemberRole.viewer, active: false),
    ]);
    people
      ..put(goa, 'bobbob99', const Person(name: 'Ravi', avatar: Avatar.waves))
      ..put(
        goa,
        'xk2priya',
        const Person(
          name: 'priya.with.a.very.long.address@example.test',
          avatar: Avatar.bloom,
        ),
      );
    await tester.pumpAndSettle();
    await _look('22-members');
    await _go(Routes.newBook);
    await _look('23-new-book');
    await _go(Routes.newEntry(goa));
    events.of(goa).connect(value: false);
    await tester.enterText(find.byKey(const Key('category')), 'Taxi');
    await tester.enterText(find.byKey(const Key('amount')), '350');
    await tester.pumpAndSettle();
    await _tap(find.byKey(const Key('save')));
    await tester.pump(const Duration(milliseconds: 100));
    await _look('24-saved-offline');
    await tester.pump(const Duration(seconds: 12));
    await _go(Routes.unsent);
    await _look('25-unsent');
  }

  /// Brings it into view first, like somebody who looks for it.
  Future<void> _tap(FinderBase<Element> what) async {
    await tester.pumpAndSettle();
    if (what.evaluate().isEmpty) await _searchFor(what);
    if (what.evaluate().isEmpty) {
      throw StateError('After "$_last": nothing found for $what');
    }
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
  }

  /// Lists build a row only when it comes into view.
  Future<void> _searchFor(FinderBase<Element> what) async {
    for (final element in find.byType(Scrollable).hitTestable().evaluate()) {
      final position =
          ((element as StatefulElement).state as ScrollableState).position;
      if (position.axis != Axis.vertical) continue;
      while (position.pixels < position.maxScrollExtent) {
        position.jumpTo(min(position.pixels + 100, position.maxScrollExtent));
        await tester.pump();
        if (what.evaluate().isNotEmpty) return;
      }
    }
  }

  String _last = 'start';

  Future<void> _go(String location) async {
    final context = tester.element(find.byType(Scaffold).first);
    GoRouter.of(context).go(location);
    await tester.pumpAndSettle();
  }

  Future<void> _look(String screen) async {
    await tester.pumpAndSettle();
    _last = screen;
    await look(screen);
  }

  Future<void> stop() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  }
}

/// A separate server for each book.
class _Books implements EventSource {
  final _devices = <String, FakeDevice>{};

  FakeDevice of(String ledgerId) => _devices[ledgerId] ??= FakeDevice(
    FakeServer()
      ..setRole('alice', 'admin')
      ..setRole('bobbob99', 'editor'),
    'alice',
  );

  @override
  Future<EntryEvent?> fetch(String ledgerId, String opId) =>
      of(ledgerId).fetch(ledgerId, opId);

  @override
  Future<void> send(String ledgerId, EntryEvent event) =>
      of(ledgerId).send(ledgerId, event);

  @override
  Future<void> settleEarlierWrites() async {}

  @override
  Stream<EventSnapshot> watch(String ledgerId) => of(ledgerId).watch(ledgerId);

  @override
  Stream<List<EntryEvent>> watchSince(String ledgerId, ServerTime since) =>
      of(ledgerId).watchSince(ledgerId, since);
}
