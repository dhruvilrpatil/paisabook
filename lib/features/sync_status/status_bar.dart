import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/failure_text.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../domain/sync_status.dart';
import '../../ui/notice.dart';
import '../../ui/status_mark.dart';
import '../entries/entry_labels.dart';

/// Says in words how fresh a book is and what still has to be sent.
class BookStatusBar extends ConsumerWidget {
  const BookStatusBar({super.key, required this.bookKey});

  final BookKey bookKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(bookStatusProvider(bookKey));
    final error = ref.watch(bookFeedProvider(bookKey)).error;
    final replica = ref.watch(replicaProvider(bookKey)).value;
    void reconnect() => ref.invalidate(bookFeedProvider(bookKey));

    final last = switch (status.lastSync) {
      final time? => 'last synced ${formatMoment(time)}',
      null => 'never synced',
    };
    final waiting = '${status.pending} waiting to be sent';
    final (mark, text, label, action) = switch (status.kind) {
      StatusKind.downloading => (
        Mark.working,
        'Connecting to download this book…',
        null,
        null,
      ),
      StatusKind.needsDownload => (
        Mark.offline,
        'Connect to download this book.',
        'Try again',
        reconnect,
      ),
      StatusKind.attention when status.failed > 0 => (
        Mark.attention,
        'Needs attention: ${status.failed} '
            '${status.failed == 1 ? 'change was' : 'changes were'} not '
            'accepted.',
        'Review',
        () => context.push<void>(Routes.unsent),
      ),
      StatusKind.attention when replica?.needsRepair ?? false => (
        Mark.attention,
        'Needs attention: this copy does not match the server.',
        'Check again',
        reconnect,
      ),
      StatusKind.attention || StatusKind.locked => (
        Mark.attention,
        'Needs attention: ${failureText(error ?? '')}',
        'Try again',
        reconnect,
      ),
      StatusKind.pending => (
        Mark.waiting,
        // A browser keeps nothing once its page is closed.
        ref.watch(databaseOpenerProvider).keepsData
            ? 'Saved on this device · $waiting'
            : 'Keep this page open · $waiting',
        'Details',
        () => context.push<void>(Routes.unsent),
      ),
      StatusKind.syncing => (
        Mark.working,
        status.pending == 0 ? 'Syncing' : 'Syncing · $waiting',
        null,
        null,
      ),
      StatusKind.checking => (
        Mark.working,
        'Cached · checking connection · $last',
        null,
        null,
      ),
      StatusKind.offline => (
        Mark.offline,
        'Offline · $last. It may be out of date.',
        null,
        null,
      ),
      StatusKind.synced => (
        Mark.done,
        'Synced · ${status.lastSync == null ? '' : formatMoment(status.lastSync!)}',
        null,
        null,
      ),
    };
    return Semantics(
      container: true,
      child: Notice(mark: mark, text: text, action: label, onAction: action),
    );
  }
}
