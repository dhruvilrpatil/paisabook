import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Identifies one account's private storage within one Firebase project.
@immutable
class AccountNamespace {
  AccountNamespace({
    required this.projectId,
    required this.uid,
    this.databaseId = '(default)',
  }) {
    if (projectId.isEmpty || uid.isEmpty || databaseId.isEmpty) {
      throw ArgumentError('An account namespace needs a project and a user');
    }
  }

  final String projectId;
  final String databaseId;
  final String uid;

  /// Folder and key name. Hashed so a user ID never appears in a file path;
  /// JSON-encoded first so different parts can never join into the same text.
  late final String id = sha256
      .convert(utf8.encode(jsonEncode([projectId, databaseId, uid])))
      .toString();

  @override
  bool operator ==(Object other) => other is AccountNamespace && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'AccountNamespace';
}
