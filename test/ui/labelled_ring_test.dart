import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/ui/donut.dart';
import 'package:paisabook/ui/labelled_ring.dart';
import 'package:paisabook/ui/theme.dart';

void main() {
  test('names around a ring never overlap, whatever the parts are', () {
    final random = Random(11);
    for (var round = 0; round < 400; round++) {
      final shares = [
        for (var i = 1 + random.nextInt(25); i > 0; i--)
          random.nextInt(random.nextBool() ? 200 : 5000),
      ]..sort((a, b) => b - a);
      if (shares.first == 0) continue;
      final width = 260.0 + random.nextInt(500);
      final ring = (width * 0.5).clamp(140.0, 250.0);
      final line = 17.0 + random.nextInt(18);
      final area = Size(width, ring + 2 * max(line, 26));
      final labels = ringLabels(shares, area: area, ring: ring, line: line);
      final centre = area.center(Offset.zero);
      for (final label in labels) {
        final words = label.isRight
            ? Rect.fromLTWH(
                label.end.dx,
                label.end.dy - line / 2,
                label.room,
                line,
              )
            : Rect.fromLTWH(
                label.end.dx - label.room,
                label.end.dy - line / 2,
                label.room,
                line,
              );
        // Inside the area, and clear of the ring at that height.
        expect(words.left, greaterThanOrEqualTo(0));
        expect(words.right, lessThanOrEqualTo(width));
        expect(words.top, greaterThanOrEqualTo(-0.001));
        expect(words.bottom, lessThanOrEqualTo(area.height + 0.001));
        expect(
          (label.end - centre).distance,
          greaterThan(ring / 2 * Donut.rim),
        );
        // And no line crosses the ring.
        expect(
          (label.knee - centre).distance,
          greaterThan(ring / 2 * Donut.rim),
        );
        for (final other in labels) {
          if (other.part <= label.part || other.isRight != label.isRight) {
            continue;
          }
          expect(
            (other.end.dy - label.end.dy).abs(),
            greaterThanOrEqualTo(line - 0.001),
          );
        }
      }
      expect({for (final each in labels) each.part}, hasLength(labels.length));
    }
  });

  test('a single part has its name, and nothing has none', () {
    const area = Size(390, 250);
    final one = ringLabels(const [10000], area: area, ring: 195, line: 18);
    expect(one.single.part, 0);
    expect(one.single.isRight, isTrue);
    expect(ringLabels(const [], area: area, ring: 195, line: 18), isEmpty);
  });

  testWidgets('a part and its name both lead to it', (tester) async {
    final pressed = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: paisaTheme(Brightness.dark),
        home: Scaffold(
          body: SizedBox(
            width: 390,
            child: LabelledRing(
              shares: const [6700, 2900, 390, 10],
              names: const ['Rent', 'Food', 'Tea', 'Tiny'],
              colors: const [
                Colors.amber,
                Colors.blue,
                Colors.green,
                Colors.pink,
              ],
              onPressed: pressed.add,
              child: const Text('middle'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('67%'), findsOneWidget);
    expect(find.text('29%'), findsOneWidget);
    // No room for the number on this one, so its name has it.
    expect(find.text('Tea 4%'), findsOneWidget);
    // Too small for a name or a number. The list has it.
    expect(find.textContaining('Tiny'), findsNothing);
    await tester.tap(find.text('Rent'));
    await tester.tap(find.text('29%'), warnIfMissed: false);
    // The middle is no part.
    await tester.tapAt(tester.getCenter(find.byType(Donut)));
    expect(pressed, [0, 1]);
  });
}
