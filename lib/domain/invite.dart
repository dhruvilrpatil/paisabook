import 'dart:math';

import 'package:meta/meta.dart';

/// No I, O, 0 or 1, which are easy to misread.
const inviteAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const inviteLength = 8;

/// Allowed lifetimes in hours.
const inviteLifetimes = [7 * 24, 30 * 24, 60 * 24];
const defaultInviteLifetime = 7 * 24;

final _codePattern = RegExp(r'^[A-HJ-NP-Z2-9]{8}$');

/// 40 random bits. The secure generator is the default and must stay so.
String newInviteCode([Random? random]) {
  final source = random ?? Random.secure();
  return List.generate(
    inviteLength,
    (_) => inviteAlphabet[source.nextInt(inviteAlphabet.length)],
  ).join();
}

/// Returns the code to check, or null if it can never be valid.
String? normalizeInviteCode(String input) {
  final code = input.trim().toUpperCase();
  return _codePattern.hasMatch(code) ? code : null;
}

/// The invitation of one group, as its owner sees it.
@immutable
class InviteStatus {
  const InviteStatus({required this.code, this.expiresAt});

  const InviteStatus.none() : code = '', expiresAt = null;

  final String code;
  final DateTime? expiresAt;

  bool get exists => code.isNotEmpty;

  /// For display only. The server decides whether a code still works.
  bool isLive(DateTime now) => exists && (expiresAt?.isAfter(now) ?? false);

  // Keeps the code out of logs and error messages.
  @override
  String toString() => 'InviteStatus';
}

@immutable
class JoinResult {
  const JoinResult({required this.ledgerId, required this.alreadyMember});

  final String ledgerId;
  final bool alreadyMember;
}
