import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/ui/aurora.dart';
import 'package:paisabook/ui/light_rays.dart';
import 'package:paisabook/ui/theme.dart';

import '../support/test_app.dart';

/// Looks at the pixels of the lights behind the pages.
void main() {
  final frame = GlobalKey();

  Future<void> show(WidgetTester tester, Widget light, Size size) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(key: frame, child: light),
      ),
    );
  }

  Future<ByteData> pixels(WidgetTester tester) async =>
      (await tester.runAsync(() async {
        final page =
            frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await page.toImage();
        final data = await image.toByteData();
        image.dispose();
        return data!;
      }))!;

  Color at(ByteData data, Size size, int x, int y) {
    final i = (y * size.width.toInt() + x) * 4;
    return Color.fromARGB(
      255,
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  }

  /// Words need a contrast of 4.5, and signs one of 3.
  void expectReadable(ByteData data, Size size, double centre, String what) {
    const c = PaisaColors.head;
    double least(Iterable<Color> inks) => inks
        .map((ink) => ink.computeLuminance())
        .reduce((a, b) => a < b ? a : b);
    final word = least([c.ink, c.muted, c.brand]);
    final amount = least([c.income, c.expense, c.waiting, c.attention]);
    final sign = least([...c.tones, HeadMarks.income, HeadMarks.expense]);
    for (var y = 0; y < size.height; y += 5) {
      for (var x = 0; x < size.width; x += 5) {
        // Behind the name of the book, which has a ground of its own.
        if ((x - centre).abs() < 90 && y < 68) continue;
        final light = at(data, size, x, y).computeLuminance() + 0.05;
        final where = '$what at $x, $y';
        expect((word + 0.05) / light, greaterThan(4.45), reason: where);
        if (y < size.height * 0.22) continue;
        expect((amount + 0.05) / light, greaterThan(4.45), reason: where);
        expect((sign + 0.05) / light, greaterThan(2.95), reason: where);
      }
    }
  }

  for (final (name, size) in [
    ('a small phone', const Size(320, 568)),
    ('a phone', const Size(390, 844)),
    ('a tablet', const Size(800, 1200)),
  ]) {
    testWidgets('words can be read on every light, on $name', (tester) async {
      await show(tester, const Aurora(), size);
      for (final seconds in [3, 11, 17]) {
        await tester.pump(Duration(seconds: seconds));
        expectReadable(await pixels(tester), size, -999, 'aurora');
      }
      for (final tone in [null, RayTone.income, RayTone.expense]) {
        await show(
          tester,
          LightRays(
            key: ValueKey(tone),
            signal: tone == null ? null : LightSignal(tone, DateTime.now()),
          ),
          size,
        );
        for (final milliseconds in [300, 500, 900]) {
          await tester.pump(Duration(milliseconds: milliseconds));
          expectReadable(
            await pixels(tester),
            size,
            size.width / 2,
            '$name, ${tone == null ? 'at rest' : 'in colour'}',
          );
        }
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  /// How much of each colour is in the light, above the name of the book.
  Future<({int red, int green, int blue})> tone(WidgetTester tester) async {
    const size = Size(390, 844);
    final data = await pixels(tester);
    var (red, green, blue) = (0, 0, 0);
    for (var x = 20; x < 380; x += 10) {
      for (var y = 70; y < 160; y += 10) {
        final color = at(data, size, x, y);
        red += (color.r * 255).round();
        green += (color.g * 255).round();
        blue += (color.b * 255).round();
      }
    }
    return (red: red, green: green, blue: blue);
  }

  for (final isStill in [false, true]) {
    testWidgets('income is green and an expense is red, for three seconds'
        '${isStill ? ', also without movement' : ''}', (tester) async {
      if (isStill) useStillDevice(tester);
      const size = Size(390, 844);
      await show(tester, const LightRays(), size);
      await tester.pump(const Duration(seconds: 3));
      bool isPlain(({int red, int green, int blue}) light) =>
          light.blue > light.green && light.blue > light.red;
      expect(isPlain(await tone(tester)), isTrue);

      for (final (answer, isRight) in [
        (
          RayTone.income,
          (({int red, int green, int blue}) l) => l.green > l.red * 2,
        ),
        (
          RayTone.expense,
          (({int red, int green, int blue}) l) => l.red > l.green * 2,
        ),
      ]) {
        final signal = LightSignal(answer, DateTime.now());
        await show(tester, LightRays(signal: signal), size);
        await tester.pump(const Duration(milliseconds: 300));
        expect(isRight(await tone(tester)), isTrue, reason: 'at once');
        // Drawing the page again is no new reason.
        await tester.pump(const Duration(milliseconds: 1500));
        await show(tester, LightRays(signal: signal), size);
        await tester.pump(const Duration(milliseconds: 1000));
        expect(isRight(await tone(tester)), isTrue, reason: 'after 2.8 s');
        await tester.pump(const Duration(milliseconds: 1500));
        expect(isPlain(await tone(tester)), isTrue, reason: 'after 4.3 s');
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a wave of light runs down the shafts', (tester) async {
    const size = Size(390, 844);
    await show(tester, const LightRays(), size);
    await tester.pump(const Duration(seconds: 3));
    int light(ByteData data, int y) => [
      for (var x = 100; x < 290; x += 10)
        (at(data, size, x, y).g * 255).round(),
    ].fold(0, (a, b) => a + b);
    await show(
      tester,
      LightRays(signal: LightSignal(RayTone.income, DateTime.now())),
      size,
    );
    await tester.pump(const Duration(milliseconds: 600));
    final early = await pixels(tester);
    await tester.pump(const Duration(milliseconds: 700));
    final late = await pixels(tester);
    // It has left the top and arrived further down.
    expect(
      light(early, 250) / light(late, 250),
      greaterThan(light(early, 600) / light(late, 600)),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a light rests while its page is not seen', (tester) async {
    const size = Size(390, 844);
    Widget page({required bool isSeen}) =>
        TickerMode(enabled: isSeen, child: const LightRays());
    Future<List<int>> after(int seconds) async {
      await tester.pump(Duration(seconds: seconds));
      return (await pixels(tester)).buffer.asUint8List();
    }

    await show(tester, page(isSeen: true), size);
    expect(await after(3), isNot(await after(1)));
    await show(tester, page(isSeen: false), size);
    expect(await after(1), await after(5));
    // Nothing is left that wakes the device up.
    await tester.pumpWidget(const SizedBox());
  });
}
