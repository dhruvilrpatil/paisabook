import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/domain/category.dart';
import 'package:paisabook/ui/theme.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

/// How different two colours look, as a hundredth of the way from black to white.
/// Measured in OKLab, which is made for this.
double _difference(Color a, Color b) {
  List<double> lab(Color color) {
    double linear(double c) =>
        c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4).toDouble();
    final (r, g, b) = (linear(color.r), linear(color.g), linear(color.b));
    double root(double x) => pow(x, 1 / 3).toDouble();
    final l = root(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    final m = root(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    final s = root(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    return [
      0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
      1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
      0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
    ];
  }

  final (x, y) = (lab(a), lab(b));
  return 100 *
      sqrt(
        [for (var i = 0; i < 3; i++) pow(x[i] - y[i], 2)]
            .fold<double>(0, (sum, part) => sum + part),
      );
}

void main() {
  const readable = 4.5;
  const visible = 3.0;

  for (final (name, c) in [
    ('dark', PaisaColors.dark),
    ('light', PaisaColors.light),
  ]) {
    test('$name: all text can be read, and all signs can be seen', () {
      void check(String what, Color ink, List<Color> grounds, double least) {
        for (final ground in grounds) {
          expect(
            _contrast(ink, ground),
            greaterThanOrEqualTo(least),
            reason: '$what on $ground',
          );
        }
      }

      final surfaces = [c.page, c.card, c.raised, c.sunken];
      check('ink', c.ink, [
        ...surfaces,
        c.waitingSoft,
        c.attentionSoft,
        c.expenseSoft,
        c.brandSoft,
      ], readable);
      check('muted', c.muted, surfaces, readable);
      // Words that can be pressed.
      check('brand', c.brand, [
        ...surfaces,
        c.brandSoft,
        c.waitingSoft,
        c.attentionSoft,
      ], readable);
      check('expense', c.expense, surfaces, readable);
      check('income', c.income, surfaces, readable);
      check('waiting', c.waiting, [...surfaces, c.waitingSoft], readable);
      check('attention', c.attention, [...surfaces, c.attentionSoft], readable);
      check('on a filled button', c.onFill, [
        c.fill,
        c.expenseFill,
        c.incomeFill,
      ], readable);
      check('on soft blue', c.onBrandSoft, [c.brandSoft], readable);
      check('on the month bar', c.onBar, [c.bar], readable);
      // The button that deletes, while it fills up.
      check('page', c.page, [c.attention], readable);
      check('outline', c.outline, [c.page, c.card], visible);
      for (final ink in c.inks) {
        check('seal', ink, [c.raised], visible);
      }
      expect(c.tones.toSet(), hasLength(73));
      expect(c.tones.length, greaterThan(builtInCategories.length));
      for (final tone in c.tones) {
        final badge = Color.alphaBlend(tone.withValues(alpha: 0.16), c.card);
        check('category', tone, [c.page, c.card, badge], visible);
      }
    });
  }

  test('categories can be told apart by their colour', () {
    for (final c in [PaisaColors.dark, PaisaColors.light]) {
      double nearest(int from, int to) => [
        for (var i = from; i < to; i++)
          for (var k = from; k < i; k++) _difference(c.tones[i], c.tones[k]),
      ].reduce(min);
      final builtIn = builtInCategories.length;
      expect(nearest(0, builtIn), greaterThan(7));
      // Those someone adds are seen beside each other.
      expect(nearest(builtIn, builtIn + 4), greaterThan(11));
      expect(nearest(builtIn, builtIn + 10), greaterThan(8));
      expect(nearest(0, builtIn + 10), greaterThan(4.5));
      expect(nearest(0, c.tones.length), greaterThan(3.5));
    }
  });

  test('words on the aurora can be read, wherever its light is', () {
    const c = PaisaColors.head;
    void check(List<Color> inks, Color ground, double least) {
      for (final ink in inks) {
        expect(
          _contrast(ink, ground),
          greaterThanOrEqualTo(least),
          reason: '$ink on $ground',
        );
      }
    }

    final words = [c.ink, c.muted, c.brand];
    final amounts = [c.income, c.expense, c.waiting, c.attention];
    final marks = [...c.tones, HeadMarks.income, HeadMarks.expense];
    for (final light in [HeadColors.night, ...HeadColors.lights]) {
      final below = Color.lerp(HeadColors.night, light, HeadColors.belowBar)!;
      check(words, light, readable);
      check([...words, ...amounts], below, readable);
      check(marks, below, visible);
      for (final ground in [c.raised, c.sunken]) {
        check(
          [...words, ...amounts],
          Color.alphaBlend(ground, light),
          readable,
        );
      }
      // Days of the calendar, as strong as they can be.
      for (final day in [HeadMarks.income, HeadMarks.expense]) {
        check(
          [c.ink],
          Color.alphaBlend(day.withValues(alpha: 0.43), below),
          readable,
        );
      }
    }
    check([c.onFill], c.fill, readable);
  });
}
