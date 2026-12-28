import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/action_state.dart';
import '../../app/failure_text.dart';
import '../../app/providers.dart';
import '../../data/local/account_namespace.dart';
import '../../data/local/ledger_store.dart';
import '../../ui/status_mark.dart';
import '../../ui/toast.dart';

/// Warns about unsent changes, then signs out if the user still wants to.
Future<void> askToSignOut(
  BuildContext context,
  WidgetRef ref,
  AccountNamespace account,
) async {
  final sessions = ref.read(sessionRepositoryProvider);
  final keepsData = ref.read(databaseOpenerProvider).keepsData;
  var unsent = 0;
  try {
    unsent = await LedgerStore(
      await ref.read(accountDatabaseProvider(account).future),
    ).countUnsent();
  } on Object {
    // A broken store must not stop anyone from signing out.
  }
  if (!context.mounted) return;
  final agreed = await confirm(
    context,
    title: 'Sign out?',
    message: _message(unsent, keepsData: keepsData),
    action: 'Sign out',
    isSerious: unsent > 0 && !keepsData,
  );
  if (!agreed) return;
  try {
    await sessions.signOut();
  } on Object catch (error) {
    if (!context.mounted) return;
    ToastHost.show(context, failureText(error), mark: Mark.attention);
  }
}

String _message(int unsent, {required bool keepsData}) {
  final changes = '$unsent ${unsent == 1 ? 'change has' : 'changes have'}';
  return switch ((unsent, keepsData)) {
    (0, true) =>
      'Your books stay encrypted on this device for when you sign back in.',
    (0, false) =>
      'This web version keeps nothing on this device. Your books are '
          'downloaded again when you sign back in.',
    (_, true) =>
      '$changes not been sent. They stay locked on this device and are sent '
          'only after you sign back in to this account here.',
    (_, false) =>
      '$changes not been sent. This web version cannot keep them, so '
          'signing out now loses them.',
  };
}
