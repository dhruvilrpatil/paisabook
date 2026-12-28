import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account_shell.dart';
import '../../app/failure_text.dart';
import '../../app/message_screen.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../data/local/local_store_exception.dart';
import '../../domain/book.dart';
import '../../sync/book_feed.dart';
import '../../ui/empty_state.dart';
import '../../ui/entrances.dart';
import '../../ui/head.dart';
import '../../ui/motion.dart';
import '../../ui/notice.dart';
import '../../ui/pill_nav.dart';
import '../../ui/skeleton.dart';
import '../../ui/status_mark.dart';
import '../auth/sign_out.dart';
import 'accounts_view.dart';
import 'book_switcher.dart';

String kindLabel(BookKind kind) => switch (kind) {
  BookKind.personal => 'Personal',
  BookKind.group => 'Group',
};

String roleLabel(MemberRole role) => switch (role) {
  MemberRole.admin => 'Owner',
  MemberRole.editor => 'Editor',
  MemberRole.viewer => 'Viewer',
};

class BooksScreen extends StatelessWidget {
  const BooksScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      AccountGate(builder: (_, account) => _BookList(account));
}

class _BookList extends ConsumerWidget {
  const _BookList(this.account);

  final AccountNamespace account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(booksProvider(account));
    if (books.hasError) {
      return StoreErrorScreen(account: account, error: books.error!);
    }
    final all = books.value;
    if (all == null) {
      return const SheetPage(
        title: 'Your books',
        maxWidth: 720,
        body: _Waiting('Opening your books…'),
      );
    }
    final sums = ref.watch(allSumsProvider(account)).value ?? const {};
    // While this page is on top. An open book has a connection of its own.
    if (ModalRoute.isCurrentOf(context) ?? true) {
      for (final book in all) {
        if (book.archived || !sums.containsKey(book.id)) continue;
        ref.listen(bookNewsProvider((account, book.id)), (_, _) {});
      }
    }
    final groups = [
      (
        'PERSONAL',
        all.where((b) => !b.archived && b.kind == BookKind.personal),
      ),
      ('GROUP', all.where((b) => !b.archived && b.kind == BookKind.group)),
      ('ARCHIVED', all.where((b) => b.archived)),
    ];
    var order = 0;
    return SheetPage(
      title: 'Your books',
      maxWidth: 720,
      actions: [
        _Checking(account),
        IconButton(
          onPressed: () => askToSignOut(context, ref, account),
          icon: const Icon(Icons.logout),
          tooltip: 'Sign out',
        ),
        const SizedBox(width: 8),
      ],
      floating: PillNav(
        actions: [
          PillAction(
            icon: Icons.group_add_outlined,
            label: 'Join a book',
            onPressed: () => context.push(Routes.join),
          ),
          PillAction(
            icon: Icons.add_circle_outline,
            label: 'New book',
            onPressed: () => context.push(Routes.newBook),
          ),
          PillAction(
            icon: Icons.account_circle_outlined,
            label: 'Your account',
            onPressed: () => context.push(Routes.account),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: PillNav.roomOf(context)),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: Column(
                    children: [_SyncNote(account), _UnsentNote(account)],
                  ),
                ),
                if (all.isEmpty)
                  _FirstBooks(account)
                else
                  const Greeting(
                    icon: Icons.library_books_outlined,
                    text:
                        'Your books are listed here. Open one to record in it.',
                  ),
                for (final (name, books) in groups)
                  if (books.isNotEmpty) ...[
                    GroupHeading(name),
                    for (final (i, book) in books.indexed) ...[
                      if (i > 0) const Divider(),
                      SpringIn(
                        key: ValueKey(book.id),
                        order: order++,
                        child: BookRow(
                          book: book,
                          sums: sums[book.id],
                          sealIsHero: true,
                          onTap: () => context.push(Routes.book(book.id)),
                        ),
                      ),
                    ],
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The list before there is one.
class _Waiting extends StatelessWidget {
  const _Waiting(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    physics: const NeverScrollableScrollPhysics(),
    child: Skeleton(
      label: label,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, 34, 24, 24),
                child: Row(
                  children: [
                    Bone.circle(52),
                    SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 10,
                        children: [Bone(width: 60), Bone(width: 210)],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Bone(width: 76),
              ),
              BoneRows(count: 4),
            ],
          ),
        ),
      ),
    ),
  );
}

/// No books on this device yet. That may only mean that the answer is still on its way, so
/// nobody is told that there are none before it is clear.
class _FirstBooks extends ConsumerStatefulWidget {
  const _FirstBooks(this.account);

  final AccountNamespace account;

  @override
  ConsumerState<_FirstBooks> createState() => _FirstBooksState();
}

class _FirstBooksState extends ConsumerState<_FirstBooks> {
  bool _isLate = false;
  late final Timer _patience;

  @override
  void initState() {
    super.initState();
    _patience = Timer(
      BookFeed.usualPatience,
      () => setState(() => _isLate = true),
    );
  }

  @override
  void dispose() {
    _patience.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(bookSyncProvider(widget.account));
    final isKnown = sync.hasValue && !sync.hasError;
    if (!isKnown && !sync.hasError && !_isLate) {
      return const _Waiting('Looking for your books…');
    }
    return Arrive(
      child: isKnown
          ? EmptyState(
              icon: Icons.menu_book_outlined,
              title: 'You have no books yet',
              text:
                  'Make one for yourself or for a group, or join a book with a '
                  'code.',
              action: 'Create your first book',
              onAction: () => context.push(Routes.newBook),
            )
          // Not the same as having none.
          : const EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'No books on this device',
              text: 'Connect to the internet to download them.',
            ),
    );
  }
}

/// Turns in the bar while the list is only a copy. Its place there is always free, so
/// nothing below it moves.
class _Checking extends ConsumerWidget {
  const _Checking(this.account);

  final AccountNamespace account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(bookSyncProvider(account));
    return SizedBox(
      width: 40,
      child: sync.hasValue || sync.hasError
          ? null
          : const Tooltip(
              message: 'Cached · checking connection',
              child: Center(child: StatusMark(Mark.working)),
            ),
    );
  }
}

/// Only takes up space while there is something to say.
class _SyncNote extends ConsumerStatefulWidget {
  const _SyncNote(this.account);

  final AccountNamespace account;

  @override
  ConsumerState<_SyncNote> createState() => _SyncNoteState();
}

class _SyncNoteState extends ConsumerState<_SyncNote> {
  Timer? _patience;
  bool _isLate = false;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  /// As long as an open book waits before it says that it is offline.
  void _wait() {
    _isLate = false;
    _patience?.cancel();
    _patience = Timer(
      BookFeed.usualPatience,
      () => setState(() => _isLate = true),
    );
  }

  @override
  void dispose() {
    _patience?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(bookSyncProvider(widget.account));
    final note = sync.hasError
        ? Notice(
            mark: Mark.attention,
            text: failureText(sync.error!),
            action: 'Try again',
            onAction: () {
              _wait();
              ref.invalidate(bookSyncProvider(widget.account));
            },
          )
        : sync.hasValue
        ? const SizedBox(width: double.infinity)
        : _isLate
        ? const Notice(
            mark: Mark.offline,
            text: 'Offline · this list may be out of date',
          )
        // The bar at the top says so.
        : const SizedBox(width: double.infinity);
    if (isStill(context)) return note;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: note,
    );
  }
}

/// Reaches refused changes even when their book can no longer be opened.
class _UnsentNote extends ConsumerWidget {
  const _UnsentNote(this.account);

  final AccountNamespace account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(pendingProvider(account)).value ?? const [];
    if (all.isEmpty) return const SizedBox.shrink();
    final failed = all.where((change) => !change.state.isLive).length;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Notice(
        mark: failed > 0 ? Mark.attention : Mark.waiting,
        text: failed > 0
            ? 'Needs attention: $failed '
                  '${failed == 1 ? 'change was' : 'changes were'} not accepted'
            : '${all.length} ${all.length == 1 ? 'change' : 'changes'} '
                  'waiting to be sent',
        action: failed > 0 ? 'Review' : 'Details',
        onAction: () => context.push(Routes.unsent),
      ),
    );
  }
}

class StoreErrorScreen extends ConsumerWidget {
  const StoreErrorScreen({
    super.key,
    required this.account,
    required this.error,
  });

  final AccountNamespace account;
  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (title, message) = _explain(error);
    return MessageScreen(
      mark: Mark.attention,
      title: title,
      message: message,
      actionLabel: 'Try again',
      onAction: () => ref.invalidate(accountDatabaseProvider(account)),
    );
  }

  static (String, String) _explain(Object error) {
    final problem = error is LocalStoreException ? error.problem : null;
    return switch (problem) {
      LocalStoreProblem.newerSchema => (
        'Update PaisaBook',
        'These books were saved by a newer version of the app. '
            'Install the latest version to open them.',
      ),
      LocalStoreProblem.keyMissing || LocalStoreProblem.wrongKeyOrCorrupt => (
        'We could not unlock your books',
        'The saved data was not changed or deleted.',
      ),
      LocalStoreProblem.migrationFailed => (
        'The update did not finish',
        'Your saved books and unsent changes are still on this device.',
      ),
      _ => (
        'We could not open your books',
        'Nothing was deleted. Check that this device has free space, '
            'then try again.',
      ),
    };
  }
}
