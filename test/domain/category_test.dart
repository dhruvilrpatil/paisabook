import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/category.dart';

void main() {
  final first = builtInCategories.length;

  test('every category has a colour of its own', () {
    final all = BookCategories.of(
      saved: [
        Category('Petrol', tone: first + 1),
        const Category('Rent', tone: 22),
      ],
      used: ['Priya', 'food', ' PETROL ', 'Tea', 'priya', ' '],
    );
    final everyone = [
      for (final top in all.tops) ...[top, ...all.below(top)],
    ];
    expect(everyone, hasLength(builtInCategories.length + 3));
    expect({for (final each in everyone) each.tone}, hasLength(first + 3));
    expect(all['priya']!.tone, first);
    expect(all['Tea']!.tone, first + 2);
    expect(all.freeTone, first + 3);
    expect(all['Food'], all[' fOOD ']);
    expect(all['unknown'], isNull);
    expect(all.nameOf(' FOOD'), 'Food');
    expect(all.nameOf('petrol '), 'Petrol');
    expect(all.nameOf(' unknown '), 'unknown');
  });

  test('a new name never changes the colour of an earlier one', () {
    final names = [for (var i = 0; i < 30; i++) 'Own $i'];
    for (var count = 1; count < names.length; count++) {
      final before = BookCategories.of(used: names.take(count));
      final after = BookCategories.of(used: names.take(count + 1));
      for (final name in names.take(count)) {
        expect(after[name], before[name]);
      }
    }
  });

  test('there is one level, whatever is stored', () {
    final all = BookCategories.of(
      saved: const [
        Category('A', tone: 40, upper: 'A'),
        Category('B', tone: 41, upper: 'Taxi'),
        Category('C', tone: 42, upper: 'gone'),
        Category('D', tone: 43, upper: 'bills'),
        // In a circle.
        Category('E', tone: 44, upper: 'F'),
        Category('F', tone: 45, upper: 'E'),
      ],
    );
    final tops = [for (final each in all.tops) each.name];
    expect(tops, containsAll(['A', 'B', 'C', 'E', 'F']));
    expect(all.below(all['Bills']!).map((each) => each.name), contains('D'));
    // Nobody is lost, and nobody is there twice.
    final shown = [
      for (final top in all.tops) ...[top, ...all.below(top)],
    ];
    expect(shown, hasLength(builtInCategories.length + 6));
    expect(shown.toSet(), hasLength(shown.length));
  });

  test('one that was added inside another belongs there for everyone', () {
    // Nothing is known here but what the entries say.
    final all = BookCategories.of(
      used: ['Food › Dinner', 'food › lunch', 'Car › Petrol', 'Snack'],
    );
    List<String> inside(String name) => [
      for (final each in all.below(all[name]!)) each.label,
    ];
    expect(inside('Food'), ['Dinner', 'lunch']);
    expect(inside('Car'), ['Petrol']);
    expect(all.topOf('FOOD › dinner'), 'Food');
    expect(all.topOf('Car › Petrol'), 'Car');
    expect(all.topOf('Water'), 'Bills');
    expect(all.topOf('Snack'), 'Snack');
    expect(all.keysInside('car'), {'car › petrol'});
    final everyone = [
      for (final top in all.tops) ...[top, ...all.below(top)],
    ];
    expect(everyone, hasLength(first + 5));
    expect({for (final each in everyone) each.tone}, hasLength(first + 5));
    // The short name is enough, unless it means something of its own.
    expect(all.resolve(' DINNER '), 'Food › Dinner');
    expect(all.resolve('petrol'), 'Car › Petrol');
    expect(all.resolve('snack'), 'snack');
    expect(all.resolve('New one '), 'New one');
    final two = BookCategories.of(used: ['Food › Tea', 'Travel › Tea']);
    expect(two.resolve('tea'), 'tea');
  });

  test('a removed category leaves the lists, but not the entries', () {
    final before = BookCategories.of(
      saved: const [Category('Food › Snack', tone: 60, upper: 'Food')],
      used: ['Food › Dinner'],
    );
    final food = before['Food']!;
    final dinner = before['Food › Dinner']!;
    // What nobody uses can be forgotten.
    expect(before.outlivesRemoval(before['Food › Snack']!), isFalse);
    expect(before.outlivesRemoval(dinner), isTrue);
    expect(before.outlivesRemoval(food), isTrue);

    final after = BookCategories.of(
      saved: [dinner.removed],
      used: ['Food › Dinner'],
    );
    expect(after.below(food), isEmpty);
    expect(after['Food › Dinner']!.tone, dinner.tone);
    expect(after.topOf('Food › Dinner'), 'Food');
    expect(
      after.spentOn(food, {'food › dinner': BigInt.from(7)}),
      BigInt.from(7),
    );
    expect(after.find('dinner', upper: 'food')!.hidden, isTrue);
    expect(after.resolve('dinner'), 'dinner');

    // Without the upper one, the rest says itself where it was.
    final alone = BookCategories.of(
      saved: [food.removed],
      used: ['Food › Dinner'],
    );
    final tops = [for (final each in alone.tops) each.name];
    expect(tops, contains('Food › Dinner'));
    expect(tops, isNot(contains('Food')));
  });

  test('the upper one is found again when it is only used by its name', () {
    final all = BookCategories.of(used: ['Car › Petrol']);
    // It would come back with the next look at the entries.
    expect(all.outlivesRemoval(all['Car']!), isTrue);
  });

  test('spending below a category counts for it', () {
    final all = BookCategories.builtIn;
    final spent = {
      'bills': BigInt.from(100),
      'water': BigInt.from(20),
      'internet': BigInt.from(3),
      'food': BigInt.from(5000),
    };
    expect(all.spentOn(all['Bills']!, spent), BigInt.from(123));
    expect(all.spentOn(all['Water']!, spent), BigInt.from(20));
    expect(all.spentOn(all['Pets']!, spent), BigInt.zero);
  });

  test('whoever skips the choice gets a category that exists', () {
    expect(BookCategories.builtIn[otherCategory], isNotNull);
    expect(BookCategories.isBuiltIn(otherCategory), isTrue);
  });

  test('only sensible categories are stored', () {
    expect(const Category('Tea', tone: 30).isValid, isTrue);
    expect(const Category('', tone: 30).isValid, isFalse);
    expect(const Category(' Tea', tone: 30).isValid, isFalse);
    expect(Category('x' * 61, tone: 30).isValid, isFalse);
    expect(const Category('Tea', tone: 30, limitMinor: 0).isValid, isFalse);
    expect(const Category('Food ›', tone: 30).label, 'Food ›');
    expect(const Category('Food › Tea', tone: 30).label, 'Tea');
    expect(Category.upperIn('Food › Tea › Green'), 'Food');
  });

  test('categories stay as somebody arranged them', () {
    final all = BookCategories.of();
    List<String> names(List<Category> some) => [for (final c in some) c.name];
    expect(names(all.tops).take(3), ['Bills', 'Charity', 'Clothing']);
    final once = all.arranged(all.orderAfter(all.tops, 0, 2));
    expect(names(once.tops).take(3), ['Charity', 'Clothing', 'Bills']);
    final bills = once['Bills']!;
    final twice = once.arranged(once.orderAfter(once.below(bills), 5, 0));
    expect(names(twice.below(bills)).take(2), ['Water', 'Cable TV']);
    expect(names(twice.tops), names(once.tops), reason: 'the others stay');
    expect(twice.order.toSet(), {for (final c in builtInCategories) c.key});
    expect(twice['Food']!.tone, all['Food']!.tone);
    expect(twice == once, isFalse);
    // One that is added later comes after them.
    final later = BookCategories.of(
      saved: const [Category('Apples', tone: 99)],
      order: twice.order,
    );
    expect(later.tops.last.name, 'Apples');
  });
}
