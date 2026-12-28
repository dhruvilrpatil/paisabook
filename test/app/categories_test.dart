import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/data/repositories/book_directory.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/domain/book.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/figures.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/features/books/book_head.dart';
import 'package:paisabook/features/categories/category_scope.dart';
import 'package:paisabook/features/entries/entry_labels.dart';
import 'package:paisabook/features/entries/timeline.dart';
import 'package:paisabook/ui/pill_nav.dart';
import 'package:paisabook/ui/theme.dart';

import '../support/entry_fixtures.dart';
import '../support/fake_server.dart';
import '../support/fakes.dart';
import '../support/test_app.dart';

void main() {
  final book = 'a' * 32;
  late FakeServer server;
  late FakeSettings settings;

  Future<void> open(WidgetTester tester) async {
    useStillDevice(tester);
    final sessions = FakeSessions();
    final source = FakeBookSource();
    await tester.pumpWidget(
      testApp(
        sessions: sessions,
        opener: FakeOpener(),
        source: source,
        events: FakeDevice(server, 'alice'),
        settings: settings,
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
          name: 'Trip',
          kind: BookKind.group,
          ownerUid: 'alice',
          archived: false,
        ),
      );
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Trip'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    server = FakeServer()..setRole('alice', 'admin');
    settings = FakeSettings();
  });

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  }

  Finder inRow(String text) =>
      find.descendant(of: find.byType(EntryRow), matching: find.text(text));
  final search = find.byKey(const Key('category-search'));
  final name = find.byKey(const Key('category-name'));
  final limit = find.byKey(const Key('category-limit'));
  final save = find.byKey(const Key('category-save'));

  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder nav(String label) => find.descendant(
    of: find.byType(PillNav),
    matching: find.text(label.toUpperCase()),
  );

  Future<void> openList(WidgetTester tester, String wanted) async {
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await press(tester, find.text('Categories'));
    await tester.enterText(search, wanted);
    await tester.pumpAndSettle();
  }

  /// A row of the list, and not the field to search in.
  Finder row(String label) => find.descendant(
    of: find.byType(ListView),
    matching: find.widgetWithText(InkWell, label),
  );

  Future<void> hold(WidgetTester tester, Finder finder, String wish) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.longPress(finder);
    await tester.pumpAndSettle();
    await press(tester, find.text(wish));
  }

  /// What the button beside a category offers.
  Future<void> more(WidgetTester tester, String label, String wish) async {
    await press(tester, find.byTooltip('More for $label'));
    await press(tester, find.text(wish));
  }

  Future<void> confirmRemoval(WidgetTester tester) =>
      press(tester, find.widgetWithText(FilledButton, 'Remove'));

  void useTallPage(WidgetTester tester) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
  }

  testWidgets('a category gets some inside it, and loses them', (tester) async {
    await open(tester);
    await openList(tester, 'food');
    for (final label in ['Dinner', 'Lunch']) {
      await more(tester, 'Food', 'Add subcategory');
      expect(find.text('New subcategory'), findsOneWidget);
      await tester.enterText(name, label);
      await tester.pumpAndSettle();
      // The picture with the same name is chosen by itself.
      expect(
        tester.getSemantics(find.bySemanticsLabel(label.toLowerCase())),
        isSemantics(isSelected: true),
      );
      await press(tester, save);
      // The list stays, so that the next one can be added.
      expect(row(label), findsOneWidget);
    }
    // The same one again is refused, but the name is free elsewhere.
    await more(tester, 'Food', 'Add subcategory');
    await tester.enterText(name, ' dinner');
    await press(tester, save);
    expect(find.textContaining('already a category'), findsOneWidget);
    await press(tester, find.byTooltip('Close').last);

    // From the upper one, by choosing which.
    await more(tester, 'Food', 'Remove subcategory');
    expect(find.text('Remove from Food'), findsOneWidget);
    await press(tester, find.widgetWithText(SimpleDialogOption, 'Lunch'));
    await confirmRemoval(tester);
    expect(row('Lunch'), findsNothing);
    expect(row('Dinner'), findsOneWidget);

    // Or from the one inside, where nothing more can be added.
    await tester.tap(find.byTooltip('More for Dinner'));
    await tester.pumpAndSettle();
    expect(find.text('Add subcategory'), findsNothing);
    await press(tester, find.text('Remove Dinner'));
    await confirmRemoval(tester);
    expect(row('Dinner'), findsNothing);
    expect(row('Food'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a category that is held can be moved, and stays there', (
    tester,
  ) async {
    useTallPage(tester);
    await open(tester);
    await openList(tester, '');
    double at(String label) =>
        tester.getTopLeft(find.byTooltip('More for $label')).dy;
    Future<void> move(String label, double by) async {
      final hand = await tester.startGesture(
        tester.getCenter(find.text(label)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      for (var i = 0; i < 10; i++) {
        await hand.moveBy(Offset(0, by / 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await hand.up();
      await tester.pumpAndSettle();
    }

    expect(at('Bills'), lessThan(at('Cable TV')));
    expect(at('Cable TV'), lessThan(at('Cell phone')));
    // One inside another moves there.
    await move('Cable TV', 80);
    expect(at('Cell phone'), lessThan(at('Cable TV')));
    expect(at('Bills'), lessThan(at('Cell phone')));
    // One with others inside it takes them along.
    await move('Clothing', -80);
    expect(at('Clothing'), lessThan(at('Charity')));
    await move('Bills', 520);
    expect(at('Bills'), greaterThan(at('Charity')));
    expect(at('Cell phone'), greaterThan(at('Bills')));
    // The page follows at once and does not jump back.
    await tester.pump(const Duration(seconds: 2));
    expect(at('Bills'), greaterThan(at('Charity')));

    // Still so after the page was closed, and in the list to choose from.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await openList(tester, '');
    expect(at('Cell phone'), lessThan(at('Cable TV')));
    expect(at('Clothing'), lessThan(at('Charity')));
    await finish(tester);
  });

  testWidgets('own categories are there on another device of the account', (
    tester,
  ) async {
    useTallPage(tester);
    // The website forgets everything when it is reloaded, and a new phone knows nothing.
    await open(tester);
    await openList(tester, 'food');
    await press(tester, find.byTooltip('New category'));
    await tester.enterText(name, 'Petrol');
    await tester.enterText(limit, '5000');
    expect(find.textContaining('on all your devices'), findsOneWidget);
    await press(tester, save);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(settings.books[book], contains('Petrol'));
    await finish(tester);

    await open(tester);
    await openList(tester, 'petrol');
    expect(row('Petrol'), findsOneWidget);
    expect(find.textContaining('of ₹5,000.00 this month'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('an entry says inside which category it belongs', (tester) async {
    server.write('alice', created(1, debit(5000), by: 'alice'));
    await open(tester);
    Finder inHead(String text) =>
        find.descendant(of: find.byType(BookHead), matching: find.text(text));
    await tester.tap(nav('Expense'));
    await tester.pumpAndSettle();
    final chip = find.widgetWithText(ActionChip, 'Food');
    await hold(tester, chip, 'Add subcategory');
    await tester.enterText(name, 'Dinner');
    await press(tester, save);
    // Whoever adds one while recording wants to use it.
    String typed() => tester
        .widget<TextFormField>(find.byKey(const Key('category')))
        .controller!
        .text;
    expect(typed(), 'Food › Dinner');
    expect(find.widgetWithText(ActionChip, 'Dinner'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('amount')), '150');
    await press(tester, find.byKey(const Key('save')));
    expect(inRow('Food › Dinner'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(server.events.values.last.patch.category, 'Food › Dinner');

    // The next time the short name is enough, however it is written.
    await tester.tap(nav('Expense'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('category')), 'dinner ');
    await tester.enterText(find.byKey(const Key('amount')), '20');
    await press(tester, find.byKey(const Key('save')));
    expect(inRow('Food › Dinner'), findsNWidgets(2));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    // Both count as food. What it consists of is shown when that is chosen.
    expect(inHead('₹170.00'), findsNWidgets(2));
    expect(inHead('Dinner'), findsNothing);
    await tester.tap(inHead('Food'));
    await tester.pumpAndSettle();
    expect(inHead('Dinner'), findsOneWidget);
    await tester.tap(inHead('Dinner'));
    await tester.pumpAndSettle();
    expect(inHead('Dinner'), findsNothing);
    await finish(tester);
  });

  EntryEvent put(int id, Money money, String category, {DateTime? at}) =>
      EntryEvent.create(
        opId: opId(id),
        actor: 'alice',
        patch: EntryPatch(
          money: money,
          category: category,
          paymentMode: PaymentMode.cash,
          note: id == 1 ? 'Beach shack' : '',
          occurredAtMicros: (at ?? DateTime.now()).microsecondsSinceEpoch,
        ),
      );

  /// High enough for a whole list. Rows out of sight do not exist yet.

  testWidgets('the middle of the ring shows where the money went', (
    tester,
  ) async {
    useTallPage(tester);
    final now = DateTime.now();
    final before = DateTime(now.year, now.month - 1, 15, 16, 32);
    server
      ..write('alice', put(1, debit(5000), 'Food › Dinner'))
      ..write('alice', put(2, debit(2000), 'Food'))
      ..write('alice', put(3, debit(1000), 'Taxi'))
      ..write('alice', put(4, credit(100000), 'Salary'))
      ..write('alice', put(5, debit(500), 'Food', at: before));
    await open(tester);
    await tester.tap(find.bySemanticsLabel('Category distribution'));
    await tester.pumpAndSettle();
    expect(find.text('Category Distribution'), findsOneWidget);
    Finder line(String words) => find.bySemanticsLabel(words);
    final month = daysText(monthOf(now));
    expect(find.text(month), findsOneWidget);
    expect(line('Food, 2 entries, ₹70.00'), findsOneWidget);
    expect(line('Dinner, 1 entry, ₹50.00'), findsOneWidget);
    expect(line('Only “Food”, 1 entry, ₹20.00'), findsOneWidget);
    expect(line('Transport, 1 entry, ₹10.00'), findsOneWidget);

    // Income has its own ring and list.
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
    expect(line('Salary, 1 entry, ₹1,000.00'), findsOneWidget);
    expect(line('Food, 2 entries, ₹70.00'), findsNothing);
    await tester.tap(find.text('Expense'));
    await tester.pumpAndSettle();

    // Another period, and back.
    Future<void> period(String shown, String wish) async {
      await tester.tap(find.text(shown));
      await tester.pumpAndSettle();
      await tester.tap(find.text(wish));
      await tester.pumpAndSettle();
    }

    await period(month, 'Last month');
    expect(line('Food, 1 entry, ₹5.00'), findsOneWidget);
    await period(daysText(monthOf(before)), 'All time');
    expect(line('Food, 3 entries, ₹75.00'), findsOneWidget);
    await period('All time', 'This month');

    // A category leads to its entries, by date.
    await press(tester, line('Food, 2 entries, ₹70.00'));
    expect(find.text('Transactions'), findsOneWidget);
    expect(find.text('Food · $month'), findsOneWidget);
    expect(find.text('2 entries · Expense ₹70.00'), findsOneWidget);
    expect(find.text('${now.day}'), findsOneWidget);
    expect(find.text('Food › Dinner'), findsOneWidget);
    expect(find.text('−₹50.00'), findsOneWidget);
    expect(find.text('−₹20.00'), findsOneWidget);
    expect(find.text('−₹10.00'), findsNothing);
    expect(find.textContaining('Beach shack'), findsOneWidget);

    // Without the filter it is the whole book.
    await tester.tap(find.byTooltip('Show all entries'));
    await tester.pumpAndSettle();
    expect(find.text('Food · $month'), findsNothing);
    expect(find.text('−₹10.00'), findsOneWidget);
    expect(find.text('+₹1,000.00'), findsOneWidget);
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    expect(find.text('Filter entries'), findsOneWidget);
    await press(tester, find.text('Income').last);
    await press(tester, find.text('Apply'));
    expect(find.text('1 entry · Income ₹1,000.00'), findsOneWidget);
    expect(find.text('−₹10.00'), findsNothing);

    // An entry opens as everywhere else.
    await tester.tap(find.text('+₹1,000.00'));
    await tester.pumpAndSettle();
    expect(find.text('Entry'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('what is inside has a history of its own, and limits show', (
    tester,
  ) async {
    useTallPage(tester);
    server
      ..write('alice', put(1, debit(5000), 'Food › Dinner'))
      ..write('alice', put(2, debit(2000), 'Food'));
    await open(tester);
    await tester.tap(find.bySemanticsLabel('Category distribution'));
    await tester.pumpAndSettle();
    // Limits are one tap away, and holding a category works here too.
    expect(find.textContaining('Set monthly limits'), findsOneWidget);
    await tester.longPress(find.bySemanticsLabel('Food, 2 entries, ₹70.00'));
    await tester.pumpAndSettle();
    await press(tester, find.text('Change Food'));
    await tester.enterText(limit, '60');
    await press(tester, save);
    expect(find.textContaining('Set monthly limits'), findsNothing);
    expect(
      find.textContaining('₹70.00 of ₹60.00 in '),
      findsOneWidget,
      reason: 'the parts count as well',
    );
    await press(tester, find.bySemanticsLabel('Dinner, 1 entry, ₹50.00'));
    expect(find.text('1 entry · Expense ₹50.00'), findsOneWidget);
    expect(find.text('−₹20.00'), findsNothing);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Limits'));
    await tester.pumpAndSettle();
    expect(search, findsOneWidget);
    await finish(tester);
  });

  testWidgets('a month without entries says so', (tester) async {
    await open(tester);
    await tester.tap(find.bySemanticsLabel('Category distribution'));
    await tester.pumpAndSettle();
    expect(find.text('No data'), findsOneWidget);
    expect(find.text('₹0.00'), findsNWidgets(2));
    await finish(tester);
  });

  testWidgets('what is removed stays in entries and can come back', (
    tester,
  ) async {
    server.write(
      'alice',
      EntryEvent.create(
        opId: opId(1),
        actor: 'alice',
        patch: EntryPatch(
          money: debit(5000),
          category: 'Food › Dinner',
          paymentMode: PaymentMode.cash,
          note: '',
          occurredAtMicros: DateTime.now().microsecondsSinceEpoch,
        ),
      ),
    );
    await open(tester);
    Color? ground() =>
        (tester
                    .widget<Container>(
                      find.descendant(
                        of: find.byType(EntryRow),
                        matching: find.byWidgetPredicate(
                          (each) =>
                              each is Container &&
                              each.decoration is BoxDecoration,
                        ),
                      ),
                    )
                    .decoration!
                as BoxDecoration)
            .color;
    final colour = ground();
    await openList(tester, 'food');
    // The entries alone tell that it belongs there.
    await more(tester, 'Food', 'Remove subcategory');
    expect(find.text('Remove Dinner?'), findsOneWidget);
    await confirmRemoval(tester);
    expect(row('Dinner'), findsNothing);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(inRow('Food › Dinner'), findsOneWidget);
    expect(ground(), colour);

    // A built-in one goes together with all inside it.
    await openList(tester, 'bills');
    await more(tester, 'Bills', 'Remove Bills');
    expect(find.textContaining('This also removes Cable TV'), findsOneWidget);
    await confirmRemoval(tester);
    expect(row('Bills'), findsNothing);
    await tester.enterText(search, 'water');
    await tester.pumpAndSettle();
    await press(tester, find.text('Add it'));
    await press(tester, save);
    expect(row('Water'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('income is green and expense is red', (tester) async {
    server
      ..write('alice', created(1, credit(100000), by: 'alice'))
      ..write('alice', created(2, debit(5000), by: 'alice'));
    await open(tester);
    Color? ink(String amount) =>
        tester.widget<Text>(inRow(amount)).style!.color;
    final colors = PaisaColors.of(tester.element(find.byType(EntryRow).first));
    expect(ink('+₹1,000.00'), colors.income);
    expect(ink('−₹50.00'), colors.expense);
    await finish(tester);
  });

  testWidgets('one category however it is written', (tester) async {
    EntryEvent spent(int id, int paise, String category) => EntryEvent.create(
      opId: opId(id),
      actor: 'alice',
      patch: EntryPatch(
        money: debit(paise),
        category: category,
        paymentMode: PaymentMode.cash,
        note: '',
        occurredAtMicros: DateTime.now().microsecondsSinceEpoch,
      ),
    );
    server
      ..write('alice', spent(1, 1000, 'Chai'))
      ..write('alice', spent(2, 200, ' chai'))
      ..write('alice', spent(3, 5000, 'food'))
      ..write('alice', spent(4, 700, 'Food'));
    await open(tester);
    Finder inHead(String text) =>
        find.descendant(of: find.byType(BookHead), matching: find.text(text));
    expect(inHead('Food'), findsOneWidget);
    expect(inHead('₹57.00'), findsOneWidget);
    expect(inHead('food'), findsNothing);
    // The oldest entry decides how an own one is written.
    expect(inHead('₹12.00'), findsOneWidget);

    // Suggested once as well.
    await tester.tap(
      find.descendant(of: find.byType(PillNav), matching: find.text('EXPENSE')),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ActionChip, 'Food'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'food'), findsNothing);
    await finish(tester);
  });

  testWidgets('a category added while recording is used at once', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(
      find.descendant(of: find.byType(PillNav), matching: find.text('EXPENSE')),
    );
    await tester.pumpAndSettle();
    await press(tester, find.text('All'));
    expect(find.text('Categories'), findsOneWidget);
    // Those below another one are found by its name as well.
    await tester.enterText(search, 'bill');
    await tester.pumpAndSettle();
    expect(find.text('Electricity'), findsOneWidget);
    expect(find.text('Pets'), findsNothing);
    // A part of another name can still be a new one.
    await tester.enterText(search, 'car');
    await tester.pumpAndSettle();
    expect(find.text('Credit card'), findsOneWidget);
    expect(find.text('Add “Car”'), findsOneWidget);
    await tester.enterText(search, 'petrol');
    await tester.pumpAndSettle();
    await press(tester, find.text('Add it'));
    expect(tester.widget<TextFormField>(name).controller!.text, 'Petrol');
    expect(find.textContaining('Other members see only'), findsOneWidget);

    // The same name twice, and a limit that is no amount, are refused.
    await tester.enterText(name, ' food ');
    await tester.enterText(limit, 'much');
    await press(tester, save);
    expect(find.textContaining('already a category'), findsOneWidget);
    expect(find.textContaining('Enter an amount like 5000'), findsOneWidget);

    await tester.enterText(name, 'Petrol');
    await tester.enterText(limit, '100');
    await press(tester, find.bySemanticsLabel('fuel'));
    await press(tester, save);
    // Both the form and the list are closed.
    expect(find.text('Categories'), findsNothing);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('category')))
          .controller!
          .text,
      'Petrol',
    );
    await tester.enterText(find.byKey(const Key('amount')), '150');
    await press(tester, find.byKey(const Key('save')));
    expect(inRow('Petrol'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(EntryRow),
        matching: find.byIcon(signs['fuel']!),
      ),
      findsOneWidget,
    );

    // Until the message about saving is gone.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    // The list tells how much of the limit is gone.
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await press(tester, find.text('Categories'));
    await tester.enterText(search, 'petrol');
    await tester.pumpAndSettle();
    expect(
      find.text('₹150.00 of ₹100.00 this month, over the limit'),
      findsOneWidget,
    );

    // Its name is fixed. The rest can be changed, also without holding it.
    await press(tester, find.byTooltip('More for Petrol'));
    await press(tester, find.text('Change Petrol'));
    expect(name, findsNothing);
    await tester.enterText(limit, '');
    await press(tester, save);
    expect(find.textContaining('over the limit'), findsNothing);
    expect(row('Petrol'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a limit counts what is inside, and Other always stays', (
    tester,
  ) async {
    server.write(
      'alice',
      EntryEvent.create(
        opId: opId(1),
        actor: 'alice',
        patch: EntryPatch(
          money: debit(3000),
          category: 'Food › Dinner',
          paymentMode: PaymentMode.cash,
          note: '',
          occurredAtMicros: DateTime.now().microsecondsSinceEpoch,
        ),
      ),
    );
    await open(tester);
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await press(tester, find.text('Categories'));
    await tester.enterText(search, 'food');
    await tester.pumpAndSettle();
    await press(tester, find.byTooltip('More for Food'));
    await press(tester, find.text('Change Food'));
    await tester.enterText(limit, '5000');
    await press(tester, save);
    expect(find.text('₹30.00 of ₹5,000.00 this month'), findsOneWidget);
    await tester.enterText(search, 'other');
    await tester.pumpAndSettle();
    await press(tester, find.byTooltip('More for Other'));
    expect(find.text('Change Other'), findsOneWidget);
    expect(find.text('Remove Other'), findsNothing);
    await finish(tester);
  });
}
