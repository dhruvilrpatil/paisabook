import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/ui/donut.dart';
import 'package:paisabook/ui/icon_rail.dart';
import 'package:paisabook/ui/keypad.dart';
import 'package:paisabook/ui/month_bars.dart';
import 'package:paisabook/ui/month_grid.dart';
import 'package:paisabook/ui/pill_nav.dart';
import 'package:paisabook/ui/theme.dart';

import '../support/entry_fixtures.dart';

/// The components of the book page, with their movement switched on.
void main() {
  Future<void> show(WidgetTester tester, Widget child, {double width = 360}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: paisaTheme(Brightness.dark),
          home: Scaffold(
            body: Center(
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      );

  group('keypad', () {
    late TextEditingController amount;

    Future<void> pad(WidgetTester tester, [String text = '']) async {
      amount = TextEditingController(text: text);
      addTearDown(amount.dispose);
      await show(tester, Keypad(controller: amount));
    }

    Future<void> press(WidgetTester tester, String key) async {
      await tester.tap(find.bySemanticsLabel(key));
      await tester.pump();
    }

    testWidgets('types and deletes where the cursor is', (tester) async {
      await pad(tester, '129');
      amount.selection = const TextSelection.collapsed(offset: 2);
      await press(tester, '5');
      expect(amount.text, '1259');
      expect(amount.selection.baseOffset, 3);
      await press(tester, 'Delete the last one');
      expect(amount.text, '129');
      // What is marked is replaced as a whole.
      amount.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
      await press(tester, 'double zero');
      expect(amount.text, '00');
      amount.selection = const TextSelection.collapsed(offset: 0);
      await press(tester, 'Delete the last one');
      expect(amount.text, '00', reason: 'nothing stands before the cursor');
    });

    testWidgets('opens the calculator when there is something to work out', (
      tester,
    ) async {
      await pad(tester, '10+5');
      expect(find.bySemanticsLabel('divided by'), findsOneWidget);
      await press(tester, 'Hide the calculator');
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('divided by'), findsNothing);
      expect(amount.text, '10+5', reason: 'hiding it changes nothing');
    });

    testWidgets('every key is large enough and does nothing while saving', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pad(tester, '7+');
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await show(tester, Keypad(controller: amount, enabled: false));
      await tester.tap(find.text('1'));
      await tester.tap(find.text('C'));
      expect(amount.text, '7+');
      semantics.dispose();
    });
  });

  testWidgets('the ring can change again while it still moves', (tester) async {
    Future<void> ring(List<int> shares) => show(
      tester,
      Center(
        child: Donut(
          shares: shares,
          colors: [for (final (i, _) in shares.indexed) Colors.primaries[i]],
          chosen: null,
          onChosen: (_) {},
          child: const SizedBox(),
        ),
      ),
    );
    for (final shares in [
      [5000, 3000, 1000, 1000],
      [10000],
      <int>[],
      [4000, 3000, 2000, 500, 500],
      [6000, 4000],
    ]) {
      await ring(shares);
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull, reason: '$shares');
    }
    await tester.pumpAndSettle();
  });

  testWidgets('the ring knows which part was touched', (tester) async {
    final touched = <int?>[];
    await show(
      tester,
      Center(
        child: Donut(
          size: 200,
          // A half, a quarter and two eighths.
          shares: const [5000, 2500, 1250, 1250],
          colors: const [Colors.red, Colors.green, Colors.blue, Colors.orange],
          chosen: 1,
          onChosen: touched.add,
          child: const Text('middle'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final centre = tester.getCenter(find.byType(Donut));
    // Clockwise from the top, as a part of a whole turn.
    Future<void> touch(double turn, [double distance = 75]) async {
      final angle = turn * 2 * pi - pi / 2;
      await tester.tapAt(centre + Offset(cos(angle), sin(angle)) * distance);
      await tester.pumpAndSettle();
    }

    await touch(0.02);
    await touch(0.48);
    await touch(0.8);
    await touch(0.98);
    expect(touched, [0, 0, 2, 3]);
    touched.clear();
    await touch(0.6);
    expect(touched, [null], reason: 'the chosen one steps back');
    touched.clear();
    await touch(0.3, 10);
    await touch(0.125, 130);
    expect(touched, [null, null], reason: 'the middle and a corner');
  });

  testWidgets('a month begins on the right day and has all its days', (
    tester,
  ) async {
    final chosen = <int?>[];
    for (final (month, days, first) in [
      // 1 February 2026 was a Sunday, 1 August a Saturday.
      (DateTime(2026, 2), 28, 0),
      (DateTime(2026, 8), 31, 6),
      (DateTime(2028, 2), 29, 2),
    ]) {
      await show(
        tester,
        MonthGrid(
          month: month,
          today: DateTime(2026, 2, 3),
          weights: const {1: 1, 2: 0.2},
          chosen: 2,
          onChosen: chosen.add,
          describe: (day) => 'something',
        ),
      );
      expect(find.text('$days'), findsOneWidget);
      expect(find.text('${days + 1}'), findsNothing);
      final grid = tester.getRect(find.byType(MonthGrid));
      expect(
        (tester.getCenter(find.text('1')).dx - grid.left) ~/ (grid.width / 7),
        first,
      );
    }
    await tester.tap(find.text('1'));
    await tester.tap(find.text('2'));
    await tester.tap(find.text('5'), warnIfMissed: false);
    expect(chosen, [1, null], reason: 'nothing happened on the fifth');
    expect(find.bySemanticsLabel('1 February, something'), findsOneWidget);
  });

  testWidgets('the bars name every month with its exact sums', (tester) async {
    final chosen = <int>[];
    await show(
      tester,
      MonthBars(
        months: [
          (name: 'Jan', totals: Totals.zero, words: 'January, nothing'),
          (
            name: 'Feb',
            totals: Totals.of(credit(100)) + Totals.of(debit(99999999)),
            words: 'February, much',
          ),
        ],
        chosen: 1,
        onChosen: chosen.add,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.bySemanticsLabel('January, nothing'));
    expect(chosen, [0]);
  });

  testWidgets('the rail says which view is chosen', (tester) async {
    final semantics = tester.ensureSemantics();
    var view = 'a';
    late StateSetter rebuild;
    await show(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          rebuild = setState;
          return IconRail<String>(
            value: view,
            options: const {
              'a': (Icons.abc, 'Letters'),
              'b': (Icons.pin, 'Numbers'),
            },
            onChanged: (chosen) => rebuild(() => view = chosen),
          );
        },
      ),
    );
    await tester.tap(find.byTooltip('Numbers'));
    await tester.pumpAndSettle();
    expect(view, 'b');
    expect(
      tester.getSemantics(find.byIcon(Icons.pin)),
      isSemantics(hasCheckedState: true, isChecked: true),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('all labels of the bar have one size and fit', (tester) async {
    final pressed = <String>[];
    for (final (width, scale) in [(360.0, 1.0), (320.0, 2.0)]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: paisaTheme(Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: PillNav(
                    current: 0,
                    actions: [
                      for (final label in [
                        'Accounts',
                        'Transactions',
                        'Income',
                        'Expense',
                      ])
                        PillAction(
                          icon: Icons.add,
                          label: label,
                          isPlace: label.length > 7,
                          onPressed: () => pressed.add(label),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final sizes = {
        for (final text in tester.widgetList<Text>(
          find.descendant(
            of: find.byType(PillNav),
            matching: find.byType(Text),
          ),
        ))
          text.style!.fontSize,
      };
      expect(sizes, hasLength(1));
      expect(
        tester.getSize(find.text('TRANSACTIONS')).width,
        lessThanOrEqualTo(width / 4),
      );
    }
    await tester.tap(find.bySemanticsLabel('Expense'));
    expect(pressed, ['Expense']);
  });
}
