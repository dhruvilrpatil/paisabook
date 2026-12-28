import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/domain/trend.dart';
import 'package:paisabook/ui/balance_ribbon.dart';
import 'package:paisabook/ui/code_slots.dart';
import 'package:paisabook/ui/engraving.dart';
import 'package:paisabook/ui/entrances.dart';
import 'package:paisabook/ui/glide_select.dart';
import 'package:paisabook/ui/head.dart';
import 'package:paisabook/ui/key_reveal.dart';
import 'package:paisabook/ui/rolling_figures.dart';
import 'package:paisabook/ui/rubber_segment.dart';
import 'package:paisabook/ui/slosh_gauge.dart';
import 'package:paisabook/ui/squish_switch.dart';
import 'package:paisabook/ui/status_mark.dart';
import 'package:paisabook/ui/swipe_row.dart';
import 'package:paisabook/ui/theme.dart';
import 'package:paisabook/ui/toast.dart';

import '../support/entry_fixtures.dart';
import '../support/test_app.dart';

/// The components on their own, mostly with their movement switched on. The app
/// tests use them on a device that asked for less movement.
void main() {
  Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: paisaTheme(Brightness.light),
      builder: (_, page) => ToastHost(child: page!),
      home: Scaffold(
        body: Center(child: SizedBox(width: 320, child: child)),
      ),
    ),
  );

  group('rolling figures', () {
    testWidgets('give the exact amount from the first moment', (tester) async {
      final semantics = tester.ensureSemantics();
      for (final amount in ['₹0.00', '₹99.50', '₹1,00,000.00', '−₹5.25']) {
        await show(tester, RollingFigures(amount));
        for (final ms in [0, 16, 200, 400]) {
          await tester.pump(Duration(milliseconds: ms));
          expect(find.text(amount), findsOneWidget);
          expect(find.bySemanticsLabel(amount), findsOneWidget);
        }
        await tester.pumpAndSettle();
        // At rest nothing is drawn but the text itself.
        expect(
          find.descendant(
            of: find.byType(RollingFigures),
            matching: find.byType(CustomPaint),
          ),
          findsNothing,
        );
      }
      semantics.dispose();
    });

    testWidgets('do not move on a device that asked for less', (tester) async {
      useStillDevice(tester);
      await show(tester, const RollingFigures('₹1.00'));
      await show(tester, const RollingFigures('₹2.00'));
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.text('₹2.00'), findsOneWidget);
    });
  });

  group('rubber segment', () {
    testWidgets('chooses, and says which option is chosen', (tester) async {
      final semantics = tester.ensureSemantics();
      var value = 1;
      late StateSetter rebuild;
      await show(
        tester,
        StatefulBuilder(
          builder: (_, setState) {
            rebuild = setState;
            return RubberSegment<int>(
              value: value,
              options: const {1: 'One', 2: 'Two', 3: 'Three'},
              onChanged: (chosen) => rebuild(() => value = chosen),
            );
          },
        ),
      );
      await tester.tap(find.text('Three'));
      await tester.pumpAndSettle();
      expect(value, 3);
      expect(
        tester.getSemantics(find.text('Three')),
        isSemantics(
          hasCheckedState: true,
          isChecked: true,
          isInMutuallyExclusiveGroup: true,
        ),
      );
      expect(
        tester.getSemantics(find.text('One')),
        isSemantics(hasCheckedState: true, isChecked: false),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
    });

    testWidgets('stands upright when the words are too long', (tester) async {
      await show(
        tester,
        RubberSegment<int>(
          value: 1,
          options: const {1: 'A rather long option', 2: 'Another long option'},
          onChanged: (_) {},
        ),
      );
      expect(
        tester.getTopLeft(find.text('Another long option')).dy,
        greaterThan(tester.getBottomLeft(find.text('A rather long option')).dy),
      );
    });

    testWidgets('does nothing while it is off', (tester) async {
      await show(
        tester,
        const RubberSegment<int>(
          value: 1,
          options: {1: 'One', 2: 'Two'},
          onChanged: null,
        ),
      );
      await tester.tap(find.text('Two'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('swipe row', () {
    late List<String> done;

    Widget rows() => SwipeRows(
      child: ListView(
        children: [
          for (final name in ['first', 'second'])
            SwipeRow(
              ground: Colors.white,
              actions: [
                SwipeAction(
                  icon: Icons.edit,
                  label: 'Edit',
                  onPressed: () => done.add('edit $name'),
                ),
                SwipeAction(
                  icon: Icons.delete,
                  label: 'Delete',
                  serious: true,
                  onPressed: () => done.add('delete $name'),
                ),
              ],
              child: SizedBox(height: 80, child: Center(child: Text(name))),
            ),
        ],
      ),
    );

    setUp(() => done = []);

    testWidgets('opens to its actions, one row at a time', (tester) async {
      await show(tester, rows());
      final start = tester.getCenter(find.text('first')).dx;
      await tester.drag(find.text('first'), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(done, isEmpty);
      expect(tester.getCenter(find.text('first')).dx, start - 156);
      await tester.drag(find.text('second'), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('first')).dx, start);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(done, ['edit second']);
      expect(find.text('Edit'), findsNothing, reason: 'it closes again');
    });

    testWidgets('a long swipe picks the last action, a short one nothing', (
      tester,
    ) async {
      await show(tester, rows());
      await tester.drag(find.text('first'), const Offset(-50, 0));
      await tester.pumpAndSettle();
      expect(done, isEmpty);
      expect(find.text('Delete'), findsNothing);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('first')),
      );
      for (var i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(-10, 0));
      }
      expect(done, isEmpty, reason: 'only letting go decides');
      await gesture.up();
      await tester.pumpAndSettle();
      expect(done, ['delete first']);
    });

    testWidgets('touching an open row only closes it', (tester) async {
      var opened = 0;
      await show(
        tester,
        SwipeRow(
          ground: Colors.white,
          actions: [
            SwipeAction(icon: Icons.edit, label: 'Edit', onPressed: () {}),
          ],
          child: InkWell(
            onTap: () => opened++,
            child: const SizedBox(
              height: 80,
              child: Center(child: Text('row')),
            ),
          ),
        ),
      );
      await tester.drag(find.text('row'), const Offset(-100, 0));
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsOneWidget);
      await tester.tap(find.text('row'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsNothing);
      expect(opened, 0);
      await tester.tap(find.text('row'));
      expect(opened, 1);
    });

    testWidgets('screen readers get the actions by name', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(tester, rows());
      expect(
        tester.getSemantics(find.text('first')),
        isSemantics(
          customActions: const [
            CustomSemanticsAction(label: 'Edit'),
            CustomSemanticsAction(label: 'Delete'),
          ],
          hasScrollLeftAction: false,
          hasScrollRightAction: false,
        ),
      );
      semantics.dispose();
    });
  });

  group('code slots', () {
    late TextEditingController code;

    Future<GlobalKey<FormState>> slots(WidgetTester tester) async {
      code = TextEditingController();
      addTearDown(code.dispose);
      final form = GlobalKey<FormState>();
      await show(
        tester,
        Form(
          key: form,
          child: CodeSlots(
            controller: code,
            length: 8,
            alphabet: 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789',
            label: 'Code',
            wrongCharacter: 'never I, O, 0 or 1',
            validator: (value) => value!.length < 8 ? 'too short' : null,
          ),
        ),
      );
      return form;
    }

    testWidgets('a pasted code is cleaned up and fills every slot', (
      tester,
    ) async {
      final form = await slots(tester);
      await tester.enterText(find.byType(TextField), ' abcd-2345 ');
      await tester.pumpAndSettle();
      expect(code.text, 'ABCD2345');
      expect(form.currentState!.validate(), isTrue);
      for (final character in 'ABCD2345'.split('')) {
        expect(find.text(character), findsOneWidget);
      }
    });

    testWidgets('an emoji is left out, because its halves cannot be drawn', (
      tester,
    ) async {
      await slots(tester);
      await tester.enterText(find.byType(TextField), 'AB😀C👨‍👩‍👧D');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(code.text, 'ABCD');
    });

    testWidgets('a character no code contains is named at once', (
      tester,
    ) async {
      final form = await slots(tester);
      await tester.enterText(find.byType(TextField), 'ab0');
      await tester.pumpAndSettle();
      expect(find.text('never I, O, 0 or 1'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'ab');
      await tester.pumpAndSettle();
      expect(find.text('never I, O, 0 or 1'), findsNothing);
      expect(form.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('too short'), findsOneWidget);
    });
  });

  testWidgets('a hidden code is nowhere to be found until it is shown', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var copied = 0;
    await show(
      tester,
      KeyReveal(
        value: 'K7PM4XQ9',
        alphabet: 'ABCDEFGH23456789',
        onCopy: () => copied++,
      ),
    );
    expect(find.text('K'), findsNothing);
    expect(find.bySemanticsLabel('The code is hidden'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('K 7 P M')), findsNothing);
    await tester.tap(find.byTooltip('Copy code'));
    expect(copied, 1, reason: 'copying does not need to show it');
    await tester.tap(find.byTooltip('Show code'));
    await tester.pumpAndSettle();
    for (final character in 'K7PM4XQ9'.split('')) {
      expect(find.text(character), findsOneWidget);
    }
    expect(
      find.bySemanticsLabel('The code is K 7 P M 4 X Q 9'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Hide code'));
    await tester.pumpAndSettle();
    expect(find.text('K'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a code can be read at every size of text', (tester) async {
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    for (final scale in [1.0, 1.5, 2.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await show(
        tester,
        KeyReveal(
          key: ValueKey(scale),
          value: 'K7PM4XQ9',
          alphabet: 'ABCDEFGH23456789',
          onCopy: () {},
        ),
      );
      await tester.tap(find.byTooltip('Show code'));
      await tester.pumpAndSettle();
      final letters = [
        for (final character in 'K7PM4XQ9'.split(''))
          tester.getRect(find.text(character)),
      ];
      for (var i = 1; i < letters.length; i++) {
        // The letters of the font in tests are wider than any real one.
        expect(
          letters[i].left - letters[i - 1].right,
          greaterThan(-0.12 * letters[i].width),
          reason: 'letter $i at $scale',
        );
      }
      expect(
        letters.last.right,
        lessThan(tester.getRect(find.byTooltip('Hide code')).left),
      );
    }
  });

  group('glide select', () {
    late List<int?> chosen;

    Future<void> select(WidgetTester tester) => show(
      tester,
      GlideSelect<int?>(
        label: 'Payment',
        value: 2,
        options: const {null: 'Any', 1: 'Cash', 2: 'Card'},
        onChanged: chosen.add,
      ),
    );

    setUp(() => chosen = []);

    testWidgets('choosing “none” is not the same as closing', (tester) async {
      await select(tester);
      await tester.tap(find.text('Card'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(chosen, isEmpty);
      expect(find.text('Any'), findsNothing);
      await tester.tap(find.text('Card'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any'));
      await tester.pumpAndSettle();
      expect(chosen, [null]);
    });

    testWidgets('works with the keyboard alone', (tester) async {
      await select(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(chosen, [1]);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(chosen, [1]);
      expect(find.text('Any'), findsNothing);
    });
  });

  testWidgets('the whole line of a switch works, and says its state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final values = <bool>[];
    Widget row({required bool value}) => SquishSwitch(
      label: 'Show deleted',
      value: value,
      onChanged: values.add,
    );
    await show(tester, row(value: false));
    await tester.tap(find.text('Show deleted'));
    await show(tester, row(value: true));
    await tester.pumpAndSettle();
    expect(values, [true]);
    expect(
      tester.getSemantics(find.text('Show deleted')),
      isSemantics(hasToggledState: true, isToggled: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  group('toast', () {
    Future<void> toast(WidgetTester tester, [String text = 'Saved.']) async {
      await show(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => ToastHost.show(context, text),
            child: const Text('go'),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets('is announced and leaves by itself', (tester) async {
      final semantics = tester.ensureSemantics();
      await toast(tester);
      expect(
        tester.getSemantics(find.text('Saved.')),
        isSemantics(isLiveRegion: true, label: 'Saved.'),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Saved.'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Saved.'), findsNothing);
      semantics.dispose();
    });

    testWidgets('stays as long on a device without movement', (tester) async {
      useStillDevice(tester);
      await toast(tester);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pump(const Duration(milliseconds: 2900));
      expect(find.text('Saved.'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Saved.'), findsNothing);
    });

    testWidgets('waits while it is held, and goes when swiped down', (
      tester,
    ) async {
      await toast(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Saved.')),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(seconds: 20));
      expect(find.text('Saved.'), findsOneWidget);
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.fling(find.text('Saved.'), const Offset(0, 80), 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Saved.'), findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets('a new message replaces the one before', (tester) async {
      await toast(tester, 'First.');
      final context = tester.element(find.text('go'));
      ToastHost.show(context, 'Second.', mark: Mark.attention);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('First.'), findsNothing);
      expect(find.text('Second.'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Second.'), findsNothing);
    });
  });

  group('balance over time', () {
    final trend = Trend.of(
      [
        for (final (daysAgo, money) in [
          (9, credit(500000)),
          (4, debit(120050)),
          (0, debit(9950)),
          (-3, credit(700)),
        ])
          (DateTime(2026, 5, 20 - daysAgo, 12).microsecondsSinceEpoch, money),
      ],
      today: DateTime(2026, 5, 20),
      days: 10,
    );

    /// Where a day stands, on a chart of [days] days. The amounts at its side do not
    /// belong to it.
    Offset Function(int) dayOn(WidgetTester tester, int days) {
      final chart = find.descendant(
        of: find.byType(BalanceRibbon),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint &&
              '${widget.painter.runtimeType}' == '_RibbonPainter',
        ),
      );
      final area = tester.getRect(chart);
      final side =
          (tester.widget<CustomPaint>(chart).painter! as dynamic).side
              as double;
      return (i) =>
          Offset(area.left + (area.width - side) * i / days, area.center.dy);
    }

    testWidgets('sums up at rest and reads any day under a finger', (
      tester,
    ) async {
      await show(tester, BalanceRibbon(trend: trend));
      await tester.pumpAndSettle();
      expect(find.text('₹3,700.00'), findsOneWidget);
      expect(find.text('today'), findsOneWidget);
      expect(find.text('+₹3,700.00 in 10 days'), findsOneWidget);
      expect(
        find.text('Not shown here: +₹7.00 dated after today.'),
        findsOneWidget,
      );
      final day = dayOn(tester, 10);
      final gesture = await tester.startGesture(day(9));
      await gesture.moveTo(day(7));
      await gesture.moveTo(day(6));
      await tester.pump();
      expect(find.text('₹3,799.50'), findsOneWidget);
      expect(find.text('on 16 May'), findsOneWidget);
      expect(find.text('−₹1,200.50 that day'), findsOneWidget);
      await gesture.moveTo(day(3));
      await tester.pump();
      expect(find.text('₹5,000.00'), findsOneWidget);
      expect(find.text('on 13 May'), findsOneWidget);
      expect(find.text('No change that day'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        find.text('on 13 May'),
        findsOneWidget,
        reason: 'a finger hides what it touches, so the reading stays',
      );
      await tester.tapAt(day(0));
      await tester.pump();
      expect(find.text('₹0.00'), findsOneWidget);
      await tester.tapAt(day(0));
      await tester.pumpAndSettle();
      expect(find.text('+₹3,700.00 in 10 days'), findsOneWidget);
    });

    testWidgets('begins with a young book, and says so', (tester) async {
      final young = Trend.of(
        [(DateTime(2026, 5, 8, 12).microsecondsSinceEpoch, credit(2100000))],
        today: DateTime(2026, 5, 20),
        days: 365,
      ).last(365);
      await show(tester, BalanceRibbon(trend: young));
      await tester.pumpAndSettle();
      expect(find.text('+₹21,000.00 since 8 May'), findsOneWidget);
      // From the day before it began until today.
      await tester.tapAt(dayOn(tester, 13)(1));
      await tester.pump();
      expect(find.text('on 8 May'), findsOneWidget);
      expect(find.text('+₹21,000.00 that day'), findsOneWidget);
    });

    testWidgets('a mouse reads by pointing, and a click changes nothing', (
      tester,
    ) async {
      await show(tester, BalanceRibbon(trend: trend));
      final chart = dayOn(tester, 10)(4);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(chart);
      await tester.pump();
      expect(find.text('₹5,000.00'), findsOneWidget);
      await mouse.down(chart);
      await mouse.up();
      await tester.pump();
      expect(find.text('₹5,000.00'), findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(find.text('+₹3,700.00 in 10 days'), findsOneWidget);
    });

    testWidgets('can be read with keys and by a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(tester, BalanceRibbon(trend: trend));
      const name = 'Balance over the last 10 days';
      final chart = find.bySemanticsLabel(name);
      expect(
        tester.getSemantics(chart).value,
        '₹3,700.00 today, +₹3,700.00 in 10 days',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      for (var i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      }
      await tester.pump();
      expect(
        tester.getSemantics(chart).value,
        '₹3,799.50 on 16 May, −₹1,200.50 that day',
      );
      tester.semantics.increase(find.semantics.byLabel(name));
      await tester.pump();
      expect(
        tester.getSemantics(chart).value,
        '₹3,799.50 on 17 May, No change that day',
      );
      semantics.dispose();
    });
  });

  testWidgets('a title stands above its page, however wide the window', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (window, left) in [(400.0, 0.0), (1200.0, 340.0)]) {
      tester.view.physicalSize = Size(window, 800);
      await tester.pumpWidget(
        MaterialApp(
          theme: paisaTheme(Brightness.dark),
          home: const SheetPage(title: 'Title', body: SizedBox()),
        ),
      );
      final title = tester.getTopLeft(find.text('Title')).dx;
      expect(title, inInclusiveRange(left, left + 24));
    }
  });

  test('a row counts as new only once', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final arrivals = Arrivals()..record(['a', 'b']);
    expect([arrivals.orderOf('a'), arrivals.orderOf('b')], [0, 1]);
    arrivals.record(['c', 'a', 'b']);
    expect(arrivals.orderOf('c'), 0);
    expect(arrivals.orderOf('a'), isNull);
    arrivals.record(['c', 'a', 'b']);
    expect(arrivals.orderOf('d'), isNull);
  });

  test('the same ID gives the same seal on every device', () {
    // Worked out separately. A browser counts differently beyond 53 bits.
    expect(seedOf(''), 7);
    expect(seedOf('a'), 7 * 31 + 97);
    expect(seedOf('f' * 32), lessThan(1 << 29));
    expect(seedOf('f' * 32), 160460807, reason: 'must never change');
  });

  testWidgets('all of it fits a narrow screen with double-size text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 2400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final code = TextEditingController(text: 'WWWW');
    addTearDown(code.dispose);
    await show(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const FittedBox(child: RollingFigures('−₹49,99,99,99,999.95')),
          RubberSegment<int>(
            value: 7,
            options: const {7: '7 days', 30: '30 days', 365: '1 year'},
            onChanged: (_) {},
          ),
          CodeSlots(
            controller: code,
            length: 8,
            alphabet: 'W',
            label: 'Code',
            wrongCharacter: '',
          ),
          KeyReveal(value: 'WWWWWWWW', alphabet: 'W', onCopy: () {}),
          GlideSelect<int>(
            label: 'Payment',
            value: 1,
            options: const {1: 'A long name for a way to pay with a bank'},
            onChanged: (_) {},
          ),
          SquishSwitch(
            label: 'Show deleted entries',
            value: true,
            onChanged: (_) {},
          ),
          BalanceRibbon(
            trend: Trend.of(
              [(0, const Money(Direction.debit, maxAmountMinor))],
              today: DateTime(2026),
              days: 7,
            ),
          ),
          const SloshGauge(percent: 140),
          const StatusMark(Mark.attention),
          const Seal('someone'),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
