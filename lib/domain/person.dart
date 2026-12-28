import 'package:meta/meta.dart';

/// The pictures that come with the app. Their names are kept on the server, so they must
/// never change. An app that does not know one yet shows the rosette.
enum Avatar {
  party('Party hat'),
  glasses('Glasses'),
  beard('Cap and beard'),
  fringe('Short fringe'),
  curls('Side curls'),
  oops('404'),
  cap('Cap, eyes shut'),
  bloom('Big hair'),
  mushroom('Mushroom hat'),
  waves('Wavy hair');

  const Avatar(this.label);

  final String label;

  String get asset => 'assets/avatars/$name.png';

  static Avatar? from(Object? name) => Avatar.values.asNameMap()[name];
}

/// How somebody appears to the other members of a shared book.
@immutable
class Person {
  const Person({required this.name, this.avatar});

  final String name;

  /// Null for the rosette made from their ID.
  final Avatar? avatar;

  @override
  bool operator ==(Object other) =>
      other is Person && other.name == name && other.avatar == avatar;

  @override
  int get hashCode => Object.hash(name, avatar);

  // Keeps names and email addresses out of logs.
  @override
  String toString() => 'Person';
}

const maxPersonNameLength = 80;

final _unseen = RegExp(
  r'[\u0000-\u001F\u007F-\u009F\u200B\u200E\u200F\u2028-\u202E\u2060-\u2069\uFEFF]',
);

/// The name to store, or null if it cannot be used. Letters that nobody can see are left
/// out, because two names could look the same otherwise. Two of them stay, because Indian
/// scripts and some emoji need them between letters.
String? normalizePersonName(String input) {
  final name = input
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(_unseen, '')
      .trim();
  final isSeen = name
      .replaceAll(RegExp(r'[\u200C\u200D]'), '')
      .trim()
      .isNotEmpty;
  return isSeen && name.length <= maxPersonNameLength ? name : null;
}

/// The short form of an ID, which nobody can choose.
String shortMemberId(String uid) => uid.length <= 6 ? uid : uid.substring(0, 6);

/// What a member is called in a book. Two with the same name are told apart by their IDs.
String memberName(String uid, Map<String, Person> people) {
  final name = people[uid]?.name;
  if (name == null) return 'Member ${shortMemberId(uid)}';
  final isDouble = people.entries.any(
    (each) =>
        each.key != uid && each.value.name.toLowerCase() == name.toLowerCase(),
  );
  return isDouble ? '$name (${shortMemberId(uid)})' : name;
}
