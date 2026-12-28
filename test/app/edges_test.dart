import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/edges.dart';
import '../support/tour.dart';

/// No screen may put words or buttons under the bars of the device: the time at the top,
/// and the bar to go home at the bottom.
void main() {
  testWidgets('what lies under a bar is found', (tester) async {
    const phone = PhoneShape.buttons;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = phone.size;
    addTearDown(tester.view.reset);
    Future<List<String>> look(Widget page) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
      return underTheBars(tester, phone.bars);
    }

    Widget list(double bottom) => Padding(
      padding: const EdgeInsets.only(top: 40),
      child: ListView(
        padding: EdgeInsets.only(bottom: bottom),
        children: [for (var i = 0; i < 40; i++) Text('Row $i')],
      ),
    );
    expect(
      await look(const Text('Name')),
      everyElement(contains('"Name" under the upper bar')),
    );
    expect(
      await look(
        Align(
          alignment: Alignment.bottomCenter,
          child: TextButton(onPressed: () {}, child: const Text('Save')),
        ),
      ),
      contains(startsWith('button "Save" under the lower bar')),
    );
    // Rows may pass below the lower bar, but the last one has to come out of it.
    expect(await look(list(50)), isEmpty);
    expect(
      await look(list(20)),
      contains(startsWith('text "Row 39" under the lower bar')),
    );
    expect(await look(const Center(child: Text('In the middle'))), isEmpty);
  });

  for (final (phone, brightness, scale) in [
    (PhoneShape.gestures, Brightness.dark, 1.0),
    (PhoneShape.island, Brightness.light, 1.0),
    (PhoneShape.buttons, Brightness.light, 2.0),
    (PhoneShape.lying, Brightness.dark, 1.0),
    (PhoneShape.tablet, Brightness.light, 1.3),
  ]) {
    testWidgets('${phone.name}, text $scale times as large', (tester) async {
      final faults = <String>[];
      final tour = Tour(
        tester,
        look: (screen) async {
          if (tester.takeException() case final Object problem?) {
            faults.add('$screen: ${_brief(problem)}');
          }
          for (final fault in await underTheBars(tester, phone.bars)) {
            faults.add('$screen: $fault');
          }
        },
      );
      await tour.start(phone, brightness, scale);
      try {
        await tour.play();
      } on StateError catch (error) {
        faults.add(error.message);
      }
      expect(faults.join('\n'), '');
      await tour.stop();
    });
  }
}

/// What went wrong, and in which part of the app.
String _brief(Object problem) {
  if (problem is! FlutterError) return '$problem'.split('\n').first;
  final where = [
    for (final each in problem.diagnostics)
      if (each.toStringDeep() case final text when text.contains('creator:'))
        text.split('creator:')[1].split('parentData').first,
  ].join(' ').replaceAll(RegExp(r'\s+'), ' ');
  return '${problem.message.split('\n').first} $where';
}
