import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';

import '../domain/failures.dart';
import 'app_environment.dart';
import 'emulator_probe.dart';

/// Verifies the signed-in test account.
///
/// The Auth emulator never sends email. It keeps every verification code, and
/// this uses the newest one, as if the link in the email had been opened. It
/// needs an emulator to talk to, and release builds never have one.
Future<void> verifyTestAccount(
  EmulatorEndpoint emulator,
  FirebaseAuth auth,
) async {
  await auth.currentUser?.sendEmailVerification();
  final code = newestVerificationCode(
    await readFromEmulator(
      emulator,
      '/emulator/v1/projects/$emulatorProjectId/oobCodes',
    ),
    auth.currentUser?.email ?? '',
  );
  if (code == null) throw const AuthFailure(AuthProblem.unknown);
  await auth.applyActionCode(code);
}

String? newestVerificationCode(String json, String email) {
  final codes = (jsonDecode(json) as Map<String, dynamic>)['oobCodes'];
  return (codes as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>()
          .where(
            (code) =>
                code['requestType'] == 'VERIFY_EMAIL' &&
                '${code['email']}'.toLowerCase() == email.toLowerCase(),
          )
          .lastOrNull?['oobCode']
      as String?;
}
