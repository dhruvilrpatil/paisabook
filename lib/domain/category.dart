import 'package:meta/meta.dart';

import 'entry_event.dart' show maxCategoryLength;

/// What is known about a category besides its name. Entries only store the name;
/// everything else here belongs to the account of one person, and nobody else sees it.
@immutable
class Category {
  const Category(
    this.name, {
    required this.tone,
    this.upper,
    this.sign,
    this.limitMinor,
    this.hidden = false,
  });

  /// What entries store. One that was added inside another starts with the name of
  /// that, as in `Food › Dinner`, so everyone sees where it belongs.
  final String name;

  /// Which colour it has. No two categories of a book share one.
  final int tone;

  /// The category it belongs to, or null.
  final String? upper;

  /// The name of its picture. An empty one means the first letter, and null the
  /// picture that is called like the category, if there is one.
  final String? sign;

  /// The most to spend in a month, in paise.
  final int? limitMinor;

  /// Removed from the lists. Entries that use it keep it, with its colour.
  final bool hidden;

  /// Stands between the names. No keyboard has it, so nobody types it by accident.
  static const join = ' › ';

  static String inside(String upper, String label) => '$upper$join$label';

  /// `Food` for `Food › Dinner`, and null for a plain name.
  static String? upperIn(String name) {
    final at = name.indexOf(join);
    return at <= 0 ? null : name.substring(0, at);
  }

  /// `Dinner` for `Food › Dinner`.
  static String labelOf(String name) => upperIn(name) == null
      ? name
      : name.substring(name.indexOf(join) + join.length);

  String get label => labelOf(name);

  Category get removed => Category(
    name,
    tone: tone,
    upper: upper,
    sign: sign,
    limitMinor: limitMinor,
    hidden: true,
  );

  Category withTone(int tone) => Category(
    name,
    tone: tone,
    upper: upper,
    sign: sign,
    limitMinor: limitMinor,
    hidden: hidden,
  );

  /// Upper and lower case and spaces around it make no difference.
  static String keyOf(String name) => name.trim().toLowerCase();

  String get key => keyOf(name);

  bool get isValid =>
      name.isNotEmpty &&
      name == name.trim() &&
      label.trim().isNotEmpty &&
      name.length <= maxCategoryLength &&
      tone >= 0 &&
      (limitMinor ?? 1) > 0;

  @override
  bool operator ==(Object other) =>
      other is Category &&
      other.name == name &&
      other.tone == tone &&
      other.upper == upper &&
      other.sign == sign &&
      other.limitMinor == limitMinor &&
      other.hidden == hidden;

  @override
  int get hashCode => Object.hash(name, tone, upper, sign, limitMinor, hidden);

  @override
  String toString() =>
      'Category($name, tone: $tone, upper: $upper, sign: $sign, '
      'limit: $limitMinor${hidden ? ', hidden' : ''})';
}

/// For whoever does not want to choose. Every entry has to have a category.
const otherCategory = 'Other';

/// Always there. Their order gives each its colour, so new ones go to the end.
final List<Category> builtInCategories = [
  for (final (i, (name, upper)) in const [
    ('Bills', null),
    ('Cable TV', 'Bills'),
    ('Cell phone', 'Bills'),
    ('Electricity', 'Bills'),
    ('Heating', 'Bills'),
    ('Internet', 'Bills'),
    ('Water', 'Bills'),
    ('Charity', null),
    ('Clothing', null),
    ('Credit card', null),
    ('Education', null),
    ('Entertainment', null),
    ('Food', null),
    ('Fuel', 'Transport'),
    ('Gifts', null),
    ('Groceries', null),
    ('Health', null),
    ('Home repair', null),
    ('Insurance', null),
    ('Kids', null),
    ('Personal care', null),
    ('Pets', null),
    ('Rent', null),
    ('Salary', null),
    ('Sales', null),
    ('Shopping', null),
    ('Subscriptions', null),
    ('Taxi', 'Transport'),
    ('Transport', null),
    ('Travel', null),
    (otherCategory, null),
  ].indexed)
    Category(name, tone: i, upper: upper, sign: name.toLowerCase()),
];

final _builtInKeys = {for (final each in builtInCategories) each.key};

/// All categories of one book: the built-in ones, those added on this device, and
/// any other name its entries use.
@immutable
class BookCategories {
  const BookCategories._(this._byKey, this._used, this._rank);

  static final builtIn = BookCategories.of();

  final Map<String, Category> _byKey;

  /// The keys of all that entries use, and of those they stand inside.
  final Set<String> _used;

  /// Where each key stands among those that somebody arranged.
  final Map<String, int> _rank;

  /// [used] lists the names in the entries, oldest first. A new name then never
  /// changes the colour of an earlier one. [order] lists keys as somebody arranged them.
  factory BookCategories.of({
    Iterable<Category> saved = const [],
    Iterable<String> used = const [],
    Iterable<String> order = const [],
  }) {
    final byKey = {
      for (final each in builtInCategories) each.key: each,
      for (final each in saved) each.key: each,
    };
    final taken = {for (final each in byKey.values) each.tone};
    final met = <String>{};
    var next = builtInCategories.length;
    void meet(String name) {
      final key = Category.keyOf(name);
      if (key.isEmpty || !met.add(key)) return;
      // This device may never have heard of the upper one.
      final upper = Category.upperIn(name.trim());
      if (upper != null) meet(upper);
      if (byKey.containsKey(key)) return;
      while (!taken.add(next)) {
        next++;
      }
      byKey[key] = Category(name.trim(), tone: next, upper: upper);
    }

    used.forEach(meet);
    return BookCategories._(byKey, met, _ranked(order));
  }

  static Map<String, int> _ranked(Iterable<String> order) => {
    for (final (i, key) in order.indexed) key: i,
  };

  /// The same ones, arranged as [order] says.
  BookCategories arranged(Iterable<String> order) =>
      BookCategories._(_byKey, _used, _ranked(order));

  /// The keys of all that can be seen, from top to bottom.
  List<String> get order => [
    for (final top in tops) ...[
      top.key,
      for (final each in below(top)) each.key,
    ],
  ];

  /// What [order] is after the one at [from] among [group] was moved to [to]. The group
  /// is either [tops], or all below one of them.
  List<String> orderAfter(List<Category> group, int from, int to) {
    final moved = [for (final each in group) each.key];
    moved.insert(to, moved.removeAt(from));
    final isInside = upperOf(group.first) != null;
    return [
      for (final key
          in isInside ? [for (final top in tops) top.key] : moved) ...[
        key,
        if (isInside && key == upperOf(group.first)!.key)
          ...moved
        else
          for (final each in below(_byKey[key]!)) each.key,
      ],
    ];
  }

  Category? operator [](String name) => _byKey[Category.keyOf(name)];

  /// The one way a category is written in charts and suggestions, however it was
  /// typed in an entry.
  String nameOf(String name) => this[name]?.name ?? name.trim();

  static bool isBuiltIn(String name) =>
      _builtInKeys.contains(Category.keyOf(name));

  /// Whether it has to be remembered after it was removed, because it would come
  /// back by itself.
  bool outlivesRemoval(Category category) =>
      isBuiltIn(category.name) || _used.contains(category.key);

  /// The one called [label] inside [upper], or at the top. Also when it was
  /// removed.
  Category? find(String label, {String? upper}) => upper == null
      ? this[label]
      : _byKey.values
            .where(
              (each) =>
                  Category.keyOf(each.upper ?? '') == Category.keyOf(upper) &&
                  Category.keyOf(each.label) == Category.keyOf(label),
            )
            .firstOrNull;

  /// What someone means who types a name. “Dinner” is enough for `Food › Dinner`,
  /// as long as there is only one.
  String resolve(String typed) {
    final name = typed.trim();
    if (this[name] != null) return name;
    final same = _byKey.values.where(
      (each) =>
          !each.hidden && Category.keyOf(each.label) == Category.keyOf(name),
    );
    return same.length == 1 ? same.single.name : name;
  }

  /// A colour that no category has yet.
  int get freeTone {
    final taken = {for (final each in _byKey.values) each.tone};
    var tone = builtInCategories.length;
    while (taken.contains(tone)) {
      tone++;
    }
    return tone;
  }

  /// The category that [category] stands under in lists. There is only one level,
  /// so an upper category that is itself below another one does not count.
  Category? upperOf(Category category) {
    Category? above(Category each) {
      final upper = each.upper == null ? null : this[each.upper!];
      return upper == null || upper.hidden || upper.key == each.key
          ? null
          : upper;
    }

    final upper = above(category);
    return upper == null || above(upper) != null ? null : upper;
  }

  /// The upper category of [name], or itself when it has none.
  String topOf(String name) {
    final known = this[name];
    return known == null ? nameOf(name) : (upperOf(known) ?? known).name;
  }

  Iterable<Category> _inside(Category category) =>
      _byKey.values.where((each) => upperOf(each)?.key == category.key);

  /// The keys of all inside [name], also of removed ones.
  Set<String> keysInside(String name) => switch (this[name]) {
    final known? => {for (final each in _inside(known)) each.key},
    null => const {},
  };

  /// As somebody arranged them, and otherwise in order of the alphabet.
  List<Category> below(Category category) =>
      _sorted(_inside(category).where((each) => !each.hidden));

  /// Those that stand under no other, in the same order.
  List<Category> get tops => _sorted(
    _byKey.values.where((each) => !each.hidden && upperOf(each) == null),
  );

  /// One that was added later comes after all that were arranged.
  List<Category> _sorted(Iterable<Category> some) =>
      some.toList()..sort((a, b) {
        final last = _rank.length;
        final byRank = (_rank[a.key] ?? last).compareTo(_rank[b.key] ?? last);
        return byRank != 0 ? byRank : a.key.compareTo(b.key);
      });

  /// What was spent on [category] and everything below it.
  BigInt spentOn(Category category, Map<String, BigInt> spentByKey) =>
      [category, ..._inside(category)].fold(
        BigInt.zero,
        (sum, each) => sum + (spentByKey[each.key] ?? BigInt.zero),
      );

  @override
  bool operator ==(Object other) =>
      other is BookCategories &&
      other._byKey.length == _byKey.length &&
      other._used.length == _used.length &&
      other._used.containsAll(_used) &&
      other._rank.length == _rank.length &&
      _rank.entries.every((each) => other._rank[each.key] == each.value) &&
      other._byKey.entries.every((each) => _byKey[each.key] == each.value);

  @override
  int get hashCode => Object.hashAllUnordered(_byKey.values);
}
