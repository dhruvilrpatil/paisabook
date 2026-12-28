import 'dart:io';

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/bootstrap/app_environment.dart';
import 'package:paisabook/bootstrap/firebase_bootstrap.dart';

class RecordingGateway implements FirebaseGateway {
  final calls = <String>[];
  bool failAuth = false;

  @override
  Future<void> initialize(FirebaseOptions options) async =>
      calls.add('init ${options.projectId}');

  @override
  Future<void> useAuthEmulator(EmulatorEndpoint endpoint) async {
    if (failAuth) throw StateError('no');
    calls.add('auth ${endpoint.host}:${endpoint.port}');
  }

  @override
  Future<void> activateAppCheck() async => calls.add('app check');

  @override
  Future<void> configureFirestore({EmulatorEndpoint? emulator}) async =>
      calls.add(
        emulator == null
            ? 'firestore live'
            : 'firestore ${emulator.host}:${emulator.port}',
      );
}

final emulatorConfig = AppConfig.resolve(
  mode: BuildMode.debug,
  platform: TargetPlatform.iOS,
  values: const {},
);

void main() {
  test('wires both emulators after they answer', () async {
    final gateway = RecordingGateway();
    await startFirebase(emulatorConfig, gateway: gateway, probe: (_) async {});
    expect(gateway.calls, [
      'init demo-paisabook',
      'auth 127.0.0.1:9099',
      'firestore 127.0.0.1:8484',
    ]);
  });

  test('touches Firebase not at all when either emulator is down', () async {
    for (final downPort in [9099, 8484]) {
      final gateway = RecordingGateway();
      await expectLater(
        startFirebase(
          emulatorConfig,
          gateway: gateway,
          probe: (endpoint) async {
            if (endpoint.port == downPort) {
              throw const EmulatorUnavailableException();
            }
          },
        ),
        throwsA(isA<EmulatorUnavailableException>()),
      );
      expect(gateway.calls, isEmpty);
    }
  });

  test('stops when emulator wiring fails, with no live fallback', () async {
    final gateway = RecordingGateway()..failAuth = true;
    await expectLater(
      startFirebase(emulatorConfig, gateway: gateway, probe: (_) async {}),
      throwsStateError,
    );
    expect(gateway.calls, ['init demo-paisabook']);
  });

  test('a live configuration never probes or uses an emulator', () async {
    final gateway = RecordingGateway();
    await startFirebase(
      AppConfig.resolve(
        mode: BuildMode.release,
        platform: TargetPlatform.android,
        values: const {
          'PAISABOOK_ENV': 'release',
          'PAISABOOK_FIREBASE_PROJECT_ID': 'example-live',
          'PAISABOOK_FIREBASE_API_KEY': 'k',
          'PAISABOOK_FIREBASE_APP_ID': 'a',
          'PAISABOOK_FIREBASE_SENDER_ID': '1',
        },
      ),
      gateway: gateway,
      probe: (_) async => fail('must not probe'),
    );
    expect(gateway.calls, ['init example-live', 'app check', 'firestore live']);
  });

  test('the real probe tells a listening port from a closed one', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final endpoint = EmulatorEndpoint('127.0.0.1', server.port);
    await probeEmulator(endpoint);
    await server.close();
    await expectLater(
      probeEmulator(endpoint),
      throwsA(isA<EmulatorUnavailableException>()),
    );
  });
}
