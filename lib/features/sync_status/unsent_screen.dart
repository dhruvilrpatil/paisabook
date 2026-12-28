import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account_shell.dart';
import '../../app/action_state.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../domain/book.dart';
import '../../domain/entry_event.dart';
import '../../domain/pending_change.dart';
import '../../ui/empty_state.dart';
import '../../ui/head.dart';
import '../../ui/skeleton.dart';
import '../../ui/status_mark.dart';
import '../../ui/theme.dart';
import '../entries/entry_actions.dart';
import '../entries/entry_form.dart';
import '../entries/entry_labels.dart';

/// Everything the user saved that the server has not accepted. Only their own
/// input is shown, never the shared content of a book they lost.
class UnsentScreen extends StatelessWidget {
  const UnsentScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      AccountGate(builder: (_, account) => _Unsent(account));
}

class _Unsent extends ConsumerStatefulWidget {
  const _Unsent(this.account);

  final AccountNamespace account;

  @override
  ConsumerState<_Unsent> createState() => _UnsentState();
}

class _UnsentState extends ConsumerState<_Unsent> with ActionState<_Unsent> {
  Future<void> _sendAgain(PendingChange change) => run(() async {
    final store = await ref.read(ledgerStoreProvider(widget.account).future);
    await store.resume(change.sequence);
    ref.read(outboxWorkerProvider(widget.account)).value?.kick();
  });

  /// Makes a refused edit or delete again, as a new change to the entry as it
  /// is now.
  Future<void> _redo(PendingChange change) => run(() async {
    final event = change.event;
    await saveChangeTo(
      ref,
      widget.account,
      change.ledgerId,
      event.entryId,
      (now) => changeTo(now, event.kind, event.patch, by: widget.account.uid),
    );
    final store = await ref.read(ledgerStoreProvider(widget.account).future);
    await store.discard(change.sequence);
  });

  Future<void> _discard(PendingChange change) async {
    if (!await confirm(
      context,
      title: 'Discard this change?',
      message: 'It is not part of the book, and it cannot be recovered.',
      action: 'Discard',
      isSerious: true,
    )) {
      return;
    }
    if (!mounted) return;
    await run(() async {
      final store = await ref.read(ledgerStoreProvider(widget.account).future);
      await store.discard(change.sequence);
    });
  }

  @override
  Widget build(BuildContext context) {
    final changes = ref.watch(pendingProvider(widget.account)).value;
    final books = {
      for (final book
          in ref.watch(booksProvider(widget.account)).value ?? const <Book>[])
        book.id: book,
    };
    if (changes == null) {
      return const SheetPage(
        title: 'Unsent changes',
        body: FormPage(
          children: [
            Skeleton(label: 'Opening…', child: Bone(height: 150, radius: 20)),
          ],
        ),
      );
    }
    return SheetPage(
      title: 'Unsent changes',
      body: FormPage(
        children: [
          problemText(),
          if (changes.isEmpty)
            const EmptyState(
              icon: Icons.cloud_done_outlined,
              title: 'Everything has been sent.',
              text: 'What you add without a connection waits here.',
            ),
          for (final change in changes)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _tile(change, books[change.ledgerId]),
            ),
        ],
      ),
    );
  }

  Widget _tile(PendingChange change, Book? book) {
    final event = change.event;
    final canWrite =
        book != null && book.role != MemberRole.viewer && !book.archived;
    final isCreate = event.kind == EventKind.create;
    final text = Theme.of(context).textTheme;
    return PaisaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${switch (event.kind) {
              EventKind.create => 'New entry',
              EventKind.edit => 'Edit',
              EventKind.delete => 'Delete',
            }} · ${book?.name ?? 'A book you can no longer open'}',
            style: text.titleMedium,
          ),
          const SizedBox(height: 6),
          for (final field in event.patch.fields)
            Text('${fieldLabel(field)}: ${fieldValue(event.patch, field)}'),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusMark(change.state.isLive ? Mark.waiting : Mark.attention),
              const SizedBox(width: 10),
              Expanded(child: Text(reasonText(change))),
            ],
          ),
          if (!change.state.isLive)
            Wrap(
              spacing: 8,
              children: [
                if (canWrite && change.reason == OutboxReason.access)
                  TextButton(
                    onPressed: busy ? null : () => _sendAgain(change),
                    child: const Text('Send again'),
                  )
                else if (canWrite && isCreate)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => context.push(
                            Routes.newEntry(change.ledgerId),
                            extra: EntryTemplate(
                              event.patch,
                              replacesUnsent: change.sequence,
                            ),
                          ),
                    child: const Text('Use in a new entry'),
                  )
                else if (canWrite)
                  TextButton(
                    onPressed: busy ? null : () => _redo(change),
                    child: const Text('Make this change again'),
                  ),
                TextButton(
                  onPressed: busy ? null : () => _discard(change),
                  child: const Text('Discard'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
