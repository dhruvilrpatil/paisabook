import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/bootstrap/app_environment.dart';

const live = {
  'PAISABOOK_FIREBASE_PROJECT_ID': 'example-live',
  'PAISABOOK_FIREBASE_API_KEY': 'key',
  'PAISABOOK_FIREBASE_APP_ID': 'app',
  'PAISABOOK_FIREBASE_SENDER_ID': '1',
};

AppConfig resolve(
  BuildMode mode,
  Map<String, String> values, [
  TargetPlatform platform = TargetPlatform.android,
]) => AppConfig.resolve(mode: mode, platform: platform, values: values);

Matcher failsWith(ConfigurationProblem problem) => throwsA(
  isA<ConfigurationException>().having((e) => e.problem, 'problem', problem),
);

void main() {
  group('release builds', () {
    test('refuse the emulator environment, whatever else is set', () {
      for (final extra in [
        <String, String>{},
        live,
        {'PAISABOOK_EMULATOR_HOST': '127.0.0.1'},
      ]) {
        expect(
          () => resolve(BuildMode.release, {
            ...extra,
            'PAISABOOK_ENV': 'emulator',
          }),
          failsWith(ConfigurationProblem.emulatorInReleaseBuild),
        );
      }
    });

    test('have no default environment', () {
      for (final mode in [BuildMode.release, BuildMode.profile]) {
        expect(
          () => resolve(mode, live),
          failsWith(ConfigurationProblem.environmentMissing),
        );
      }
    });

    test(
      'never carry emulator endpoints, even when emulator values are set',
      () {
        for (final env in ['staging', 'release']) {
          final config = resolve(BuildMode.release, {
            ...live,
            'PAISABOOK_ENV': env,
            'PAISABOOK_EMULATOR_HOST': '127.0.0.1',
            'PAISABOOK_AUTH_PORT': '9099',
            'PAISABOOK_FIRESTORE_PORT': '8484',
          });
          expect(config.authEmulator, isNull);
          expect(config.firestoreEmulator, isNull);
          expect(config.projectId, 'example-live');
        }
      },
    );

    test('refuse a demo project', () {
      expect(
        () => resolve(BuildMode.release, {
          ...live,
          'PAISABOOK_ENV': 'release',
          'PAISABOOK_FIREBASE_PROJECT_ID': emulatorProjectId,
        }),
        failsWith(ConfigurationProblem.demoProjectOutsideEmulator),
      );
    });

    test('refuse each missing Firebase value', () {
      for (final key in live.keys) {
        expect(
          () => resolve(BuildMode.release, {
            ...live,
            'PAISABOOK_ENV': 'release',
            key: ' ',
          }),
          failsWith(ConfigurationProblem.firebaseOptionsMissing),
        );
      }
    });
  });

  group('debug builds', () {
    test('default to the local emulators', () {
      final android = resolve(BuildMode.debug, {});
      expect(android.environment, AppEnvironment.emulator);
      expect(android.projectId, emulatorProjectId);
      expect(android.authEmulator!.host, '10.0.2.2');
      expect(android.authEmulator!.port, 9099);
      expect(android.firestoreEmulator!.port, 8484);

      final ios = resolve(BuildMode.debug, {}, TargetPlatform.iOS);
      expect(ios.firestoreEmulator!.host, '127.0.0.1');
    });

    test('refuse production', () {
      for (final mode in [BuildMode.debug, BuildMode.profile]) {
        expect(
          () => resolve(mode, {...live, 'PAISABOOK_ENV': 'release'}),
          failsWith(ConfigurationProblem.productionOutsideReleaseBuild),
        );
      }
    });

    test('refuse an unknown environment instead of guessing', () {
      expect(
        () => resolve(BuildMode.debug, {'PAISABOOK_ENV': 'Production'}),
        failsWith(ConfigurationProblem.environmentUnknown),
      );
    });

    test('refuse emulator hosts that are not this computer', () {
      for (final host in ['example.com', '192.168.1.5', '0.0.0.0']) {
        expect(
          () => resolve(BuildMode.debug, {'PAISABOOK_EMULATOR_HOST': host}),
          failsWith(ConfigurationProblem.emulatorHostNotLocal),
        );
      }
    });

    test('refuse bad ports and live projects', () {
      for (final port in ['0', '65536', 'x', '-1']) {
        expect(
          () => resolve(BuildMode.debug, {'PAISABOOK_AUTH_PORT': port}),
          failsWith(ConfigurationProblem.emulatorPortInvalid),
        );
      }
      expect(
        () => resolve(BuildMode.debug, live),
        failsWith(ConfigurationProblem.emulatorProjectNotDemo),
      );
    });
  });

  test('the website uses the same project as the phones, by name only', () {
    AppConfig web(BuildMode mode, Map<String, String> values) =>
        AppConfig.resolve(
          mode: mode,
          platform: TargetPlatform.android,
          values: values,
          isWeb: true,
        );
    expect(web(BuildMode.debug, {}).authEmulator!.host, '127.0.0.1');
    for (final env in ['staging', 'release']) {
      final config = web(BuildMode.release, {...live, 'PAISABOOK_ENV': env});
      final phone = resolve(BuildMode.release, {...live, 'PAISABOOK_ENV': env});
      expect(config.projectId, phone.projectId);
      // Only a browser needs the address of the sign-in page.
      expect(
        config.firebaseOptions.authDomain,
        '${phone.projectId}.firebaseapp.com',
      );
      expect(phone.firebaseOptions.authDomain, isNull);
      expect(config.authEmulator, isNull);
      expect(config.firestoreEmulator, isNull);
    }
    // Nothing is guessed: without its settings it does not start.
    expect(
      () => web(BuildMode.release, {'PAISABOOK_ENV': 'staging'}),
      failsWith(ConfigurationProblem.firebaseOptionsMissing),
    );
    expect(
      () => web(BuildMode.debug, {...live, 'PAISABOOK_ENV': 'release'}),
      failsWith(ConfigurationProblem.productionOutsideReleaseBuild),
    );
    expect(
      () => web(BuildMode.release, {'PAISABOOK_ENV': 'emulator'}),
      failsWith(ConfigurationProblem.emulatorInReleaseBuild),
    );
  });

  test('errors never repeat the configured value', () {
    try {
      resolve(BuildMode.debug, {'PAISABOOK_EMULATOR_HOST': 'secret.example'});
      fail('should throw');
    } on ConfigurationException catch (error) {
      expect('$error', isNot(contains('secret')));
    }
  });
}
