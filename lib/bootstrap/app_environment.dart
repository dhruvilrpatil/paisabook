import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart';

/// Where this build is allowed to connect.
enum AppEnvironment { emulator, staging, release }

/// How the binary was compiled.
enum BuildMode { debug, profile, release }

const BuildMode currentBuildMode = kReleaseMode
    ? BuildMode.release
    : kProfileMode
    ? BuildMode.profile
    : BuildMode.debug;

/// Which part of the configuration is unusable. Never carries the value itself.
enum ConfigurationProblem {
  environmentMissing,
  environmentUnknown,
  emulatorInReleaseBuild,
  productionOutsideReleaseBuild,
  emulatorHostNotLocal,
  emulatorPortInvalid,
  emulatorProjectNotDemo,
  firebaseOptionsMissing,
  demoProjectOutsideEmulator,
}

class ConfigurationException implements Exception {
  const ConfigurationException(this.problem);

  final ConfigurationProblem problem;

  @override
  String toString() => 'ConfigurationException(${problem.name})';
}

/// The local emulators did not answer. Startup stops here.
class EmulatorUnavailableException implements Exception {
  const EmulatorUnavailableException();

  @override
  String toString() => 'EmulatorUnavailableException';
}

class EmulatorEndpoint {
  const EmulatorEndpoint(this.host, this.port);

  final String host;
  final int port;
}

/// The only project ID local emulators may use. The `demo-` prefix makes the
/// Firebase tooling refuse any request to live services.
const String emulatorProjectId = 'demo-paisabook';

/// Loopback, plus the address an Android emulator uses to reach its host.
const Set<String> _localHosts = {'127.0.0.1', 'localhost', '10.0.2.2'};

@immutable
class AppConfig {
  const AppConfig._({
    required this.environment,
    required this.firebaseOptions,
    this.authEmulator,
    this.firestoreEmulator,
    this.googleClientId,
  });

  final AppEnvironment environment;
  final FirebaseOptions firebaseOptions;
  final EmulatorEndpoint? authEmulator;
  final EmulatorEndpoint? firestoreEmulator;

  /// For whom Google signs somebody in on Android. Not a secret. Without it the phone
  /// opens a page of Google in the browser instead.
  final String? googleClientId;

  String get projectId => firebaseOptions.projectId;

  /// Reads `--dart-define` values. Names must be compile-time constants.
  factory AppConfig.fromBuild({TargetPlatform? platform}) => AppConfig.resolve(
    mode: currentBuildMode,
    platform: platform ?? defaultTargetPlatform,
    isWeb: kIsWeb,
    values: const {
      'PAISABOOK_ENV': String.fromEnvironment('PAISABOOK_ENV'),
      'PAISABOOK_EMULATOR_HOST': String.fromEnvironment(
        'PAISABOOK_EMULATOR_HOST',
      ),
      'PAISABOOK_AUTH_PORT': String.fromEnvironment('PAISABOOK_AUTH_PORT'),
      'PAISABOOK_FIRESTORE_PORT': String.fromEnvironment(
        'PAISABOOK_FIRESTORE_PORT',
      ),
      'PAISABOOK_FIREBASE_PROJECT_ID': String.fromEnvironment(
        'PAISABOOK_FIREBASE_PROJECT_ID',
      ),
      'PAISABOOK_FIREBASE_API_KEY': String.fromEnvironment(
        'PAISABOOK_FIREBASE_API_KEY',
      ),
      'PAISABOOK_FIREBASE_APP_ID': String.fromEnvironment(
        'PAISABOOK_FIREBASE_APP_ID',
      ),
      'PAISABOOK_FIREBASE_SENDER_ID': String.fromEnvironment(
        'PAISABOOK_FIREBASE_SENDER_ID',
      ),
      'PAISABOOK_GOOGLE_CLIENT_ID': String.fromEnvironment(
        'PAISABOOK_GOOGLE_CLIENT_ID',
      ),
    },
  );

  /// Decides the environment or throws. There is no fallback between
  /// environments: an unusable setting stops startup.
  factory AppConfig.resolve({
    required BuildMode mode,
    required TargetPlatform platform,
    required Map<String, String> values,
    bool isWeb = false,
  }) {
    String read(String key) => (values[key] ?? '').trim();

    final environment = switch (read('PAISABOOK_ENV')) {
      'emulator' => AppEnvironment.emulator,
      'staging' => AppEnvironment.staging,
      'release' => AppEnvironment.release,
      // Only debug builds have a default, and it is the local one.
      '' when mode == BuildMode.debug => AppEnvironment.emulator,
      '' => throw const ConfigurationException(
        ConfigurationProblem.environmentMissing,
      ),
      _ => throw const ConfigurationException(
        ConfigurationProblem.environmentUnknown,
      ),
    };

    if (environment == AppEnvironment.emulator) {
      if (mode == BuildMode.release) {
        throw const ConfigurationException(
          ConfigurationProblem.emulatorInReleaseBuild,
        );
      }
      return _emulator(platform, isWeb, read);
    }

    if (environment == AppEnvironment.release && mode != BuildMode.release) {
      throw const ConfigurationException(
        ConfigurationProblem.productionOutsideReleaseBuild,
      );
    }

    final projectId = read('PAISABOOK_FIREBASE_PROJECT_ID');
    final apiKey = read('PAISABOOK_FIREBASE_API_KEY');
    final appId = read('PAISABOOK_FIREBASE_APP_ID');
    final senderId = read('PAISABOOK_FIREBASE_SENDER_ID');
    if ([projectId, apiKey, appId, senderId].any((v) => v.isEmpty)) {
      throw const ConfigurationException(
        ConfigurationProblem.firebaseOptionsMissing,
      );
    }
    if (projectId.startsWith('demo-')) {
      throw const ConfigurationException(
        ConfigurationProblem.demoProjectOutsideEmulator,
      );
    }
    final googleClientId = read('PAISABOOK_GOOGLE_CLIENT_ID');
    return AppConfig._(
      environment: environment,
      googleClientId: googleClientId.isEmpty ? null : googleClientId,
      firebaseOptions: FirebaseOptions(
        apiKey: apiKey,
        appId: appId,
        messagingSenderId: senderId,
        projectId: projectId,
        // A browser refuses to open the page of Google without it.
        authDomain: isWeb ? '$projectId.firebaseapp.com' : null,
      ),
    );
  }

  static AppConfig _emulator(
    TargetPlatform platform,
    bool isWeb,
    String Function(String) read,
  ) {
    final requestedProject = read('PAISABOOK_FIREBASE_PROJECT_ID');
    if (requestedProject.isNotEmpty && requestedProject != emulatorProjectId) {
      throw const ConfigurationException(
        ConfigurationProblem.emulatorProjectNotDemo,
      );
    }

    final requestedHost = read('PAISABOOK_EMULATOR_HOST');
    final host = requestedHost.isNotEmpty
        ? requestedHost
        : platform == TargetPlatform.android && !isWeb
        ? '10.0.2.2'
        : '127.0.0.1';
    if (!_localHosts.contains(host)) {
      throw const ConfigurationException(
        ConfigurationProblem.emulatorHostNotLocal,
      );
    }

    int port(String key, int fallback) {
      final text = read(key);
      if (text.isEmpty) return fallback;
      final value = int.tryParse(text);
      if (value == null || value < 1 || value > 65535) {
        throw const ConfigurationException(
          ConfigurationProblem.emulatorPortInvalid,
        );
      }
      return value;
    }

    final os = isWeb
        ? 'web'
        : platform == TargetPlatform.iOS
        ? 'ios'
        : 'android';
    return AppConfig._(
      environment: AppEnvironment.emulator,
      // Placeholders: the emulators do not check them and no live project exists.
      firebaseOptions: FirebaseOptions(
        apiKey: 'demo-local-emulator-only',
        appId: '1:000000000000:$os:0000000000000000',
        messagingSenderId: '000000000000',
        projectId: emulatorProjectId,
        authDomain: isWeb ? '$emulatorProjectId.firebaseapp.com' : null,
      ),
      authEmulator: EmulatorEndpoint(host, port('PAISABOOK_AUTH_PORT', 9099)),
      firestoreEmulator: EmulatorEndpoint(
        host,
        port('PAISABOOK_FIRESTORE_PORT', 8484),
      ),
    );
  }
}
