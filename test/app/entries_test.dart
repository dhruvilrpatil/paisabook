import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/data/repositories/book_directory.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/domain/book.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/features/books/book_head.dart';
import 'package:paisabook/features/books/book_switcher.dart';
import 'package:paisabook/features/entries/timeline.dart';
import 'package:paisabook/ui/month_grid.dart';
import 'package:paisabook/ui/pill_nav.dart';

import '../support/entry_fixtures.dart';
import '../support/fake_server.dart';
import '../support/fakes.dart';
import '../support/test_app.dart';

final book = 'a' * 32;

void main() {
  late FakeSessions sessions;
  late FakeBookSource source;
  late FakeServer server;
  late FakeDevice device;
  late String bookName;

  setUp(() {
    sessions = FakeSessions();
    source = FakeBookSource();
    server = FakeServer()..setRole('alice', 'admin');
    device = FakeDevice(server, 'alice');
    bookName = 'Goa trip';
  });

  void membership({
    MemberRole role = MemberRole.admin,
    bool active = true,
    bool archived = false,
  }) {
    source.membershipUpdates.add([
      RemoteMembership(ledgerId: book, role: role, active: active),
    ]);
    source.ledgerUpdates.add(
      RemoteLedger(
        id: book,
        name: bookName,
        kind: BookKind.group,
        ownerUid: 'alice',
        archived: archived,
      ),
    );
  }

  Future<void> open(
    WidgetTester tester, {
    MemberRole role = MemberRole.admin,
    bool archived = false,
    bool moving = false,
    bool keepsData = true,
  }) async {
    if (!moving) useStillDevice(tester);
    // “Checking connection” keeps moving, so nothing settles before the server
    // has answered.
    Future<void> wait() => moving
        ? tester.pump(const Duration(milliseconds: 400))
        : tester.pumpAndSettle();
    await tester.pumpWidget(
      testApp(
        sessions: sessions,
        opener: FakeOpener()..keepsData = keepsData,
        source: source,
        events: device,
      ),
    );
    await tester.pump();
    sessions.controller.add(const VerifiedSession('alice'));
    for (var i = 0; i < 5; i++) {
      await wait();
    }
    membership(role: role);
    await wait();
    await wait();
    membership(role: role, archived: archived);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(bookName));
    await tester.pump();
    await tester.tap(find.text(bookName));
    await tester.pumpAndSettle();
  }

  // Lets sends, confirmations and Drift finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  }

  /// The balance itself, whatever other amounts are the same.
  Finder balance(String amount) => find.descendant(
    of: find.byKey(BookPill.balanceKey),
    matching: find.text(amount),
  );
  Finder inRow(String text) =>
      find.descendant(of: find.byType(EntryRow), matching: find.text(text));
  Finder nav(String label) => find.descendant(
    of: find.byType(PillNav),
    matching: find.text(label.toUpperCase()),
  );
  final amount = find.byKey(const Key('amount'));
  final category = find.byKey(const Key('category'));
  final note = find.byKey(const Key('note'));
  final save = find.byKey(const Key('save'));

  /// Records an entry the way people do. The panel closes when it is saved.
  Future<void> record(
    WidgetTester tester,
    String rupees,
    String name, {
    String type = 'Expense',
  }) async {
    await tester.tap(nav(type));
    await tester.pumpAndSettle();
    await tester.enterText(amount, rupees);
    await tester.enterText(category, name);
    await tester.tap(save);
    await tester.pumpAndSettle();
  }

  /// Brings a row up, away from the bar that floats at the bottom.
  Future<void> bringUp(WidgetTester tester, Finder row) async {
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester, String line) async {
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(line));
    await tester.pumpAndSettle();
  }

  Future<void> openFilter(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filter entries'));
    await tester.pumpAndSettle();
  }

  /// Rows further down are only made when they come into view.
  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    // Typing scrolls to the cursor in the next frame. Let that happen first.
    await tester.pumpAndSettle();
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
  }

  testWidgets('add an entry: refused input, one save per form, then synced', (
    tester,
  ) async {
    await open(tester);
    expect(balance('₹0.00'), findsOneWidget);
    await tester.tap(nav('Expense'));
    await tester.pumpAndSettle();
    expect(find.text('New entry'), findsOneWidget);
    await tester.enterText(amount, '1,000');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.textContaining('without commas'), findsOneWidget);
    // The amount comes first. The category is asked for when it is right.
    expect(find.text('Categories'), findsNothing);

    await tester.enterText(amount, '99.5');
    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();
    // Once corrected, the message goes away without saving again.
    expect(find.textContaining('without commas'), findsNothing);
    // Two taps before the screen can react.
    await tester.tap(save);
    await tester.tap(save, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('New entry'), findsNothing);
    expect(balance('−₹99.50'), findsOneWidget);
    expect(inRow('−₹99.50'), findsOneWidget);
    await settle(tester);
    expect(server.events, hasLength(1));
    final event = server.events.values.single;
    expect(event.patch.money, debit(9950));
    expect(event.patch.note, '');
    expect(find.textContaining('Synced ·'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('the keypad types, corrects and calculates', (tester) async {
    await open(tester);
    await tester.tap(nav('Expense'));
    await tester.pumpAndSettle();
    Future<void> press(List<String> keys) async {
      for (final key in keys) {
        await tester.tap(find.bySemanticsLabel(key));
        await tester.pump();
      }
    }

    String typed() => tester.widget<TextFormField>(amount).controller!.text;
    await press(['1', '8', '4', '5', 'Delete the last one', '0', 'point', '5']);
    expect(typed(), '1840.5');
    expect(find.text('= ₹1,840.50'), findsOneWidget);
    await press(['Clear the amount', '9', 'double zero', 'Clear the amount']);
    expect(typed(), '');
    expect(find.bySemanticsLabel('divided by'), findsNothing);
    await press(['1', '8', '4', '0', 'Calculator']);
    await tester.pumpAndSettle();
    await press(['divided by', '4', 'plus', '0', 'point', '2', '5']);
    expect(typed(), '1840÷4+0.25');
    expect(find.text('= ₹460.25'), findsOneWidget);
    await tester.tap(find.text('Food'));
    await tester.tap(save);
    await settle(tester);
    expect(server.events.values.single.patch.money, debit(46025));
    await finish(tester);
  });

  testWidgets('an entry without a date gets the moment it was saved', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(nav('Income'));
    await tester.pumpAndSettle();
    expect(find.text('Date: now'), findsOneWidget);
    await tester.enterText(amount, '10');
    await tester.enterText(category, 'Gift');
    final before = DateTime.now().microsecondsSinceEpoch;
    await tester.tap(save);
    await settle(tester);
    final patch = server.events.values.single.patch;
    expect(patch.money, credit(1000));
    expect(patch.occurredAtMicros, greaterThanOrEqualTo(before));
    await finish(tester);
  });

  testWidgets('the category can be chosen last, which saves', (tester) async {
    await open(tester);
    Future<void> press(String rupees) async {
      await tester.tap(nav('Expense'));
      await tester.pumpAndSettle();
      await tester.enterText(amount, rupees);
      // Two taps before the screen can react open one list.
      await tester.tap(save);
      await tester.tap(save, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Categories'), findsOneWidget);
    }

    await press('333');
    await tester.tap(find.text('Bills'));
    await settle(tester);
    expect(find.text('New entry'), findsNothing);
    expect(server.events.values.single.patch.category, 'Bills');
    expect(server.events.values.single.patch.money, debit(33300));

    await press('50');
    await tester.tap(find.text('Skip'));
    await settle(tester);
    expect(server.events, hasLength(2));
    expect(inRow('Other'), findsOneWidget);

    // Closing the list saves nothing, and what was typed is still there.
    await press('70');
    await tester.tap(find.byTooltip('Close').last);
    await settle(tester);
    expect(server.events, hasLength(2));
    expect(find.text('New entry'), findsOneWidget);
    expect(tester.widget<TextFormField>(amount).controller!.text, '70');

    // Without pressing the button it is only a choice.
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('Skip'), findsNothing);
    await tester.tap(find.text('Water'));
    await settle(tester);
    expect(server.events, hasLength(2));
    await tester.tap(save);
    await settle(tester);
    expect(server.events.values.last.patch.category, 'Water');
    await finish(tester);
  });

  testWidgets('long words in Indian scripts are refused with a clear message', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(nav('Expense'));
    await tester.pumpAndSettle();
    await tester.enterText(amount, '10');
    // One letter to the eye, two characters when it is stored.
    await tester.enterText(category, 'की' * 40);
    await tester.enterText(note, 'की' * 300);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Use a shorter category.'), findsOneWidget);
    expect(find.text('Use a shorter note.'), findsOneWidget);
    await tester.enterText(category, 'की' * 30);
    await tester.enterText(note, 'की' * 250);
    await tester.tap(save);
    await settle(tester);
    final patch = server.events.values.single.patch;
    expect(patch.category, 'की' * 30);
    expect(patch.note, 'की' * 250);
    await finish(tester);
  });

  testWidgets('closing the panel saves nothing', (tester) async {
    await open(tester);
    await tester.tap(nav('Expense'));
    await tester.pumpAndSettle();
    await tester.enterText(amount, '10');
    await tester.enterText(category, 'Taxi');
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    expect(server.events, isEmpty);
    expect(balance('₹0.00'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('offline: saved at once, marked, and sent on return', (
    tester,
  ) async {
    server.write('alice', created(1, credit(100000), by: 'alice'));
    await open(tester);
    expect(balance('₹1,000.00'), findsOneWidget);
    await tester.tap(find.byTooltip('Balance'));
    device.connect(value: false);
    await tester.pump(const Duration(seconds: 11));
    expect(find.textContaining('Offline · last synced'), findsOneWidget);

    await record(tester, '200', 'Taxi');
    expect(balance('₹800.00'), findsOneWidget);
    expect(find.textContaining('Confirmed balance: ₹1,000.00'), findsOneWidget);
    expect(
      find.text('Saved on this device · 1 waiting to be sent'),
      findsOneWidget,
    );
    expect(find.textContaining('Not sent yet'), findsOneWidget);
    expect(find.textContaining('Synced ·'), findsNothing);

    device.connect(value: true);
    await settle(tester);
    expect(server.events, hasLength(2));
    expect(find.textContaining('Confirmed balance'), findsNothing);
    expect(find.textContaining('Synced ·'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a browser never says that something is kept on it', (
    tester,
  ) async {
    server.write('alice', created(1, credit(100000), by: 'alice'));
    await open(tester, keepsData: false);
    device.connect(value: false);
    await tester.pump(const Duration(seconds: 11));
    await record(tester, '200', 'Taxi');
    expect(
      find.text('Keep this page open · 1 waiting to be sent'),
      findsOneWidget,
    );
    expect(find.textContaining('on this device'), findsNothing);
    device.connect(value: true);
    await settle(tester);
    expect(server.events, hasLength(2));
    expect(find.textContaining('Keep this page open'), findsNothing);
    await finish(tester);
  });

  testWidgets('a book never downloaded shows no balance', (tester) async {
    device.online = false;
    await open(tester);
    expect(find.text('Connecting to download this book…'), findsOneWidget);
    expect(find.textContaining('₹'), findsNothing);
    await tester.pump(const Duration(seconds: 11));
    expect(find.text('Connect to download this book.'), findsOneWidget);
    expect(find.textContaining('₹'), findsNothing);
    expect(nav('Expense'), findsNothing);
    device.connect(value: true);
    await settle(tester);
    expect(balance('₹0.00'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('editing a note leaves the amount alone', (tester) async {
    server.write('alice', created(1, debit(4350), by: 'alice'));
    await open(tester);
    await tester.tap(inRow('Food'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit entry'), findsOneWidget);
    expect(find.text('43.50'), findsOneWidget);
    await tester.enterText(note, 'Lunch');
    await tester.tap(save);
    await settle(tester);
    final edit = server.events.values.last;
    expect(edit.kind, EventKind.edit);
    expect(edit.patch.fields, {EntryField.note});
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('Note: Lunch'), findsOneWidget, reason: 'in the history');
    await finish(tester);
  });

  testWidgets('history keeps the losing change and can use it again', (
    tester,
  ) async {
    server
      ..setRole('bob', 'editor')
      ..write('alice', created(1, debit(25000), by: 'alice'))
      ..write(
        'alice',
        changed(
          2,
          1,
          EntryPatch(money: debit(26000)),
          by: 'alice',
          creator: 'alice',
        ),
      )
      ..write(
        'bob',
        changed(
          3,
          1,
          EntryPatch(money: debit(30000)),
          by: 'bob',
          creator: 'alice',
        ),
      );
    await open(tester);
    await tester.tap(inRow('Food'));
    await tester.pumpAndSettle();
    expect(find.text('−₹300.00'), findsOneWidget);
    expect(find.text('Member bob changed it'), findsOneWidget);
    expect(find.text('Amount: −₹260.00 (replaced later)'), findsOneWidget);
    expect(find.textContaining('Someone else changed'), findsNWidgets(2));
    await tapVisible(tester, find.text('Use these values again').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use them'));
    await settle(tester);
    expect(server.events.values.last.patch.money, debit(26000));
    await finish(tester);
  });

  testWidgets('a deleted entry leaves the balance but not the history', (
    tester,
  ) async {
    server.write('alice', created(1, debit(500), by: 'alice'));
    await open(tester);
    await tester.tap(inRow('Food'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Delete entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.textContaining('It does not count'), findsOneWidget);
    expect(find.text('You deleted it'), findsOneWidget);
    expect(find.byTooltip('Edit'), findsNothing);
    await tester.tap(find.text('Copy to a new entry'));
    await tester.pumpAndSettle();
    expect(find.text('5.00'), findsOneWidget);
    await tester.tap(save);
    await settle(tester);
    final copy = server.events.values.last;
    expect(copy.kind, EventKind.create);
    expect(copy.opId, isNot(opId(1)));
    await finish(tester);
  });

  testWidgets('a filter shows a subtotal and never changes the balance', (
    tester,
  ) async {
    server
      ..write('alice', created(1, credit(100000), by: 'alice'))
      ..write('alice', created(2, debit(20000), by: 'alice'));
    await open(tester);
    await openFilter(tester);
    await tester.tap(find.text('Any').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expense').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.text('Filtered subtotal: −₹200.00'), findsOneWidget);
    expect(balance('₹800.00'), findsOneWidget);
    expect(inRow('+₹1,000.00'), findsNothing);
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(inRow('+₹1,000.00'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('viewers and archived books cannot be written to', (
    tester,
  ) async {
    server.write('alice', created(1, debit(500), by: 'alice'));
    server.setRole('alice', 'viewer');
    await open(tester, role: MemberRole.viewer);
    expect(nav('Income'), findsNothing);
    expect(nav('Expense'), findsNothing);
    await tester.tap(inRow('Food'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit'), findsNothing);
    expect(find.text('Delete entry'), findsNothing);
    await finish(tester);
  });

  testWidgets('a refused change leaves the balance and can be made again', (
    tester,
  ) async {
    await open(tester);
    device.connect(value: false);
    await record(tester, '75', 'Taxi');
    server.setRole('alice', 'viewer');
    device.connect(value: true);
    for (var i = 0; i < 6; i++) {
      await settle(tester);
    }
    expect(find.textContaining('1 change was not accepted'), findsOneWidget);
    expect(balance('₹0.00'), findsOneWidget);
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    expect(find.text('Amount: −₹75.00'), findsOneWidget);

    server.setRole('alice', 'editor');
    await tester.tap(find.text('Use in a new entry'));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await settle(tester);
    expect(find.text('Everything has been sent.'), findsOneWidget);
    expect(server.events.values.single.patch.money, debit(7500));
    await finish(tester);
  });

  testWidgets('losing access hides the book and keeps my unsent change', (
    tester,
  ) async {
    server.write('alice', created(1, credit(100000), by: 'alice'));
    await open(tester);
    device.connect(value: false);
    await record(tester, '75', 'Taxi');
    membership(active: false);
    await tester.pumpAndSettle();
    expect(find.text('This book is not available'), findsOneWidget);
    expect(find.textContaining('₹'), findsNothing);
    await tester.tap(find.text('Go to your books'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Needs attention'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('A book you can no longer open'),
      findsOneWidget,
    );
    expect(find.text('Amount: −₹75.00'), findsOneWidget);
    expect(find.text('Send again'), findsNothing);
    await finish(tester);
  });

  testWidgets('every screen fits a narrow phone with double-size text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    bookName =
        'A very long shared book name that goes on for eighty characters '
        'without a break';
    for (var i = 1; i <= 5; i++) {
      server.write('alice', created(i, debit(999999999999), by: 'alice'));
    }
    server.write(
      'alice',
      changed(
        9,
        1,
        EntryPatch(category: 'Categoryname' * 5, note: 'A long note. ' * 38),
        by: 'alice',
        creator: 'alice',
      ),
    );
    await open(tester);
    expect(tester.takeException(), isNull);
    expect(balance('−₹49,99,99,99,999.95'), findsOneWidget);

    Future<void> visit(Finder button) async {
      await tapVisible(tester, button);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    Future<void> back() async {
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    for (final view in HeadView.values.reversed) {
      await visit(find.byTooltip(view.label));
    }
    await visit(find.bySemanticsLabel('Category distribution'));
    await visit(find.text('Income'));
    await visit(find.text('Expense'));
    final wide = find.bySemanticsLabel(RegExp('^Categoryname.* entr'));
    await scrollTo(tester, wide);
    expect(tester.takeException(), isNull);
    await visit(wide);
    await back();
    await back();
    await visit(nav('Accounts'));
    await visit(nav('Transactions'));
    await visit(find.byTooltip('Search'));
    await tester.enterText(find.byType(TextField), 'Category');
    await visit(find.byTooltip('Filter entries'));
    await visit(find.text('Apply'));
    await visit(find.byTooltip('Close search'));
    await visit(find.text('Menu'));
    await visit(find.text('Manage book'));
    await visit(find.text('Archive'));
    await visit(find.text('Cancel'));
    await back();
    await visit(find.byKey(BookPill.balanceKey));
    await visit(find.text('All books'));
    await visit(find.text(bookName));
    await scrollTo(tester, find.textContaining('Categoryname'));
    await visit(find.textContaining('Categoryname').last);
    await visit(find.text('Delete entry'));
    await visit(find.text('Cancel'));
    await visit(find.byTooltip('Edit'));
    await visit(find.bySemanticsLabel('Calculator'));
    await visit(find.byTooltip('Close'));
    await back();
    device.connect(value: false);
    await visit(nav('Income'));
    await tester.enterText(amount, '9999999999.99');
    await tester.enterText(category, 'Categoryname' * 5);
    await visit(save);
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, 9000),
    );
    await visit(find.text('Details'));
    expect(find.text('Unsent changes'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('amounts and states are readable without colour', (tester) async {
    final semantics = tester.ensureSemantics();
    server
      ..write('alice', created(1, credit(100), by: 'alice'))
      ..write('alice', created(2, debit(200), by: 'alice'));
    await open(tester);
    expect(
      find.bySemanticsLabel(RegExp('Income.*Food', dotAll: true)),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('Expense.*Food', dotAll: true)),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('Balance.*−₹1.00', dotAll: true)),
      findsOneWidget,
    );
    Future<void> check(String page) async {
      for (final guideline in [
        androidTapTargetGuideline,
        labeledTapTargetGuideline,
        textContrastGuideline,
      ]) {
        await expectLater(tester, meetsGuideline(guideline), reason: page);
      }
    }

    await check('transactions');
    await tester.tap(find.bySemanticsLabel('Category distribution'));
    await tester.pumpAndSettle();
    await check('distribution');
    await tester.tap(find.bySemanticsLabel(RegExp('^Food, ')));
    await tester.pumpAndSettle();
    await check('history');
    for (var i = 0; i < 2; i++) {
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await tester.tap(nav('Accounts'));
    await tester.pumpAndSettle();
    await check('accounts');
    await tester.tap(nav('Expense'));
    await tester.pumpAndSettle();
    await check('panel');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await check('menu');
    await tester.tap(find.text('Your books'));
    await tester.pumpAndSettle();
    await check('books');
    semantics.dispose();
    await finish(tester);
  });

  /// As [created], but on a day of this month and with its own category.
  EntryEvent recent(
    int id,
    Money money,
    int daysAgo,
    String category, {
    String by = 'alice',
  }) {
    final now = DateTime.now();
    return EntryEvent.create(
      opId: opId(id),
      actor: by,
      patch: EntryPatch(
        money: money,
        category: category,
        paymentMode: PaymentMode.upi,
        note: '',
        occurredAtMicros: DateTime(
          now.year,
          now.month,
          now.day - daysAgo,
        ).microsecondsSinceEpoch,
      ),
    );
  }

  testWidgets('a swipe in the list asks before it deletes', (tester) async {
    server
      ..write('alice', recent(1, credit(90000), 0, 'Salary'))
      ..write('alice', recent(2, debit(2500), 0, 'Taxi'));
    await open(tester);
    expect(balance('₹875.00'), findsOneWidget);
    await bringUp(tester, inRow('Taxi'));
    await tester.drag(inRow('Taxi'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Delete this entry?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(server.events, hasLength(2));

    await tester.drag(inRow('Taxi'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Entry deleted.'), findsOneWidget);
    expect(balance('₹900.00'), findsOneWidget);
    await settle(tester);
    expect(server.events.values.last.kind, EventKind.delete);
    expect(server.events.values.last.entryId, opId(2));
    expect(inRow('Taxi'), findsNothing);
    await finish(tester);
  });

  testWidgets('a viewer finds nothing behind a row', (tester) async {
    server
      ..write('alice', recent(1, debit(2500), 0, 'Taxi'))
      ..setRole('alice', 'viewer');
    await open(tester, role: MemberRole.viewer);
    await bringUp(tester, inRow('Taxi'));
    await tester.drag(inRow('Taxi'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsNothing);
    expect(find.text('Delete this entry?'), findsNothing);
    await finish(tester);
  });

  testWidgets('holding an entry never deletes it', (tester) async {
    server.write('alice', recent(1, debit(2500), 0, 'Taxi'));
    await open(tester);
    await tester.longPress(inRow('Taxi'));
    await tester.pumpAndSettle();
    if (find.text('Delete entry').evaluate().isEmpty) {
      await tester.tap(inRow('Taxi'));
      await tester.pumpAndSettle();
    }
    final delete = find.text('Delete entry');
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();
    await tester.longPress(delete);
    await settle(tester);
    expect(server.events, hasLength(1));
    // Only an answer to the question does.
    if (find.text('Delete this entry?').evaluate().isEmpty) {
      await tester.tap(delete);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(server.events, hasLength(1));
    await finish(tester);
  });

  testWidgets('the views above the list follow the entries', (tester) async {
    server
      ..write('alice', recent(1, credit(90000), 0, 'Salary'))
      ..write('alice', recent(2, debit(2500), 0, 'Taxi'))
      ..write('alice', recent(3, debit(7500), 0, 'Food'));
    await open(tester);
    // The categories of this month, largest first. A taxi counts as transport.
    Finder inHead(String text) =>
        find.descendant(of: find.byType(BookHead), matching: find.text(text));
    expect(inHead('₹100.00'), findsOneWidget);
    expect(
      tester.getTopLeft(inHead('Food')).dy,
      lessThan(tester.getTopLeft(inHead('Transport')).dy),
    );
    expect(inHead('Salary'), findsNothing);
    await tester.tap(find.byTooltip('Balance'));
    await tester.pumpAndSettle();
    expect(inHead('₹800.00'), findsOneWidget);
    expect(inHead('11% of income spent'), findsOneWidget);
    await tester.tap(find.byTooltip('Balance over time'));
    await tester.pumpAndSettle();
    expect(inHead('₹800.00'), findsOneWidget);
    // The book began today, so a longer line would only be empty.
    expect(
      find.descendant(
        of: find.byType(BookHead),
        matching: find.textContaining('+₹800.00 since'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('7 days'));
    await tester.pumpAndSettle();
    expect(inHead('+₹800.00 in 7 days'), findsOneWidget);
    await tester.tap(find.byTooltip('Month by month'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('income ₹900.00, expense')), findsOne);
    await finish(tester);
  });

  testWidgets('months reach from the oldest entry to the present', (
    tester,
  ) async {
    final now = DateTime.now();
    final old = DateTime(now.year, now.month - 2, 15);
    server
      ..write('alice', recent(1, debit(2500), 0, 'Taxi'))
      ..write(
        'alice',
        recent(
          2,
          debit(100),
          DateTime(now.year, now.month, now.day, 12).difference(old).inDays,
          'Tea',
        ),
      );
    await open(tester);
    Finder inHead(String text) =>
        find.descendant(of: find.byType(BookHead), matching: find.text(text));
    bool leadsOn(IconData arrow) =>
        tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, arrow))
            .onPressed !=
        null;
    expect(leadsOn(Icons.chevron_right), isFalse);
    // In the middle of the ring, and beside it.
    expect(inHead('₹25.00'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Month before'));
    await tester.pumpAndSettle();
    expect(inHead('No data'), findsOneWidget);
    expect(leadsOn(Icons.chevron_right), isTrue);
    await tester.tap(find.byTooltip('Month before'));
    await tester.pumpAndSettle();
    expect(inHead('₹1.00'), findsNWidgets(2));
    expect(leadsOn(Icons.chevron_left), isFalse);
    // The chosen month stays among those that are compared.
    await tester.tap(find.byTooltip('Month by month'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('expense ₹1.00')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('expense ₹25.00')), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a day of the calendar shows its entries', (tester) async {
    final now = DateTime.now();
    server
      ..write('alice', recent(1, debit(2500), 0, 'Taxi'))
      ..write('alice', recent(2, debit(100), 40, 'Tea'));
    await open(tester);
    // Above the accounts as well, where it used to give way to the ring.
    await tester.tap(nav('Accounts'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Calendar'));
    await tester.pumpAndSettle();
    final today = find.bySemanticsLabel(RegExp('^${now.day} .*−₹25.00'));
    await tester.tap(today);
    await tester.pumpAndSettle();
    expect(find.byType(MonthGrid), findsOneWidget);
    expect(find.text('Filtered subtotal: −₹25.00'), findsOneWidget);
    expect(inRow('Tea'), findsNothing);
    await tester.tap(today);
    await tester.pumpAndSettle();
    expect(find.textContaining('Filtered subtotal'), findsNothing);
    await finish(tester);
  });

  testWidgets('accounts add up by payment, and record with it', (tester) async {
    server
      ..write('alice', recent(1, credit(90000), 0, 'Salary'))
      ..write('alice', created(2, debit(500), by: 'alice'));
    await open(tester);
    await tester.tap(nav('Accounts'));
    await tester.pumpAndSettle();
    Finder account(String name, String amount) => find.descendant(
      of: find.ancestor(of: find.text(name), matching: find.byType(InkWell)),
      matching: find.text(amount),
    );
    expect(account('UPI', '₹900.00'), findsOneWidget);
    expect(account('Cash', '−₹5.00'), findsOneWidget);
    expect(account('Card', '₹0.00'), findsOneWidget);
    await bringUp(tester, find.text('UPI'));
    await tester.tap(find.text('UPI'));
    await tester.pumpAndSettle();
    // Its own page, with only its entries and what they add up to.
    expect(find.text('TOTAL'), findsOneWidget);
    expect(find.text('+₹900.00'), findsOneWidget);
    expect(find.text('−₹5.00'), findsNothing);
    final keyed = find.byKey(const Key('quick-amount'));
    for (final key in ['2', '5']) {
      await tester.tap(find.bySemanticsLabel(key));
    }
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick-save')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('category-search')),
      'electricity',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(InkWell, 'Electricity').last);
    await settle(tester);
    var patch = server.events.values.last.patch;
    expect(
      (patch.paymentMode, patch.money, patch.category),
      (PaymentMode.upi, debit(2500), 'Electricity'),
    );
    expect(find.text('−₹25.00'), findsOneWidget);
    expect(find.text('₹875.00'), findsOneWidget);
    expect(tester.widget<TextField>(keyed).controller!.text, isEmpty);
    expect(
      tester.getTopLeft(find.text('−₹25.00')).dy,
      greaterThan(tester.getTopLeft(find.text('+₹900.00')).dy),
      reason: 'the newest stands last',
    );

    // Nothing is saved without an amount.
    final count = server.events.length;
    await tester.tap(find.byKey(const Key('quick-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter an amount'), findsOneWidget);
    expect(server.events, hasLength(count));

    // Income, and skipping the category.
    await tester.tap(find.text('INCOME'));
    await tester.enterText(keyed, '10');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await settle(tester);
    patch = server.events.values.last.patch;
    expect((patch.money, patch.category), (credit(1000), 'Other'));

    // The large panel takes along what was typed, and the amount is then gone here.
    await tester.enterText(keyed, '40');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add date, note and more'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(amount).controller!.text, '40.00');
    await tester.enterText(category, 'Taxi');
    await tester.enterText(note, 'Station');
    await tester.tap(save);
    await settle(tester);
    patch = server.events.values.last.patch;
    expect(
      (patch.paymentMode, patch.money, patch.note),
      (PaymentMode.upi, credit(4000), 'Station'),
    );
    expect(tester.widget<TextField>(keyed).controller!.text, isEmpty);
    await finish(tester);
  });

  testWidgets('a viewer sees an account but cannot add to it', (tester) async {
    server
      ..write('alice', created(1, debit(500), by: 'alice'))
      ..setRole('alice', 'viewer');
    await open(tester, role: MemberRole.viewer);
    await tester.tap(nav('Accounts'));
    await tester.pumpAndSettle();
    await bringUp(tester, find.text('Cash'));
    await tester.tap(find.text('Cash'));
    await tester.pumpAndSettle();
    expect(find.text('TOTAL'), findsOneWidget);
    expect(find.byKey(const Key('quick-save')), findsNothing);
    await finish(tester);
  });

  testWidgets('search finds notes, categories and amounts', (tester) async {
    server
      ..write('alice', recent(1, credit(90000), 0, 'Salary'))
      ..write('alice', recent(2, debit(2550), 0, 'Taxi'));
    await open(tester);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'tax');
    await tester.pumpAndSettle();
    expect(inRow('Taxi'), findsOneWidget);
    expect(inRow('Salary'), findsNothing);
    expect(
      balance('₹874.50'),
      findsNothing,
      reason: 'the bar is for searching',
    );
    await tester.enterText(find.byType(TextField), '25.5');
    await tester.pumpAndSettle();
    expect(inRow('Taxi'), findsOneWidget);
    await tester.tap(find.byTooltip('Filter entries'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Income').last);
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.text('25.5'), findsOneWidget, reason: 'still searching');
    expect(inRow('Taxi'), findsNothing, reason: 'it was no income');
    await tester.enterText(find.byType(TextField), 'nothing like it');
    await tester.pumpAndSettle();
    expect(find.text('No entries match this filter.'), findsOneWidget);
    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(inRow('Salary'), findsOneWidget, reason: 'only income is left');
    expect(inRow('Taxi'), findsNothing);
    expect(balance('₹874.50'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('the list of books shows a balance only when it is complete', (
    tester,
  ) async {
    server.write('alice', recent(1, credit(90000), 0, 'Salary'));
    await open(tester);
    await openMenu(tester, 'Your books');
    expect(find.text('₹900.00'), findsOneWidget);
    expect(find.text('Open to see the balance'), findsNothing);
    // Another book, which was never opened on this device.
    final other = 'b' * 32;
    List<RemoteMembership> both() => [
      for (final id in [book, other])
        RemoteMembership(ledgerId: id, role: MemberRole.admin, active: true),
    ];
    source.membershipUpdates.add(both());
    await tester.pumpAndSettle();
    source.ledgerUpdates.add(
      RemoteLedger(
        id: other,
        name: 'Office',
        kind: BookKind.personal,
        ownerUid: 'alice',
        archived: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Office'), findsOneWidget);
    expect(find.text('Open to see the balance'), findsOneWidget);
    expect(find.text('₹0.00'), findsNothing);

    // The name at the top of a book leads to the others.
    await tester.tap(find.text(bookName));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(BookPill.balanceKey));
    await tester.pumpAndSettle();
    expect(find.text('Switch book'), findsOneWidget);
    await tester.tap(find.text('Office'));
    await settle(tester);
    expect(find.text('Switch book'), findsNothing);
    expect(find.text('Office'), findsOneWidget);
    expect(find.text(bookName), findsNothing);
    await finish(tester);
  });

  testWidgets('the list of books follows what other devices do', (
    tester,
  ) async {
    server
      ..setRole('bob', 'editor')
      ..write('alice', recent(1, credit(90000), 0, 'Salary'));
    await open(tester);
    await openMenu(tester, 'Your books');
    await settle(tester);
    expect(find.text('₹900.00'), findsOneWidget);
    // Somebody else, or the same person on the website. Nobody opens the book here.
    server.write('bob', recent(2, debit(40000), 0, 'Rent', by: 'bob'));
    await settle(tester);
    expect(find.text('₹500.00'), findsOneWidget);
    expect(find.text('₹900.00'), findsNothing);
    // The connection may come and go.
    device.connect(value: false);
    server.write('bob', recent(3, debit(10000), 0, 'Food', by: 'bob'));
    await settle(tester);
    expect(find.text('₹500.00'), findsOneWidget);
    device.connect(value: true);
    await settle(tester);
    expect(find.text('₹400.00'), findsOneWidget);

    // An open book has its own connection, so nothing is read twice. Whatever is left
    // is disconnected at once, because everything that arrives counts towards the quota.
    expect(device.connections, 1);
    await tester.tap(find.text(bookName));
    await settle(tester);
    expect(device.connections, 1);
    final read = device.newsRead;
    server.write('bob', recent(4, debit(100), 0, 'Food', by: 'bob'));
    await settle(tester);
    expect(balance('₹399.00'), findsOneWidget);
    expect(device.newsRead, read);
    await openMenu(tester, 'Sign out');
    await tester.tap(find.text('Sign out').last);
    sessions.controller.add(const SignedOut());
    await settle(tester);
    expect(device.connections, 0);
    await finish(tester);
  });

  testWidgets('a wide screen shows the book and its entries side by side', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    server.write('alice', recent(1, debit(2500), 0, 'Taxi'));
    await open(tester);
    expect(
      tester.getTopLeft(inRow('Taxi')).dx,
      greaterThan(tester.getTopRight(find.byType(BookHead)).dx),
    );
    await tester.tap(nav('Expense'));
    await tester.pumpAndSettle();
    expect(find.text('New entry'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('nothing jumps while an entry is on its way', (tester) async {
    server.write('alice', recent(1, credit(90000), 0, 'Salary'));
    await open(tester);
    final head = tester.getRect(find.byType(BookHead));
    final row = tester.getSize(find.byType(EntryRow));
    // The server takes its time to answer.
    final answer = Completer<bool>();
    device.onMoment = (_) => answer.future;
    await record(tester, '25', 'Taxi');
    expect(find.text('Syncing · 1 waiting to be sent'), findsOneWidget);
    expect(find.textContaining('Not sent yet'), findsOneWidget);
    expect(balance('₹875.00'), findsOneWidget);
    expect(tester.getRect(find.byType(BookHead)), head);
    expect(tester.getSize(find.byType(EntryRow).first), row);

    answer.complete(false);
    await settle(tester);
    expect(find.textContaining('Synced ·'), findsOneWidget);
    expect(find.textContaining('Not sent yet'), findsNothing);
    expect(tester.getRect(find.byType(BookHead)), head);
    expect(tester.getSize(find.byType(EntryRow).first), row);
    await finish(tester);
  });

  testWidgets('with all movement on, the result is the same', (tester) async {
    server.write('alice', recent(1, credit(100000), 2, 'Salary'));
    await open(tester, moving: true);
    await tester.tap(nav('Expense'));
    await tester.pumpAndSettle();
    await tester.enterText(amount, '99.50');
    await tester.enterText(category, 'Taxi');
    await tester.tap(save);
    // The exact balance is there while its digits are still rolling.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
    }
    expect(balance('₹900.50'), findsOneWidget);
    expect(find.text('Saved on this device.'), findsOneWidget);
    await settle(tester);
    expect(find.text('Saved on this device.'), findsNothing);
    expect(balance('₹900.50'), findsOneWidget);
    expect(inRow('−₹99.50'), findsOneWidget);
    expect(server.events, hasLength(2));
    await finish(tester);
  });
}
