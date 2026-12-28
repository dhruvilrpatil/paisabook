import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/app/failure_text.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/domain/book.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/domain/invite.dart';

void main() {
  test('new IDs are 32 hexadecimal characters and do not repeat', () {
    final ids = {for (var i = 0; i < 2000; i++) newRandomId()};
    expect(ids, hasLength(2000));
    expect(ids.every(isLedgerId), isTrue);
  });

  test('new codes use the whole alphabet evenly and are always valid', () {
    expect(inviteAlphabet.split('').toSet(), hasLength(32));
    final counts = <String, int>{};
    for (var i = 0; i < 4000; i++) {
      final code = newInviteCode(Random(i));
      expect(normalizeInviteCode(code), code);
      for (final symbol in code.split('')) {
        counts[symbol] = (counts[symbol] ?? 0) + 1;
      }
    }
    expect(counts, hasLength(32));
    // 32,000 symbols: about 1,000 each.
    expect(counts.values.every((n) => n > 800 && n < 1200), isTrue);
  });

  test('typed codes are trimmed and uppercased, and bad ones refused', () {
    expect(normalizeInviteCode('  abcd2345\n'), 'ABCD2345');
    for (final bad in [
      '',
      'ABCD234',
      'ABCD23456',
      'ABCD 2345',
      'ABCDI234',
      'ABCDO234',
      'ABCD0234',
      'ABCD1234',
      'ÀBCD2345',
    ]) {
      expect(normalizeInviteCode(bad), isNull, reason: bad);
    }
  });

  test('book names are trimmed and limited to 80 characters', () {
    expect(normalizeBookName('  Home '), 'Home');
    expect(normalizeBookName('   '), isNull);
    expect(normalizeBookName('x' * 80), 'x' * 80);
    expect(normalizeBookName('x' * 81), isNull);
  });

  test('an invitation never prints its code', () {
    expect('${const InviteStatus(code: 'ABCD2345')}', 'InviteStatus');
  });

  test('sign-in failures do not reveal whether an account exists', () {
    expect(
      {
        'user-not-found',
        'wrong-password',
        'invalid-credential',
      }.map(authProblemFrom).toSet(),
      {AuthProblem.invalidCredentials},
    );
  });

  test('what goes wrong with Google is told apart', () {
    expect(googleProblemFrom('popup-blocked'), AuthProblem.popupBlocked);
    expect(
      googleProblemFrom('account-exists-with-different-credential'),
      AuthProblem.otherMethod,
    );
    // For the way with an email the same code means something else.
    expect(googleProblemFrom('operation-not-allowed'), AuthProblem.googleOff);
    expect(
      authProblemFrom('operation-not-allowed'),
      AuthProblem.cannotRegister,
    );
    expect(googleProblemFrom('network-request-failed'), AuthProblem.network);
    expect(googleProblemFrom('something new'), AuthProblem.unknown);
  });

  test('every failure has wording of its own that names no internals', () {
    final texts = [
      for (final p in AuthProblem.values) failureText(AuthFailure(p)),
      for (final p in RemoteProblem.values) failureText(RemoteFailure(p)),
      for (final p in PhotoProblem.values) failureText(PhotoFailure(p)),
      for (final p in PlaceProblem.values) failureText(PlaceFailure(p)),
      failureText(Exception('secret detail')),
    ];
    expect(texts.every((text) => text.endsWith('.')), isTrue);
    expect(texts.join(), isNot(contains('secret')));
  });
}
