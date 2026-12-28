import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'app_environment.dart';
import 'emulator_probe.dart';

export 'emulator_probe.dart' show probeEmulator;

typedef EmulatorProbe = Future<void> Function(EmulatorEndpoint endpoint);

/// The Firebase calls made during startup, in one replaceable place.
abstract interface class FirebaseGateway {
  Future<void> initialize(FirebaseOptions options);
  Future<void> useAuthEmulator(EmulatorEndpoint endpoint);
  Future<void> activateAppCheck();
  Future<void> configureFirestore({EmulatorEndpoint? emulator});
}

class LiveFirebaseGateway implements FirebaseGateway {
  const LiveFirebaseGateway();

  @override
  Future<void> initialize(FirebaseOptions options) async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: options);
      return;
    }
    // A retry after a failed start. Never carry on with a different project.
    if (Firebase.app().options.projectId != options.projectId) {
      throw StateError('Firebase is already bound to another project');
    }
  }

  @override
  Future<void> useAuthEmulator(EmulatorEndpoint endpoint) =>
      FirebaseAuth.instance.useAuthEmulator(
        endpoint.host,
        endpoint.port,
        automaticHostMapping: false,
      );

  @override
  Future<void> activateAppCheck() async {
    // A website proves itself with reCAPTCHA, which needs a key of the project. Without one
    // it is left out, and App Check must not be enforced.
    if (kIsWeb) return;
    await FirebaseAppCheck.instance.activate(
      providerAndroid: const AndroidPlayIntegrityProvider(),
      providerApple: const AppleAppAttestWithDeviceCheckFallbackProvider(),
    );
  }

  @override
  Future<void> configureFirestore({EmulatorEndpoint? emulator}) async {
    final firestore = FirebaseFirestore.instance;
    // Must happen before any other Firestore use.
    // The browser would keep its cache as readable text, so it gets none.
    firestore.settings = const Settings(persistenceEnabled: !kIsWeb);
    if (emulator != null) {
      firestore.useFirestoreEmulator(
        emulator.host,
        emulator.port,
        automaticHostMapping: false,
      );
    }
    // In a browser the settings only count once something was asked for, and switching off the
    // log asks for it without them. The settings are then refused, and a release build never
    // reads anything. A debug build hides that. So this comes in between.
    firestore.collection('ledgers');
    // The library logs refused requests in full, including invitation codes.
    await FirebaseFirestore.setLoggingEnabled(false);
  }
}

/// Starts Firebase for [config]. In the emulator environment both emulators must
/// answer first, so an unreachable emulator can never lead to a live service.
Future<void> startFirebase(
  AppConfig config, {
  FirebaseGateway gateway = const LiveFirebaseGateway(),
  EmulatorProbe probe = probeEmulator,
}) async {
  final auth = config.authEmulator;
  final firestore = config.firestoreEmulator;

  if (config.environment == AppEnvironment.emulator) {
    if (auth == null || firestore == null) {
      throw const EmulatorUnavailableException();
    }
    await Future.wait([probe(auth), probe(firestore)]);
    await gateway.initialize(config.firebaseOptions);
    await gateway.useAuthEmulator(auth);
    await gateway.configureFirestore(emulator: firestore);
    return;
  }

  await gateway.initialize(config.firebaseOptions);
  // Attestation needs a live project. The emulators have none.
  await gateway.activateAppCheck();
  await gateway.configureFirestore();
}
