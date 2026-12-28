import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter/foundation.dart';

import '../data/local/local_store_exception.dart';
import 'app_environment.dart';

/// Everything the app may report. There is deliberately no free-text entry.
enum LogEvent {
  startupFailed,
  startupReady,
  localStoreOpened,
  localStoreFailed,
  sessionFailed,
  syncFailed,
  uncaughtError,
}

enum ErrorClass {
  configuration,
  emulatorUnavailable,
  localStore,
  permission,
  authentication,
  quota,
  network,
  timeout,
  storage,
  unknown,
}

/// Maps an error to a class without reading its message, which may hold amounts,
/// notes, codes, tokens or user identifiers.
ErrorClass classifyError(Object error) => switch (error) {
  ConfigurationException() => ErrorClass.configuration,
  EmulatorUnavailableException() => ErrorClass.emulatorUnavailable,
  LocalStoreException() => ErrorClass.localStore,
  FirebaseException(code: 'permission-denied') => ErrorClass.permission,
  FirebaseException(code: 'unauthenticated') => ErrorClass.authentication,
  FirebaseException(code: 'resource-exhausted') => ErrorClass.quota,
  FirebaseException(code: 'unavailable' || 'network-request-failed') =>
    ErrorClass.network,
  FirebaseException(code: 'deadline-exceeded') => ErrorClass.timeout,
  FirebaseException(plugin: 'firebase_auth') => ErrorClass.authentication,
  TimeoutException() => ErrorClass.timeout,
  SocketException() => ErrorClass.network,
  FileSystemException() => ErrorClass.storage,
  _ => ErrorClass.unknown,
};

typedef LogSink = void Function(String line);

class SafeLog {
  const SafeLog([this._sink = _developerLog]);

  final LogSink _sink;

  static void _developerLog(String line) =>
      developer.log(line, name: 'paisabook');

  void record(LogEvent event, {Object? error, int? count, Duration? elapsed}) {
    _sink(
      [
        event.name,
        if (error != null) 'error=${classifyError(error).name}',
        if (count != null) 'count=$count',
        if (elapsed != null) 'ms=${elapsed.inMilliseconds}',
      ].join(' '),
    );
  }

  /// Replaces the default handlers, which print full error messages.
  void installErrorHandlers() {
    FlutterError.onError = (details) =>
        record(LogEvent.uncaughtError, error: details.exception);
    PlatformDispatcher.instance.onError = (error, stack) {
      record(LogEvent.uncaughtError, error: error);
      return true;
    };
  }
}
