import 'dart:io';

import 'package:flutter/services.dart';

import 'local_store_exception.dart';

abstract interface class StoreProtection {
  Future<void> protect(Directory directory);
}

/// Keeps ledger folders out of device backups.
///
/// Android does this in its manifest. iOS needs a call per folder, which also
/// applies file protection. See `ios/Runner/AppDelegate.swift`.
class PlatformStoreProtection implements StoreProtection {
  const PlatformStoreProtection();

  static const _channel = MethodChannel('app.paisabook/store_protection');

  @override
  Future<void> protect(Directory directory) async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<void>('protect', directory.path);
    } on Object {
      throw const LocalStoreException(LocalStoreProblem.protectionFailed);
    }
  }
}
