import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account_shell.dart';
import '../../app/message_screen.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../domain/book.dart';
import '../../domain/failures.dart';
import '../../ui/status_mark.dart';
import '../../ui/theme.dart';
import '../categories/category_scope.dart';
import 'books_screen.dart';

/// Opens a book the user can currently access. As soon as access ends, the
/// content is replaced, whatever screen it is on.
class BookGate extends ConsumerWidget {
  const BookGate({super.key, required this.ledgerId, required this.builder});

  final String ledgerId;
  final Widget Function(AccountNamespace account, Book book) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AccountGate(
    builder: (context, account) {
      final books = ref.watch(booksProvider(account));
      if (books.hasError) {
        return StoreErrorScreen(account: account, error: books.error!);
      }
      final all = books.value;
      if (all == null) {
        // Only for a moment, so the ground of every page is enough.
        return const ColoredBox(
          color: HeadColors.night,
          child: SizedBox.expand(),
        );
      }
      final book = all.where((book) => book.id == ledgerId).firstOrNull;
      if (book == null) {
        return MessageScreen(
          title: 'This book is not available',
          message: 'Its owner deleted it, or you no longer have access to it.',
          actionLabel: 'Go to your books',
          onAction: () => context.go(Routes.books),
        );
      }
      // The connection to this book lives as long as one of its screens.
      final feed = ref.watch(bookFeedProvider((account, ledgerId)));
      if (feed.error case RemoteFailure(problem: RemoteProblem.denied)) {
        return MessageScreen(
          mark: Mark.attention,
          title: 'This book is locked',
          message: 'The server did not confirm your access. Unsent changes are kept.',
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(bookFeedProvider((account, ledgerId))),
        );
      }
      if (book.kind == BookKind.group) {
        ref.watch(introductionProvider((account, ledgerId)));
      }
      // Goes on for as long as the book is open. Nothing here depends on how it goes.
      ref.watch(settingsSyncProvider((account, ledgerId)).select((_) => null));
      return CategoryScope(
        categories: ref.watch(categoriesProvider((account, ledgerId))),
        child: builder(account, book),
      );
    },
  );
}
