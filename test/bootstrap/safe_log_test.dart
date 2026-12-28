import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/bootstrap/safe_log.dart';
import 'package:paisabook/data/local/local_store_exception.dart';

void main() {
  test('writes only fixed names and numbers, never an error message', () {
    const secret = 'uid-123 rent 45000 note@example.com';
    final lines = <String>[];
    final log = SafeLog(lines.add);
    final errors = <Object>[
      Exception(secret),
      StateError(secret),
      const FileSystemException(secret, secret),
      TimeoutException(secret),
      FirebaseException(
        plugin: secret,
        code: 'permission-denied',
        message: secret,
      ),
      FirebaseException(plugin: 'cloud_firestore', code: secret),
      const LocalStoreException(LocalStoreProblem.keyMissing),
    ];
    for (final error in errors) {
      log.record(
        LogEvent.localStoreFailed,
        error: error,
        count: 3,
        elapsed: const Duration(milliseconds: 12),
      );
    }
    expect(lines, hasLength(errors.length));
    for (final line in lines) {
      expect(
        line,
        matches(RegExp(r'^localStoreFailed error=[a-zA-Z]+ count=3 ms=12$')),
      );
    }
    expect(lines[4], contains('error=permission'));
    expect(lines[5], contains('error=unknown'));
  });
}
