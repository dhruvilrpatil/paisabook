import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/book_settings.dart';
import 'package:paisabook/domain/category.dart';

void main() {
  const petrol = Category('Petrol', tone: 40, sign: 'fuel', limitMinor: 500000);
  const dinner = Category('Food › Dinner', tone: 41, upper: 'Food');
  const tea = Category('चाय ☕', tone: 42, sign: '');
  final hidden = builtInCategories.first.removed;

  BookSettings settings(
    List<Category> categories, [
    List<String> order = const [],
  ]) => BookSettings(categories: categories, order: order);

  test('what is written is read the same, in one way only', () {
    final some = settings([petrol, dinner, tea, hidden], ['food', 'petrol']);
    final read = BookSettings.tryParse(some.text)!;
    expect(read, some);
    expect(read.categories.values.toSet(), {petrol, dinner, tea, hidden});
    expect(read.order, ['food', 'petrol']);
    // The order in which they were added makes no difference.
    expect(settings([tea, hidden, dinner, petrol], ['food', 'petrol']), some);
    expect(settings([petrol], ['food', 'petrol']), isNot(some));
    expect(BookSettings.tryParse(BookSettings.none.text), BookSettings.none);
    expect('$some', 'BookSettings', reason: 'nothing of it in a log');
  });

  test('what a newer app wrote is not understood, and so not changed', () {
    for (final text in [
      '',
      'x',
      '[]',
      '7',
      '{}',
      '{"v":2,"categories":[],"order":[]}',
    ]) {
      expect(BookSettings.tryParse(text), isNull, reason: text);
    }
  });

  test('a category that cannot be right is left out', () {
    final read = BookSettings.tryParse(
      jsonEncode({
        'v': 1,
        'categories': [
          {'name': 'Petrol', 'tone': 40},
          {'name': '', 'tone': 41},
          {'name': 'No tone'},
          {'name': 'Tone as text', 'tone': '41'},
          {'name': 'Limit', 'tone': 42, 'limit_minor': 0},
          {'name': 'x' * 61, 'tone': 43},
          7,
          null,
        ],
        'order': ['food', 7, null],
      }),
    )!;
    expect(read.categories.keys, ['petrol']);
    expect(read.order, ['food']);
  });

  test('a save remembers the last ones before it', () {
    var some = BookSettings.none;
    for (var i = 1; i <= 30; i++) {
      some = settings([petrol]).savedOver(some, name: '$i');
    }
    expect(some, settings([petrol]), reason: 'the arrangement is the same');
    final read = BookSettings.tryParse(some.text)!;
    expect(read.saves, [for (var i = 30; i > 10; i--) '$i']);
  });

  test('what the server had earlier is known by the names of the saves', () {
    final first = settings([petrol]).savedOver(BookSettings.none, name: 'a');
    final second = settings([tea]).savedOver(first, name: 'b');
    final all = [BookSettings.none, first, second];
    for (final (i, each) in all.indexed) {
      for (final (j, other) in all.indexed) {
        expect(each.isBefore(other), i < j, reason: '$i $j');
      }
    }
  });

  test('a device finds its own save in what came later', () {
    final first = settings([petrol]).savedOver(BookSettings.none, name: 'a');
    final sent = settings([petrol, tea]).savedOver(first, name: 'b');
    final onTop = settings([tea, dinner]).savedOver(sent, name: 'c');
    final instead = settings([petrol, dinner]).savedOver(first, name: 'd');
    expect(onTop.commonWith([first, sent]), same(sent));
    expect(instead.commonWith([first, sent]), same(first));
    expect(sent.commonWith([first]), same(first));
    // New on this device, or gone from the server.
    expect(sent.commonWith([]), BookSettings.none);
    expect(BookSettings.none.commonWith([first, sent]), BookSettings.none);
  });

  group('bringing two devices together', () {
    BookSettings merge(
      BookSettings base,
      BookSettings mine,
      BookSettings theirs,
    ) => BookSettings.merge(base: base, mine: mine, theirs: theirs);

    test('each keeps what only the other one changed', () {
      final base = settings([petrol, tea], ['food', 'petrol']);
      const cheaper = Category('Petrol', tone: 40, sign: 'fuel');
      // Here a limit is gone and one was added. There the order changed and one was removed.
      final mine = settings([cheaper, tea, dinner], ['food', 'petrol']);
      final theirs = settings([petrol], ['petrol', 'food']);
      final merged = merge(base, mine, theirs);
      expect(merged, settings([cheaper, dinner], ['petrol', 'food']));
      // The other device comes to the same.
      expect(merge(base, theirs, mine), merged);
    });

    test('where both changed the same, this device counts', () {
      const mine = Category('Petrol', tone: 40, limitMinor: 100);
      const theirs = Category('Petrol', tone: 40, limitMinor: 200);
      expect(
        merge(
          settings([petrol], ['a']),
          settings([mine], ['b']),
          settings([theirs], ['c']),
        ),
        settings([mine], ['b']),
      );
    });

    test('nothing changed here means what the server says', () {
      final mine = settings([petrol, hidden], ['food']);
      expect(merge(mine, mine, BookSettings.none), BookSettings.none);
      expect(merge(mine, mine, settings([tea])), settings([tea]));
      expect(merge(BookSettings.none, BookSettings.none, mine), mine);
      expect(merge(BookSettings.none, mine, BookSettings.none), mine);
    });

    test('a colour is not a change of somebody', () {
      // This device gave tea another colour, and meanwhile the other one set a limit for it.
      final merged = merge(
        settings([tea]),
        settings([petrol, tea.withTone(43)]),
        settings([const Category('चाय ☕', tone: 42, sign: '', limitMinor: 7)]),
      );
      expect(merged.categories[tea.key]!.limitMinor, 7);
      // And a removal there is one here too.
      expect(
        merge(settings([tea]), settings([tea.withTone(43)]), settings([])),
        BookSettings.none,
      );
    });

    test('two that were added apart never share a colour', () {
      const here = Category('Tuition', tone: 31);
      const there = Category('Milk', tone: 31);
      const built = Category('Food', tone: 12, limitMinor: 900);
      final merged = merge(
        BookSettings.none,
        settings([here, built]),
        settings([there]),
      );
      final other = merge(
        BookSettings.none,
        settings([there]),
        settings([here, built]),
      );
      expect(merged, other, reason: 'or they would go on forever');
      final tones = [for (final each in merged.categories.values) each.tone];
      expect(tones.toSet(), hasLength(3));
      expect(merged.categories['food'], built, reason: 'its colour is fixed');
      expect(merged.categories['milk'], there);
      // And it stays like that.
      expect(merge(merged, merged, merged), merged);
    });
  });
}
