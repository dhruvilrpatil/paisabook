import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/action_state.dart';
import '../../app/providers.dart';
import '../../data/local/account_namespace.dart';
import '../../domain/book.dart';
import '../../domain/entry_event.dart';
import '../../domain/pending_change.dart';
import '../../domain/reducer.dart';

/// A new change to [entry] as it is now on this device.
EntryEvent changeTo(
  EntryState entry,
  EventKind kind,
  EntryPatch patch, {
  required String by,
}) => EntryEvent(
  opId: newRandomId(),
  entryId: entry.entryId,
  baseId: entry.latestBaseId,
  kind: kind,
  patch: patch,
  createdBy: entry.createdBy,
  updatedBy: by,
);

Future<bool> confirmDelete(BuildContext context) => confirm(
  context,
  title: 'Delete this entry?',
  message:
      'It stops counting for everyone and cannot be brought back. Its '
      'history stays, and you can copy it to a new entry.',
  action: 'Delete',
  isSerious: true,
);

/// Reads the newest version of an entry, then saves what [change] makes of it.
Future<void> saveChangeTo(
  WidgetRef ref,
  AccountNamespace account,
  String ledgerId,
  String entryId,
  EntryEvent Function(EntryState entry) change,
) async {
  final store = await ref.read(ledgerStoreProvider(account).future);
  final detail = await store.watchEntry(ledgerId, entryId).first;
  if (detail == null) throw const SaveFailure(SaveProblem.invalid);
  await saveEntryEvent(ref, account, ledgerId, change(detail.state));
}
