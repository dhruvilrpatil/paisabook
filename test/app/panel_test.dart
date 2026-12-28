import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/app/routes.dart';
import 'package:paisabook/ui/calendar.dart';
import 'package:paisabook/ui/theme.dart';

import '../support/real_font.dart';
import '../support/tour.dart';

/// The panel for a new entry on small phones, with large text, and lying on its side.
void main() {
  setUpAll(loadRealFont);

  final amount = find.byKey(const Key('amount'));

  Future<Tour> open(WidgetTester tester, PhoneShape phone, double scale) async {
    final tour = Tour(tester, look: (_) async {});
    await tour.start(phone, Brightness.light, scale);
    await tour.enter();
    await tour.goTo(Routes.newEntry(Tour.goa));
    return tour;
  }

  testWidgets('an amount is always seen whole', (tester) async {
    final field = find.descendant(
      of: amount,
      matching: find.byType(EditableText),
    );
    for (final (phone, scale) in [
      (PhoneShape.buttons, 1.0),
      (PhoneShape.buttons, 1.3),
      (PhoneShape.buttons, 2.0),
      (const PhoneShape('small', Size(320, 568), EdgeInsets.zero), 2.0),
      (PhoneShape.lying, 1.0),
    ]) {
      final tour = await open(tester, phone, scale);
      double? height;
      for (final text in ['', '6', '640.00', '18400.50', '9999999.99']) {
        await tester.enterText(amount, text);
        await tester.pumpAndSettle();
        final reason = '$text on ${phone.name} at $scale';
        // Nothing is left to scroll to, so every figure is in sight.
        final shown = tester.state<EditableTextState>(field).renderEditable;
        expect(shown.maxScrollExtent, 0, reason: reason);
        height ??= tester.getSize(amount).height;
        expect(tester.getSize(amount).height, height, reason: 'jumps: $reason');
      }
      // A long sum gets small, but never too small to read.
      await tester.enterText(amount, '1840÷4+1250×3−99.50+18400×2+75×12');
      await tester.pumpAndSettle();
      final size = tester.widget<EditableText>(field).style.fontSize!;
      expect(size * scale, greaterThanOrEqualTo(14.9));
      await tour.stop();
    }
  });

  testWidgets('a rejected amount never pushes the keys away', (tester) async {
    for (final (phone, scale) in [
      (PhoneShape.buttons, 1.0),
      (PhoneShape.buttons, 2.0),
      (const PhoneShape('small', Size(320, 568), EdgeInsets.zero), 2.0),
      (PhoneShape.lying, 1.0),
      (PhoneShape.lying, 2.0),
    ]) {
      final tour = await open(tester, phone, scale);
      await tester.ensureVisible(find.bySemanticsLabel('Calculator'));
      await tester.tap(find.bySemanticsLabel('Calculator'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('save')));
      await tester.tap(find.byKey(const Key('save')));
      await tester.pumpAndSettle();
      final reason = find.textContaining('Enter an amount like');
      expect(reason, findsOneWidget);
      expect(tester.takeException(), isNull, reason: '${phone.name} $scale');
      // Every line of it is there, and the button is as high as the amount beside it.
      final button = tester.getRect(find.byKey(const Key('save')));
      expect(
        button.bottom,
        greaterThanOrEqualTo(tester.getRect(reason).bottom),
      );
      expect(button.top, lessThanOrEqualTo(tester.getRect(amount).top));
      for (final key in ['divided by', '8', 'double zero']) {
        await tester.ensureVisible(find.bySemanticsLabel(key));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.bySemanticsLabel(key)).bottom,
          lessThanOrEqualTo(phone.size.height - phone.bars.bottom),
        );
      }
      await tour.stop();
    }
  });

  testWidgets('a date or time that is typed wrong is explained in full', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final now = DateTime(2026, 12, 25, 10, 30);
    for (final phone in [
      PhoneShape.gestures,
      PhoneShape.buttons,
      PhoneShape.lying,
      const PhoneShape('small', Size(320, 568), EdgeInsets.zero),
    ]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final (what, ask, pen, reason) in [
          (
            'day',
            (BuildContext context) => askForDay(context, now),
            Icons.edit_outlined,
            'Invalid format.',
          ),
          ('days', askForDays, Icons.edit_outlined, 'Invalid format.'),
          (
            'time',
            (BuildContext context) =>
                askForTime(context, TimeOfDay.fromDateTime(now)),
            Icons.keyboard_outlined,
            'Enter a valid time',
          ),
        ]) {
          final where = '$what on ${phone.name} at $scale';
          tester.view
            ..devicePixelRatio = 1
            ..physicalSize = phone.size;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey(where),
              theme: paisaTheme(Brightness.light),
              home: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ask(context),
                  child: const Text('Ask'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Ask'));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(pen));
          await tester.pumpAndSettle();
          for (final field in [
            find.byType(TextField).first,
            find.byType(TextField).last,
          ]) {
            await tester.enterText(field, what == 'time' ? '99' : 'later');
          }
          // The clock can be pushed sideways on a phone that is narrower than it.
          await tester.ensureVisible(find.text('OK'));
          await tester.tap(find.text('OK'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: where);
          expect(find.text(reason), findsWidgets, reason: where);
        }
      }
    }
  });

  testWidgets('lying on its side, everything of an entry is in sight', (
    tester,
  ) async {
    final tour = await open(tester, PhoneShape.lying, 1);
    for (final part in [
      find.text('Date: now'),
      find.text('Cash'),
      find.byKey(const Key('category')),
      find.byKey(const Key('note')),
      find.byKey(const Key('save')),
      find.bySemanticsLabel('double zero'),
    ]) {
      expect(part.hitTestable(), findsOneWidget);
    }
    await tour.stop();
  });
}
