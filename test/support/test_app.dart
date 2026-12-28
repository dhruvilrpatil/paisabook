import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/app/app.dart';
import 'package:paisabook/app/place_finder.dart';
import 'package:paisabook/app/providers.dart';
import 'package:paisabook/bootstrap/app_environment.dart';
import 'package:paisabook/bootstrap/safe_log.dart';
import 'package:paisabook/bootstrap/test_people.dart';
import 'package:paisabook/data/local/account_database_opener.dart';
import 'package:paisabook/data/place/place_device.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/features/entries/place_line.dart';
import 'package:paisabook/sync/event_source.dart';

import 'fakes.dart';

final testConfig = AppConfig.resolve(
  mode: BuildMode.debug,
  platform: TargetPlatform.android,
  values: const {},
);

/// The whole app with everything outside it replaced.
Widget testApp({
  required FakeSessions sessions,
  required AccountDatabaseOpener opener,
  required FakeBookSource source,
  required EventSource events,
  FakeLedgers? ledgers,
  FakeInvites? invites,
  FakePeople? people,
  FakeSettings? settings,
  FakeErasure? erasure,
  Future<void> Function()? clearCache,
  Future<void> Function()? testConfirmation,
  Future<void> Function()? testVerification,
  Future<void> Function(TestPerson person)? testSignIn,
  Object? syncFailure,
  Future<Uint8List?> Function()? photoSource,
  PlaceDevice? placeDevice,
  Future<bool> Function(Uri link)? linkOpener,
}) {
  final names = people ?? FakePeople();
  final arranged = settings ?? FakeSettings();
  final eraser = erasure ?? FakeErasure();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return ProviderScope(
    retry: (_, _) => null,
    overrides: [
      appConfigProvider.overrideWithValue(testConfig),
      safeLogProvider.overrideWithValue(SafeLog((_) {})),
      sessionRepositoryProvider.overrideWithValue(sessions),
      testVerificationProvider.overrideWithValue(testVerification),
      testPeopleProvider.overrideWithValue(testSignIn),
      testConfirmationProvider.overrideWithValue(testConfirmation),
      settingsRepositoryProvider.overrideWith((_, _) => arranged),
      erasureRepositoryProvider.overrideWith((_, _) => eraser),
      serverCacheProvider.overrideWithValue(clearCache ?? () async {}),
      databaseOpenerProvider.overrideWithValue(opener),
      bookSourceProvider.overrideWith((_, _) => source),
      eventSourceProvider.overrideWith((_, _) => events),
      photoSourceProvider.overrideWithValue(photoSource),
      placeDeviceProvider.overrideWithValue(placeDevice),
      if (linkOpener != null) linkOpenerProvider.overrideWithValue(linkOpener),
      if (syncFailure case final failure?)
        bookSyncProvider.overrideWith((_, _) => Stream.error(failure)),
      ledgerRepositoryProvider.overrideWith((_, _) => ledgers ?? FakeLedgers()),
      peopleRepositoryProvider.overrideWith((_, _) => names),
      inviteRepositoryProvider.overrideWith((_, _) => invites ?? FakeInvites()),
    ],
    child: const PaisaBookApp(),
  );
}

/// As on a device whose owner asked for less movement. Everything then shows its
/// end state at once, so tests of behaviour do not depend on how things move.
void useStillDevice(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// Signs in, which opens the account's own database.
Future<void> signIn(WidgetTester tester, FakeSessions sessions) async {
  await tester.pump();
  sessions.controller.add(const VerifiedSession('alice'));
  await tester.pumpAndSettle();
}
