import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../domain/book.dart';
import '../../ui/entrances.dart';
import '../../ui/aurora.dart';
import '../../ui/theme.dart';
import '../auth/sign_out.dart';
import 'book_photo.dart';
import 'books_screen.dart';

/// Everything that is not recording or looking at entries. Its lines come in one
/// after another. After React Bits' Staggered Menu.
class BookMenu extends ConsumerWidget {
  const BookMenu({super.key, required this.account, required this.book});

  final AccountNamespace account;
  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unsent =
        (ref.watch(pendingProvider(account)).value ?? const []).length;
    void open(String location) {
      Navigator.pop(context);
      context.push(location);
    }

    final lines = [
      (
        Icons.library_books_outlined,
        'Your books',
        () {
          Navigator.pop(context);
          context.go(Routes.books);
        },
      ),
      (
        Icons.sell_outlined,
        'Categories',
        () => open(Routes.categories(book.id)),
      ),
      (
        Icons.group_add_outlined,
        'Join a book with a code',
        () => open(Routes.join),
      ),
      if (book.kind == BookKind.group)
        (Icons.group_outlined, 'Members', () => open(Routes.members(book.id))),
      // For a personal book the page says how to get one that can be shared.
      if (book.canManageMembers ||
          book.isOwner && book.kind == BookKind.personal)
        (
          Icons.key_outlined,
          'Invite someone',
          () => open(Routes.invite(book.id)),
        ),
      if (book.isOwner)
        (
          Icons.settings_outlined,
          'Manage book',
          () => open(Routes.manage(book.id)),
        ),
      (
        Icons.schedule,
        unsent == 0 ? 'Unsent changes' : 'Unsent changes ($unsent)',
        () => open(Routes.unsent),
      ),
      (Icons.logout, 'Sign out', () => askToSignOut(context, ref, account)),
    ];
    return Drawer(
      backgroundColor: HeadColors.night,
      width: 304,
      child: OnHead(
        child: Builder(
          builder: (context) => Stack(
            children: [
              const Positioned.fill(child: Aurora()),
              SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BookPhoto.of(book, size: 72),
                            const SizedBox(height: 14),
                            Text(
                              book.name,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(
                              [
                                kindLabel(book.kind),
                                roleLabel(book.role),
                                if (book.archived) 'Archived',
                              ].join(' · '),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      for (final (i, (icon, title, onTap)) in lines.indexed)
                        SpringIn(
                          order: i,
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 4,
                            ),
                            leading: Icon(icon),
                            title: Text(title),
                            onTap: onTap,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
