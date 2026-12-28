import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart'
    show
        Color,
        Curves,
        CurveTween,
        Offset,
        Page,
        SlideTransition,
        Tween,
        Widget;

import '../data/repositories/session_repository.dart';
import '../domain/book.dart' show BookKind;
import '../domain/entry_event.dart' show PaymentMode;
import '../domain/entry_filter.dart';
import '../domain/money.dart' show Direction;
import '../features/auth/account_screen.dart';
import '../features/auth/auth_screens.dart';
import '../features/auth/erase_screen.dart';
import '../features/books/book_screen.dart';
import '../features/books/books_screen.dart';
import '../features/books/distribution_screen.dart';
import '../features/books/money_screen.dart';
import '../features/books/new_book_screen.dart';
import '../features/books/manage_book_screen.dart';
import '../features/categories/categories_screen.dart';
import '../features/entries/entry_form.dart';
import '../features/entries/entry_screen.dart';
import '../features/entries/history_screen.dart';
import '../features/entries/place_welcome.dart';
import '../features/invites/invite_screen.dart';
import '../features/invites/join_screen.dart';
import '../features/members/members_screen.dart';
import '../features/sync_status/unsent_screen.dart';
import 'account_shell.dart';
import 'providers.dart';
import 'routes.dart';

export 'routes.dart';

/// The one place that decides which screen a session may see. Returns null when
/// [location] is already right.
String? redirectFor(AsyncValue<Session> session, String location) {
  final String home;
  if (session.hasError) {
    home = Routes.sessionError;
  } else {
    home = switch (session.value) {
      null => Routes.loading,
      SignedOut() => Routes.signIn,
      UnverifiedSession() => Routes.verifyEmail,
      VerifiedSession() => Routes.books,
    };
  }
  final allowed =
      location == home ||
      (home == Routes.books && location.startsWith('${Routes.books}/'));
  return allowed ? null : home;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  final router = GoRouter(
    initialLocation: Routes.loading,
    refreshListenable: refresh,
    redirect: (context, state) =>
        redirectFor(ref.read(sessionProvider), state.matchedLocation),
    routes: [
      GoRoute(path: '/', redirect: (_, _) => Routes.loading),
      GoRoute(
        path: Routes.loading,
        builder: (_, _) => const SessionLoadingScreen(),
      ),
      GoRoute(
        path: Routes.signIn,
        builder: (_, _) => const PlaceWelcome(child: SignInScreen()),
      ),
      GoRoute(
        path: Routes.verifyEmail,
        builder: (_, _) => const VerifyEmailScreen(),
      ),
      GoRoute(
        path: Routes.sessionError,
        builder: (_, _) => const SessionErrorScreen(),
      ),
      ShellRoute(
        builder: (_, _, child) =>
            AccountShell(child: PlaceWelcome(child: child)),
        routes: [
          GoRoute(
            path: Routes.books,
            builder: (_, _) => const BooksScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, state) => NewBookScreen(
                  kind:
                      BookKind.values
                          .asNameMap()[state.uri.queryParameters['kind']] ??
                      BookKind.personal,
                ),
              ),
              GoRoute(path: 'join', builder: (_, _) => const JoinScreen()),
              GoRoute(path: 'unsent', builder: (_, _) => const UnsentScreen()),
              GoRoute(
                path: 'account',
                builder: (_, _) => const AccountScreen(),
                routes: [
                  GoRoute(
                    path: 'delete',
                    builder: (_, _) => const EraseScreen(),
                  ),
                ],
              ),
              GoRoute(
                path: 'open/:ledger',
                builder: (_, state) => BookScreen(ledgerId: _ledger(state)),
                routes: [
                  GoRoute(
                    path: 'categories',
                    builder: (_, state) =>
                        CategoriesScreen(ledgerId: _ledger(state)),
                  ),
                  GoRoute(
                    path: 'distribution',
                    builder: (_, state) => DistributionScreen(
                      ledgerId: _ledger(state),
                      month: DateTime.tryParse(
                        state.uri.queryParameters['month'] ?? '',
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'history',
                    builder: (_, state) => HistoryScreen(
                      ledgerId: _ledger(state),
                      // Lost after a page reload, which then shows everything.
                      filter: state.extra is EntryFilter
                          ? state.extra! as EntryFilter
                          : const EntryFilter(),
                    ),
                  ),
                  GoRoute(
                    path: 'account/:mode',
                    builder: (_, state) => MoneyScreen(
                      ledgerId: _ledger(state),
                      mode:
                          PaymentMode.values
                              .asNameMap()[state.pathParameters['mode']] ??
                          PaymentMode.other,
                    ),
                  ),
                  GoRoute(
                    path: 'manage',
                    builder: (_, state) =>
                        ManageBookScreen(ledgerId: _ledger(state)),
                  ),
                  GoRoute(
                    path: 'new',
                    pageBuilder: (_, state) => _panel(
                      state,
                      NewEntryScreen(
                        ledgerId: _ledger(state),
                        // Lost after a page reload, which only means a blank form.
                        template: state.extra is EntryTemplate
                            ? state.extra! as EntryTemplate
                            : null,
                        direction: Direction.values
                            .asNameMap()[state.uri.queryParameters['type']],
                        mode: PaymentMode.values
                            .asNameMap()[state.uri.queryParameters['by']],
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'entry/:entry',
                    builder: (_, state) => EntryScreen(
                      ledgerId: _ledger(state),
                      entryId: state.pathParameters['entry'] ?? '',
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        pageBuilder: (_, state) => _panel(
                          state,
                          EditEntryScreen(
                            ledgerId: _ledger(state),
                            entryId: state.pathParameters['entry'] ?? '',
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'members',
                    builder: (_, state) =>
                        MembersScreen(ledgerId: _ledger(state)),
                  ),
                  GoRoute(
                    path: 'invite',
                    builder: (_, state) =>
                        InviteScreen(ledgerId: _ledger(state)),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

String _ledger(GoRouterState state) => state.pathParameters['ledger'] ?? '';

/// Something that slides up over the page it belongs to, which stays in sight.
Page<void> _panel(GoRouterState state, Widget child) => CustomTransitionPage(
  key: state.pageKey,
  opaque: false,
  barrierColor: const Color(0x4D000000),
  transitionDuration: const Duration(milliseconds: 320),
  reverseTransitionDuration: const Duration(milliseconds: 200),
  transitionsBuilder: (_, animation, _, child) => SlideTransition(
    position: animation.drive(
      Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
    ),
    child: child,
  ),
  child: child,
);
