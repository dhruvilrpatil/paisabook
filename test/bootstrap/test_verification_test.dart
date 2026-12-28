import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/app/providers.dart';
import 'package:paisabook/bootstrap/app_environment.dart';
import 'package:paisabook/bootstrap/emulator_probe.dart';
import 'package:paisabook/bootstrap/test_verification.dart';

void main() {
  bool offered(BuildMode mode, Map<String, String> values) {
    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(
          AppConfig.resolve(
            mode: mode,
            platform: TargetPlatform.android,
            values: values,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final verifies = container.read(testVerificationProvider) != null;
    // Both or none.
    expect(container.read(testPeopleProvider) != null, verifies);
    return verifies;
  }

  test('only builds that use the emulators have made-up people and verify '
      'without an email', () {
    const live = {
      'PAISABOOK_FIREBASE_PROJECT_ID': 'example-live',
      'PAISABOOK_FIREBASE_API_KEY': 'key',
      'PAISABOOK_FIREBASE_APP_ID': 'app',
      'PAISABOOK_FIREBASE_SENDER_ID': '1',
    };
    expect(offered(BuildMode.debug, const {}), isTrue);
    for (final mode in BuildMode.values) {
      expect(offered(mode, {...live, 'PAISABOOK_ENV': 'staging'}), isFalse);
    }
    expect(
      offered(BuildMode.release, {...live, 'PAISABOOK_ENV': 'release'}),
      isFalse,
    );
  });

  test('the newest code of this account is used, and no other', () {
    const list = '''
      {"oobCodes": [
        {"email": "a@example.test", "requestType": "VERIFY_EMAIL", "oobCode": "old"},
        {"email": "b@example.test", "requestType": "VERIFY_EMAIL", "oobCode": "other"},
        {"email": "A@example.test", "requestType": "VERIFY_EMAIL", "oobCode": "new"},
        {"email": "a@example.test", "requestType": "PASSWORD_RESET", "oobCode": "reset"}
      ]}''';
    expect(newestVerificationCode(list, 'a@example.test'), 'new');
    expect(newestVerificationCode(list, 'c@example.test'), isNull);
    expect(newestVerificationCode('{}', 'a@example.test'), isNull);
  });

  test('an emulator page can be read', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((request) {
      request.response.write('page ${request.uri.path} ₹');
      request.response.close();
    });
    expect(
      await readFromEmulator(
        EmulatorEndpoint('127.0.0.1', server.port),
        '/emulator/x',
      ),
      startsWith('page /emulator/x'),
    );
  });
}
