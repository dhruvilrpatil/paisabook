import 'package:flutter/foundation.dart' show kIsWeb;

import '../domain/failures.dart';
import '../domain/pending_change.dart';

/// Plain wording for a failure, with what to do next.
String failureText(Object error) => switch (error) {
  AuthFailure(:final problem) => switch (problem) {
    AuthProblem.invalidCredentials =>
      'That email and password do not match an account.',
    AuthProblem.invalidEmail => 'Enter a valid email address.',
    AuthProblem.weakPassword => 'Choose a longer, less common password.',
    AuthProblem.cannotRegister =>
      'We could not create this account. If you already have one, sign in.',
    AuthProblem.tooManyRequests =>
      'Too many attempts. Wait a few minutes, then try again.',
    AuthProblem.network => 'You are offline. Connect, then try again.',
    AuthProblem.accountDisabled => 'This account has been turned off.',
    AuthProblem.popupBlocked =>
      'Your browser blocked the window of Google. Allow pop-ups for this page, '
          'then try again.',
    AuthProblem.otherMethod =>
      'This email already has an account here. Sign in with its password.',
    AuthProblem.googleOff =>
      'Google is not switched on for this version. Use your email instead.',
    AuthProblem.googleRefused =>
      'Google did not accept this. Check that Google Play services on your phone '
          'are up to date, then try again, or use your email instead.',
    AuthProblem.wrongPassword => 'That password is not right.',
    AuthProblem.otherAccount =>
      'That is another account. Choose the one you are signed in with.',
    AuthProblem.confirmAgain => 'Please confirm once more who you are.',
    AuthProblem.unknown => 'Something went wrong. Try again.',
  },
  RemoteFailure(:final problem, :final retryAfter) => switch (problem) {
    RemoteProblem.denied =>
      'You do not have permission to do this. Your access may have changed.',
    RemoteProblem.offline =>
      'We could not reach the server. Connect, then try again.',
    RemoteProblem.quota =>
      'PaisaBook has reached its daily limit. Try again tomorrow.',
    RemoteProblem.conflict =>
      'Someone else changed this first. Check it, then try again.',
    RemoteProblem.invalidCode =>
      'This code does not work. Check it, or ask for a new one.',
    RemoteProblem.coolingDown =>
      'Wait ${retryAfter?.inSeconds ?? 60} seconds before using another code.',
    RemoteProblem.suspended =>
      'Your access to this book is turned off. Ask its owner to restore it.',
    RemoteProblem.unknown => 'Something went wrong. Try again.',
  },
  SaveFailure(:final problem) => switch (problem) {
    SaveProblem.notDownloaded =>
      'Connect once to download this book before adding to it.',
    SaveProblem.readOnly => 'You can only view this book.',
    SaveProblem.archived => 'This book is archived. Its owner can reopen it.',
    SaveProblem.needsRepair =>
      'This book needs to be checked against the server first. Connect, then '
          'try again.',
    SaveProblem.alreadyDeleted =>
      'This entry was deleted. Copy it to a new entry instead.',
    SaveProblem.invalid => 'This change can no longer be made. Start it again.',
    SaveProblem.storage =>
      'This was not saved. Check that your device has free space, then try '
          'again.',
  },
  PhotoFailure(:final problem) => switch (problem) {
    PhotoProblem.unreadable =>
      'This picture cannot be opened. Choose a JPG or PNG.',
    PhotoProblem.unavailable =>
      'Your device has no app that can show your pictures.',
  },
  PlaceFailure(:final problem) => switch (problem) {
    PlaceProblem.denied =>
      kIsWeb
          ? 'This browser does not tell PaisaBook where you are. Allow '
                '“Location” with the sign beside the address, check that the '
                'location of this device is on, and reload the page. No such '
                'sign? Then open this page in Chrome or Edge. Until then, '
                'entries are saved without a place.'
          : 'Allow “Location” for PaisaBook in the settings of your phone. '
                'Entries are saved without a place until then.',
    PlaceProblem.off =>
      'The location of your device is switched off. Entries are saved '
          'without a place until it is on.',
    PlaceProblem.unavailable =>
      'Your device does not know where it is at the moment. If it finds out '
          'soon after you save, the place is added.',
  },
  _ => 'Something went wrong. Try again.',
};
