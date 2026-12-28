/// Why an account action failed.
enum AuthProblem {
  invalidCredentials,
  invalidEmail,
  weakPassword,
  cannotRegister,
  tooManyRequests,
  network,
  accountDisabled,

  /// The browser did not open the window of Google.
  popupBlocked,

  /// The email has an account that was made in another way.
  otherMethod,

  /// Google is not switched on for the project of this build.
  googleOff,

  /// Google does not accept this build, or its part of the phone does not work.
  googleRefused,

  /// Somebody confirmed who they are with another password than that of the account.
  wrongPassword,

  /// Somebody confirmed who they are with another account of Google.
  otherAccount,

  /// Too much time has passed since somebody confirmed who they are.
  confirmAgain,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.problem);

  final AuthProblem problem;

  @override
  String toString() => 'AuthFailure(${problem.name})';
}

/// Why a change to a book, member or invitation failed.
enum RemoteProblem {
  /// The server refused. The user may have lost access.
  denied,

  /// The server could not be reached, so the result may be unknown.
  offline,

  quota,

  /// Someone changed the same thing first.
  conflict,

  /// The code is missing, expired, replaced or simply wrong. Never says which.
  invalidCode,

  /// The user must wait before trying another code.
  coolingDown,

  /// The user was removed from this book by its owner.
  suspended,

  unknown,
}

class RemoteFailure implements Exception {
  const RemoteFailure(this.problem, {this.retryAfter});

  final RemoteProblem problem;
  final Duration? retryAfter;

  @override
  String toString() => 'RemoteFailure(${problem.name})';
}

/// Why a photo could not be used.
enum PhotoProblem {
  /// It is no picture, or of a kind this device cannot open.
  unreadable,

  /// Nothing on the device can show its pictures.
  unavailable,
}

class PhotoFailure implements Exception {
  const PhotoFailure(this.problem);

  final PhotoProblem problem;

  @override
  String toString() => 'PhotoFailure(${problem.name})';
}

/// Why a device does not say where it is.
enum PlaceProblem {
  /// Its owner, or the browser, does not allow it.
  denied,

  /// The location of the whole device is switched off.
  off,

  /// Nothing to measure with at the moment.
  unavailable,
}

class PlaceFailure implements Exception {
  const PlaceFailure(this.problem);

  final PlaceProblem problem;

  @override
  String toString() => 'PlaceFailure(${problem.name})';
}
