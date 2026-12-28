import 'dart:convert';

import 'package:meta/meta.dart';

import 'category.dart';

/// What somebody arranged for themselves in a book: the categories they added or changed, and
/// the order of all. It belongs to their account and not to the book, so nobody else sees it.
///
/// Two are equal when they arrange the same, whichever [saves] led to them.
@immutable
class BookSettings {
  BookSettings({
    Iterable<Category> categories = const [],
    Iterable<String> order = const [],
    Iterable<String> saves = const [],
  }) : categories = Map.unmodifiable({
         for (final each in categories) each.key: each,
       }),
       order = List.unmodifiable(order),
       saves = List.unmodifiable(saves);

  static final none = BookSettings();

  /// By their keys.
  final Map<String, Category> categories;

  /// The keys as somebody arranged them, or nothing.
  final List<String> order;

  /// The names of the last saves on the server that led here, the newest first. By them a device
  /// can tell that what it sent arrived, also when the answer to it got lost. None stands for
  /// nothing that was ever there.
  final List<String> saves;

  static const _version = 1;
  static const _remembered = 20;

  /// What the server and the database of this device keep.
  late final String text = jsonEncode({
    'v': _version,
    'saves': saves,
    ..._content,
  });

  late final Map<String, Object> _content = {
    'categories': [
      for (final key in categories.keys.toList()..sort())
        _encode(categories[key]!),
    ],
    'order': order,
  };

  static Map<String, Object> _encode(Category each) => {
    'name': each.name,
    'tone': each.tone,
    'upper': ?each.upper,
    'sign': ?each.sign,
    'limit_minor': ?each.limitMinor,
    if (each.hidden) 'hidden': true,
  };

  /// Null when a newer app wrote it, or something else did. This one must not change it then.
  static BookSettings? tryParse(String text) {
    final Object? data;
    try {
      data = jsonDecode(text);
    } on FormatException {
      return null;
    }
    if (data is! Map<String, dynamic> || data['v'] != _version) return null;
    final (categories, order) = (data['categories'], data['order']);
    final saves = data['saves'];
    return BookSettings(
      saves: [
        if (saves is List<dynamic>)
          for (final name in saves)
            if (name is String) name,
      ],
      categories: [
        if (categories is List<dynamic>)
          for (final each in categories) ?_decode(each),
      ],
      order: [
        if (order is List<dynamic>)
          for (final key in order)
            if (key is String) key,
      ],
    );
  }

  static Category? _decode(Object? data) {
    if (data is! Map<String, dynamic>) return null;
    final (name, tone) = (data['name'], data['tone']);
    if (name is! String || tone is! int) return null;
    final category = Category(
      name,
      tone: tone,
      upper: switch (data['upper']) {
        final String upper => upper,
        _ => null,
      },
      sign: switch (data['sign']) {
        final String sign => sign,
        _ => null,
      },
      limitMinor: switch (data['limit_minor']) {
        final int limit => limit,
        _ => null,
      },
      hidden: data['hidden'] == true,
    );
    return category.isValid ? category : null;
  }

  /// Brings together what this device has ([mine]) and what the server has ([theirs]). Both
  /// may have changed since they were last the same ([base]). Whatever was changed here counts,
  /// and for all else what the server says.
  static BookSettings merge({
    required BookSettings base,
    required BookSettings mine,
    required BookSettings theirs,
  }) {
    Category? chosen(String key) =>
        _isUntouched(mine.categories[key], base.categories[key])
        ? theirs.categories[key]
        : mine.categories[key];
    return BookSettings(
      categories: _withOwnTones([
        for (final key in {...theirs.categories.keys, ...mine.categories.keys})
          ?chosen(key),
      ]),
      order: _isSame(mine.order, base.order) ? theirs.order : mine.order,
    );
  }

  /// What a device and the server had in common last, when the server has this now. [known] is
  /// what it had when they last compared, followed by what the device sent since.
  BookSettings commonWith(List<BookSettings> known) {
    // With nothing there, for the first time or because it was lost, all of it is news.
    if (saves.isEmpty) return none;
    return known.reversed.firstWhere(
      (each) => saves.contains(each.saves.firstOrNull),
      orElse: () => known.firstOrNull ?? none,
    );
  }

  /// Whether the server had this before it had [other].
  bool isBefore(BookSettings other) => saves.isEmpty
      ? other.saves.isNotEmpty
      : other.saves.skip(1).contains(saves.first);

  /// The same arrangement as a save with this [name], in place of what the server has now.
  BookSettings savedOver(BookSettings theirs, {required String name}) =>
      BookSettings(
        categories: categories.values,
        order: order,
        saves: [name, ...theirs.saves.take(_remembered - 1)],
      );

  /// A colour is given out by [_withOwnTones] and not by somebody, so it is not a change.
  static bool _isUntouched(Category? mine, Category? base) =>
      mine == null || base == null
      ? mine == base
      : mine.withTone(base.tone) == base;

  /// No two categories share a colour, also when two devices each added one while they did not
  /// know of each other. Every device comes to the same result.
  static List<Category> _withOwnTones(List<Category> some) {
    final taken = {for (final each in builtInCategories) each.tone};
    final result = <Category>[];
    final later = <Category>[];
    for (final each in some..sort((a, b) => a.key.compareTo(b.key))) {
      BookCategories.isBuiltIn(each.name) || taken.add(each.tone)
          ? result.add(each)
          : later.add(each);
    }
    var tone = builtInCategories.length;
    for (final each in later) {
      while (!taken.add(tone)) {
        tone++;
      }
      result.add(each.withTone(tone));
    }
    return result;
  }

  static bool _isSame(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (final (i, key) in a.indexed) {
      if (key != b[i]) return false;
    }
    return true;
  }

  late final String _compared = jsonEncode(_content);

  @override
  bool operator ==(Object other) =>
      other is BookSettings && other._compared == _compared;

  @override
  int get hashCode => _compared.hashCode;

  // Keeps what somebody spends their money on out of logs.
  @override
  String toString() => 'BookSettings';
}
