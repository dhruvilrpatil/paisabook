import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../data/local/ledger_store.dart';
import '../../domain/book.dart';
import '../../domain/money.dart';
import '../../ui/rolling_figures.dart';
import '../../ui/theme.dart';
import 'book_photo.dart';
import 'books_screen.dart';

/// The open book and its balance, always at the top. Leads to the other books.
class BookPill extends StatelessWidget {
  const BookPill({
    super.key,
    required this.book,
    required this.balance,
    required this.onPressed,
  });

  /// Finds the balance of the book among other amounts that may be the same.
  static const balanceKey = Key('balance');

  final Book book;

  /// Null until the book has been downloaded and checked. A missing balance is
  /// never shown as zero.
  final BigInt? balance;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      hint: 'Shows your books',
      child: Material(
        color: colors.raised.withValues(alpha: 0.6),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Hero(
                  tag: 'seal ${book.id}',
                  child: BookPhoto.of(book, size: 38),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium!.copyWith(height: 1.2),
                      ),
                      if (balance case final balance?)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: RollingFigures(
                            formatRupees(balance),
                            key: balanceKey,
                            label: 'Balance ${formatRupees(balance)}',
                            style: text.bodyMedium!.copyWith(height: 1.25),
                          ),
                        )
                      else
                        Text(
                          kindLabel(book.kind),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.expand_more, size: 20, color: colors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showBookSwitcher(
  BuildContext context, {
  required AccountNamespace account,
  required String current,
}) => showModalBottomSheet<void>(
  // Not the bar it is opened from, which has the colours of the night.
  context: Navigator.of(context).context,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 520),
  builder: (_) => _Switcher(account: account, current: current),
);

class _Switcher extends ConsumerWidget {
  const _Switcher({required this.account, required this.current});

  final AccountNamespace account;
  final String current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = PaisaColors.of(context);
    final books = [
      for (final book in ref.watch(booksProvider(account)).value ?? <Book>[])
        if (!book.archived || book.id == current) book,
    ];
    final sums = ref.watch(allSumsProvider(account)).value ?? const {};
    void go(String location) {
      Navigator.pop(context);
      context.go(location);
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Semantics(
                header: true,
                child: Text(
                  'Switch book',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            for (final book in books)
              BookRow(
                book: book,
                sums: sums[book.id],
                trailing: book.id == current
                    ? Icon(
                        Icons.check,
                        color: colors.brand,
                        semanticLabel: 'open now',
                      )
                    : null,
                onTap: () => book.id == current
                    ? Navigator.pop(context)
                    : go(Routes.book(book.id)),
              ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => go(Routes.books),
              child: const Text('All books'),
            ),
          ],
        ),
      ),
    );
  }
}

/// One book in a list, with its balance.
class BookRow extends StatelessWidget {
  const BookRow({
    super.key,
    required this.book,
    required this.sums,
    required this.onTap,
    this.trailing,
    this.sealIsHero = false,
  });

  final Book book;

  /// Null while the copy on this device is not complete.
  final BookSums? sums;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool sealIsHero;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final seal = BookPhoto.of(book, size: 46);
    return Material(
      color: colors.card,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              if (sealIsHero)
                Hero(tag: 'seal ${book.id}', child: seal)
              else
                seal,
              const SizedBox(width: 14),
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.name,
                          style: text.titleLarge!.copyWith(
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        Text(
                          '${kindLabel(book.kind)} · ${roleLabel(book.role)}',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                    switch (sums) {
                      null => Text(
                        'Open to see the balance',
                        style: text.bodySmall,
                      ),
                      final sums => FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatRupees(sums.provisional.balance),
                          semanticsLabel:
                              'Balance ${formatRupees(sums.provisional.balance)}',
                          style: text.titleLarge!.copyWith(
                            fontWeight: FontWeight.w400,
                            fontFeatures: figures,
                          ),
                        ),
                      ),
                    },
                  ],
                ),
              ),
              if (trailing case final trailing?) ...[
                const SizedBox(width: 12),
                trailing,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
