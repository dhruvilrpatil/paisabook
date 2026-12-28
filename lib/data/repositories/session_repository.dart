import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:meta/meta.dart';

import '../../domain/failures.dart';

@immutable
sealed class Session {
  const Session();
}

class SignedOut extends Session {
  const SignedOut();

  @override
  bool operator ==(Object other) => other is SignedOut;

  @override
  int get hashCode => 0;
}

/// Signed in, but the email address is not verified. No ledger data is opened.
class UnverifiedSession extends Session {
  const UnverifiedSession(this.uid);

  final String uid;

  @override
  bool operator ==(Object other) =>
      other is UnverifiedSession && other.uid == uid;

  @override
  int get hashCode => Object.hash('unverified', uid);
}

class VerifiedSession extends Session {
  const VerifiedSession(this.uid);

  final String uid;

  @override
  bool operator ==(Object other) =>
      other is VerifiedSession && other.uid == uid;

  @override
  int get hashCode => Object.hash('verified', uid);
}

/// Who is signed in, as the sign-in knows them. Others see the username instead, which is the
/// email until somebody changes it.
@immutable
class AccountProfile {
  const AccountProfile({this.name, this.email, this.usesGoogle = false});

  final String? name;
  final String? email;
  final bool usesGoogle;
}

abstract interface class SessionRepository {
  Stream<Session> watch();

  /// Null when nobody is signed in.
  AccountProfile? get profile;

  /// Lets somebody choose an account of Google. Google has checked its email, so it is
  /// verified at once. Returns false when the choice was closed.
  Future<bool> signInWithGoogle();

  /// Creates the account and sends the verification email. Returns whether the
  /// email was sent; the account exists either way.
  Future<bool> register(String email, String password);
  Future<void> signIn(String email, String password);
  Future<void> sendVerificationEmail();

  /// Asks the server again whether the email is verified. The Rules read this
  /// from the ID token, so the token is renewed too.
  Future<bool> refreshVerification();

  /// Never reveals whether an account exists.
  Future<void> sendPasswordReset(String email);
  Future<void> renewToken();

  /// Asks once more who is there, before something that cannot be undone: for the [password] of
  /// the account, or without one by choosing the account of Google again. Returns false when
  /// that choice was closed.
  Future<bool> confirmIdentity({String? password});

  /// Deletes the account itself. The server wants [confirmIdentity] shortly before.
  Future<void> deleteAccount();

  /// Signs out if the account is gone, because it was deleted on another device for example.
  /// Without a connection nothing happens.
  Future<void> checkAccount();
  Future<void> signOut();
}

class FirebaseSessionRepository implements SessionRepository {
  const FirebaseSessionRepository(this._auth, {this.googleClientId});

  final FirebaseAuth _auth;

  /// Known on Android. The phone then shows its own list of accounts.
  final String? googleClientId;

  // userChanges also reports token refreshes and profile reloads.
  @override
  Stream<Session> watch() => _auth
      .userChanges()
      .map(
        (user) => switch (user) {
          null => const SignedOut(),
          User(emailVerified: false, :final uid) => UnverifiedSession(uid),
          User(:final uid) => VerifiedSession(uid),
        },
      )
      .distinct();

  @override
  AccountProfile? get profile => switch (_auth.currentUser) {
    null => null,
    final user => AccountProfile(
      name: user.displayName,
      // Some accounts of Google have it only there.
      email:
          user.email ??
          user.providerData.map((each) => each.email).nonNulls.firstOrNull,
      usesGoogle: user.providerData.any(
        (each) => each.providerId == GoogleAuthProvider.PROVIDER_ID,
      ),
    ),
  };

  @override
  Future<bool> signInWithGoogle() => _askGoogle(
    byCredential: _auth.signInWithCredential,
    byPage: kIsWeb ? _auth.signInWithPopup : _auth.signInWithProvider,
  );

  @override
  Future<bool> confirmIdentity({String? password}) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure(AuthProblem.unknown);
    if (password == null) {
      return _askGoogle(
        byCredential: user.reauthenticateWithCredential,
        byPage: kIsWeb
            ? user.reauthenticateWithPopup
            : user.reauthenticateWithProvider,
        hint: user.email,
      );
    }
    try {
      await _guard(
        () => user.reauthenticateWithCredential(
          EmailAuthProvider.credential(
            email: user.email ?? '',
            password: password,
          ),
        ),
      );
      return true;
    } on AuthFailure catch (failure) {
      throw failure.problem == AuthProblem.invalidCredentials
          ? const AuthFailure(AuthProblem.wrongPassword)
          : failure;
    }
  }

  /// Returns false when the choice was closed. [hint] is who is expected.
  Future<bool> _askGoogle({
    required Future<Object?> Function(AuthCredential credential) byCredential,
    required Future<Object?> Function(AuthProvider google) byPage,
    String? hint,
  }) async {
    // The page of Google in a browser often does not find its way back on Android. The
    // list of the phone itself never leaves the app.
    if (googleClientId case final id?
        when !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final credential = await _chooseOnPhone(id);
      if (credential == null) return false;
      try {
        await byCredential(credential).timeout(timeout);
        return true;
      } on TimeoutException {
        throw const AuthFailure(AuthProblem.network);
      } on FirebaseAuthException catch (error) {
        throw AuthFailure(googleProblemFrom(error.code));
      } on Object {
        throw const AuthFailure(AuthProblem.unknown);
      }
    }
    // Asks every time, because somebody may have more than one account.
    final google = GoogleAuthProvider()
      ..setCustomParameters({'prompt': 'select_account', 'login_hint': ?hint});
    try {
      await byPage(google);
      return true;
    } on FirebaseAuthException catch (error) {
      if (_closed.contains(error.code)) return false;
      throw AuthFailure(googleProblemFrom(error.code));
    } on Object {
      throw const AuthFailure(AuthProblem.unknown);
    }
  }

  /// Null when the list was closed.
  static Future<AuthCredential?> _chooseOnPhone(String clientId) async {
    final google = GoogleSignInPlatform.instance;
    final String? token;
    try {
      await google.init(InitParameters(serverClientId: clientId));
      final chosen = await google.authenticate(const AuthenticateParameters());
      token = chosen.authenticationTokens.idToken;
    } on GoogleSignInException catch (error) {
      if (isGoogleClosed(error)) return null;
      throw AuthFailure(phoneGoogleProblemFrom(error));
    } on Object {
      throw const AuthFailure(AuthProblem.unknown);
    }
    if (token == null) throw const AuthFailure(AuthProblem.unknown);
    return GoogleAuthProvider.credential(idToken: token);
  }

  static const _closed = {
    'popup-closed-by-user',
    'cancelled-popup-request',
    'user-cancelled',
    'web-context-canceled',
    'web-context-cancelled',
  };

  @override
  Future<bool> register(String email, String password) async {
    await _guard(
      () => _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ),
    );
    try {
      await sendVerificationEmail();
      return true;
    } on AuthFailure {
      return false;
    }
  }

  @override
  Future<void> signIn(String email, String password) => _guard(
    () => _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  @override
  Future<void> sendVerificationEmail() => _guard(() async {
    await _auth.currentUser?.sendEmailVerification();
  });

  @override
  Future<bool> refreshVerification() => _guard(() async {
    await _auth.currentUser?.reload();
    final user = _auth.currentUser;
    if (user == null || !user.emailVerified) return false;
    await user.getIdToken(true);
    return true;
  });

  @override
  Future<void> sendPasswordReset(String email) => _guard(() async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found') rethrow;
    }
  });

  @override
  Future<void> renewToken() => _guard(() async {
    await _auth.currentUser?.getIdToken(true);
  });

  static const _gone = {
    'user-not-found',
    'user-disabled',
    'user-token-expired',
    'invalid-user-token',
  };

  @override
  Future<void> deleteAccount() => _guard(() async {
    try {
      await _auth.currentUser?.delete();
    } on FirebaseAuthException catch (error) {
      // It was deleted before, and only the answer was lost.
      if (!_gone.contains(error.code)) rethrow;
      await _auth.signOut();
    }
  });

  @override
  Future<void> checkAccount() async {
    try {
      await _auth.currentUser?.reload().timeout(timeout);
    } on FirebaseAuthException catch (error) {
      if (_gone.contains(error.code)) await _guard(_auth.signOut);
    } on Object {
      // Not connected, perhaps. The next time will tell.
    }
  }

  @override
  Future<void> signOut() => _guard(_auth.signOut);

  /// The library itself may wait for minutes on a bad line.
  static const timeout = Duration(seconds: 20);

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(timeout);
    } on TimeoutException {
      throw const AuthFailure(AuthProblem.network);
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(authProblemFrom(error.code));
    } on Object {
      throw const AuthFailure(AuthProblem.unknown);
    }
  }
}

/// Whether somebody closed the choice of the phone. Android says “canceled” as well when
/// Google refuses the app, and then only the words tell them apart.
bool isGoogleClosed(GoogleSignInException error) =>
    error.code == GoogleSignInExceptionCode.canceled &&
    !(error.description ?? '').contains('[16]');

AuthProblem phoneGoogleProblemFrom(GoogleSignInException error) =>
    switch (error.code) {
      GoogleSignInExceptionCode.canceled ||
      GoogleSignInExceptionCode.clientConfigurationError ||
      GoogleSignInExceptionCode.providerConfigurationError =>
        AuthProblem.googleRefused,
      _ => AuthProblem.unknown,
    };

AuthProblem googleProblemFrom(String code) => switch (code) {
  'popup-blocked' => AuthProblem.popupBlocked,
  'account-exists-with-different-credential' => AuthProblem.otherMethod,
  'operation-not-allowed' || 'unauthorized-domain' => AuthProblem.googleOff,
  _ => authProblemFrom(code),
};

AuthProblem authProblemFrom(String code) => switch (code) {
  // One answer for all three, so nobody can test which emails have accounts.
  'user-not-found' ||
  'wrong-password' ||
  'invalid-credential' ||
  'invalid-login-credentials' => AuthProblem.invalidCredentials,
  'invalid-email' => AuthProblem.invalidEmail,
  'weak-password' ||
  'password-does-not-meet-requirements' => AuthProblem.weakPassword,
  'email-already-in-use' ||
  'operation-not-allowed' => AuthProblem.cannotRegister,
  'too-many-requests' || 'quota-exceeded' => AuthProblem.tooManyRequests,
  'network-request-failed' => AuthProblem.network,
  'user-disabled' => AuthProblem.accountDisabled,
  'user-mismatch' => AuthProblem.otherAccount,
  'requires-recent-login' => AuthProblem.confirmAgain,
  _ => AuthProblem.unknown,
};
