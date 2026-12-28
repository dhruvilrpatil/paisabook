import 'dart:math';

import 'package:meta/meta.dart';

import 'book_picture.dart';

enum BookKind { personal, group }

enum MemberRole { admin, editor, viewer }

/// A ledger as the current user sees it.
@immutable
class Book {
  const Book({
    required this.id,
    required this.name,
    required this.kind,
    required this.ownerUid,
    required this.role,
    required this.archived,
    this.picture,
    this.withPlace = true,
  });

  final String id;
  final String name;
  final BookKind kind;
  final String ownerUid;
  final MemberRole role;
  final bool archived;

  /// Null for the rosette made from the ID.
  final BookPicture? picture;

  /// Whether new entries made on this device get the place where they are made.
  final bool withPlace;

  bool get isOwner => role == MemberRole.admin;

  /// Only the owner of an open group may change members or invitations.
  bool get canManageMembers => isOwner && kind == BookKind.group && !archived;
}

@immutable
class Member {
  const Member({required this.uid, required this.role, required this.active});

  final String uid;
  final MemberRole role;
  final bool active;
}

/// A book that is about to be created. The ID is chosen once, before the first
/// attempt, so trying again can never create a second book.
@immutable
class BookDraft {
  const BookDraft({required this.id, required this.name, required this.kind});

  final String id;
  final String name;
  final BookKind kind;
}

final _idPattern = RegExp(r'^[0-9a-f]{32}$');

bool isLedgerId(String value) => _idPattern.hasMatch(value);

/// 128 random bits as lowercase hexadecimal.
String newRandomId([Random? random]) {
  final source = random ?? Random.secure();
  return List.generate(
    16,
    (_) => source.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

const int maxBookNameLength = 80;

/// Returns the name to store, or null if it cannot be used.
String? normalizeBookName(String input) {
  final name = input.trim();
  return name.isEmpty || name.length > maxBookNameLength ? null : name;
}
