import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/domain/chart_scale.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/domain/trend.dart';
import 'package:paisabook/ui/balance_ribbon.dart';
import 'package:paisabook/ui/donut.dart';
import 'package:paisabook/ui/month_bars.dart';
import 'package:paisabook/ui/theme.dart';

import '../support/entry_fixtures.dart';
import '../support/test_app.dart';

/// Measures what the graphs really draw, and compares it with sums that are worked
/// out here in another way.
void main() {
  Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: paisaTheme(Brightness.dark),
      home: Scaffold(
        body: Center(child: SizedBox(width: 320, child: child)),
      ),
    ),
  );
  BigInt paise(num value) => BigInt.from(value);

  testWidgets('every day of the line stands at the height of its balance', (
    tester,
  ) async {
    useStillDevice(tester);
    final random = Random(21);
    final today = DateTime(2026, 12, 25);
    for (var round = 0; round < 12; round++) {
      final size = pow(10, 3 + random.nextInt(8)).toInt();
      // The day, counted back from today, and what it changed.
      final changes = [
        for (var i = 0; i < 3 + random.nextInt(25); i++)
          (
            random.nextInt(40),
            (1 + random.nextInt(size)) * (random.nextInt(3) == 0 ? -1 : 1),
          ),
      ];
      final asked = [7, 30, 365][round % 3];
      final trend = Trend.of(
        [
          for (final (daysAgo, change) in changes)
            (
              DateTime(2026, 12, 25 - daysAgo, 12).microsecondsSinceEpoch,
              change > 0 ? credit(change) : debit(-change),
            ),
        ],
        today: today,
        days: 365,
      ).last(asked);
      await show(
        tester,
        BalanceRibbon(key: ValueKey(round), trend: trend, height: 84),
      );

      // Worked out here, one day after the other.
      BigInt balance(int daysAgo) => changes
          .where((change) => change.$1 >= daysAgo)
          .fold(BigInt.zero, (sum, change) => sum + paise(change.$2));
      final days = trend.days;
      final shown = [for (var ago = days; ago >= 0; ago--) balance(ago)];
      final scale = ChartScale.around(shown);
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
      final width = area.width - side;
      for (var read = 0; read < 6; read++) {
        final i = random.nextInt(days + 1);
        final x = width * i / days;
        await tester.tapAt(area.topLeft + Offset(x, 40));
        await tester.pump();
        final part = (shown[i] - scale.low) / (scale.high - scale.low);
        expect(
          chart,
          paints..something(
            (method, arguments) =>
                method == #drawCircle &&
                ((arguments[0] as Offset) - Offset(x, 9 + 84 * (1 - part)))
                        .distance <
                    0.1,
          ),
          reason: 'round $round, $asked days, ${days - i} days ago',
        );
        expect(find.text(formatRupees(shown[i])), findsOneWidget);
        // Back to the whole period.
        await tester.tapAt(area.topLeft + Offset(x, 40));
        await tester.pump();
      }
    }
  });

  testWidgets('every bar is as long as its amount', (tester) async {
    useStillDevice(tester);
    final random = Random(22);
    for (var round = 0; round < 12; round++) {
      final size = pow(10, 2 + random.nextInt(9)).toInt();
      final amounts = [
        for (var i = 0; i < 3 + random.nextInt(4); i++)
          (
            random.nextInt(4) == 0 ? 0 : 1 + random.nextInt(size),
            random.nextInt(4) == 0 ? 0 : 1 + random.nextInt(size),
          ),
      ];
      await show(
        tester,
        MonthBars(
          key: ValueKey(round),
          height: 100,
          months: [
            for (final (i, (income, expense)) in amounts.indexed)
              (
                name: 'M$i',
                totals: Totals(paise(income), paise(expense)),
                words: '$i',
              ),
          ],
          chosen: 0,
          onChosen: (_) {},
        ),
      );
      final highest = ChartScale.around([
        for (final (a, b) in amounts) ...[paise(a), paise(b)],
      ]).high;
      for (final (ink, values) in [
        (HeadMarks.income, [for (final (a, _) in amounts) a]),
        (HeadMarks.expense, [for (final (_, b) in amounts) b]),
      ]) {
        final bars = find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration! as BoxDecoration).color == ink,
        );
        expect(bars, findsNWidgets(values.length));
        for (final (i, value) in values.indexed) {
          expect(
            tester.getSize(bars.at(i)).height,
            closeTo(
              value == 0 ? 0 : max(100 * (paise(value) / highest), 2),
              0.02,
            ),
          );
        }
      }
    }
  });

  testWidgets('every part of the ring is as large as its share', (
    tester,
  ) async {
    useStillDevice(tester);
    final random = Random(23);
    for (var round = 0; round < 20; round++) {
      // The first ones have a single part, which has to fill the whole ring.
      final shares = [
        for (var i = 0; i < (round < 2 ? 1 : 1 + random.nextInt(6)); i++)
          300 + random.nextInt(5000),
      ]..sort((a, b) => b.compareTo(a));
      final whole = shares.fold(0, (sum, share) => sum + share);
      final inks = [
        for (var i = 0; i < shares.length; i++)
          Color(Colors.primaries[i].toARGB32()),
      ];
      await show(
        tester,
        Center(
          child: Donut(
            key: ValueKey(round),
            size: 200,
            shares: shares,
            colors: inks,
            chosen: null,
            onChosen: (_) {},
            child: const SizedBox(),
          ),
        ),
      );
      Offset at(double turn) =>
          const Offset(100, 100) +
          Offset(cos(turn * 2 * pi - pi / 2), sin(turn * 2 * pi - pi / 2)) * 70;
      final ring = find.descendant(
        of: find.byType(Donut),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint &&
              '${widget.painter.runtimeType}' == '_DonutPainter',
        ),
      );
      final pattern = paints;
      var from = 0.0;
      for (final (i, share) in shares.indexed) {
        final to = from + share / whole;
        // Two pixels are free between neighbours, and a little for rounding.
        const edge = 0.004;
        pattern.path(
          color: inks[i],
          includes: [at(from + edge), at((from + to) / 2), at(to - edge)],
          excludes: [
            if (shares.length > 1) ...[at(from - edge), at(to + edge)],
          ],
        );
        from = to;
      }
      expect(ring, pattern, reason: '$shares');
    }
  });
}
