import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';

import '../data/repositories/session_repository.dart' show googleProblemFrom;
import '../domain/failures.dart';

/// Somebody to try the app with on this computer. Exists only in the Auth emulator.
class TestPerson {
  const TestPerson(this.name, this.email, {this.about});

  final String name;
  final String email;
  final String? about;
}

/// Several, because sharing a book takes more than one.
const testPeople = [
  // Added by `tool/demo.cjs`. The same email leads to the same account.
  TestPerson('Demo', 'demo@example.test', about: 'Has three example books'),
  TestPerson('Asha Patil', 'asha@example.test'),
  TestPerson('Ravi Shah', 'ravi@example.test'),
  TestPerson('Meera Iyer', 'meera@example.test'),
];

/// What Google would answer for [email]. The page of the Auth emulator needs a second window,
/// which not every browser gives. The emulator takes an answer that nobody has signed. No real
/// server would.
AuthCredential _answerOfGoogle(String email, String name) =>
    GoogleAuthProvider.credential(
      idToken: jsonEncode({
        'sub': 'google-$email',
        'email': email,
        'email_verified': true,
        'name': name,
      }),
    );

/// Signs in without opening the page of Google.
Future<void> signInAsTestPerson(FirebaseAuth auth, TestPerson person) => _guard(
  () => auth.signInWithCredential(_answerOfGoogle(person.email, person.name)),
);

/// Confirms that the person who is signed in is still there, without that page.
Future<void> confirmAsTestPerson(FirebaseAuth auth) => _guard(
  () => auth.currentUser!.reauthenticateWithCredential(
    _answerOfGoogle(
      auth.currentUser!.email!,
      auth.currentUser!.displayName ?? '',
    ),
  ),
);

Future<void> _guard(Future<Object?> Function() action) async {
  try {
    await action();
  } on FirebaseAuthException catch (error) {
    throw AuthFailure(googleProblemFrom(error.code));
  } on Object {
    throw const AuthFailure(AuthProblem.unknown);
  }
}
