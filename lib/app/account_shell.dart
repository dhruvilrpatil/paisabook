import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/local/account_namespace.dart';
import '../ui/app_cover.dart';
import '../ui/motion.dart';
import '../ui/status_mark.dart';
import 'account_erasure.dart';
import 'leave_guard.dart';
import 'message_screen.dart';
import 'providers.dart';

/// Gives a screen the verified account, or shows that everything is locked.
class AccountGate extends ConsumerWidget {
  const AccountGate({super.key, required this.builder});

  final Widget Function(BuildContext context, AccountNamespace account) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(accountProvider)) {
        null => const MessageScreen(
          mark: Mark.attention,
          title: 'Books are locked',
          message: 'Sign in with a verified account to open them.',
        ),
        final account => builder(context, account),
      };
}

/// Surrounds every signed-in screen and keeps the book list in
/// sync and unsent changes moving.
class AccountShell extends ConsumerStatefulWidget {
  const AccountShell({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AccountShell> createState() => _AccountShellState();
}

class _AccountShellState extends ConsumerState<AccountShell>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    askBeforeLeaving(when: false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    ref.read(resumeProvider.notifier).record();
    final account = ref.read(accountProvider);
    if (account != null) _tryUnsent(account);
    _checkAccount();
  }

  /// It may have been deleted on another device of the same person.
  void _checkAccount() =>
      unawaited(ref.read(sessionRepositoryProvider).checkAccount());

  void _tryUnsent(AccountNamespace account) =>
      ref.read(outboxWorkerProvider(account)).value?.connectionReturned();

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider);
    if (account != null) {
      ref
        ..listen(bookSyncProvider(account), (_, next) {
          // The server answered, so there is a connection again.
          if (next.hasValue && !next.hasError) _tryUnsent(account);
        })
        ..listen(outboxWorkerProvider(account), (_, _) {})
        ..listen(booksProvider(account), (before, now) {
          final hadBooks = before?.value?.isNotEmpty ?? false;
          if (hadBooks && (now.value?.isEmpty ?? false)) _checkAccount();
        });
    }
    // A browser keeps nothing, so closing the page now would lose them.
    final isUnsent =
        account != null &&
        !ref.watch(databaseOpenerProvider).keepsData &&
        (ref.watch(pendingProvider(account)).value ?? const []).any(
          (change) => change.state.isLive,
        );
    // In the middle of deleting an account is no good moment either.
    final isErasing = ref.watch(
      accountErasureProvider.select((erasure) => erasure.isRunning),
    );
    askBeforeLeaving(when: isUnsent || isErasing);
    return widget.child;
  }
}

/// Covers everything, dialogs included, while the app is in the background, so
/// the phone's app switcher never shows ledger data. Before somebody has signed in there
/// is nothing to hide.
class PrivacyCover extends ConsumerStatefulWidget {
  const PrivacyCover({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PrivacyCover> createState() => _PrivacyCoverState();
}

class _PrivacyCoverState extends ConsumerState<PrivacyCover>
    with WidgetsBindingObserver {
  bool _covered = false;

  // A browser reports “inactive” whenever its window loses focus.
  static bool get _isPhone =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isPhone) return;
    final isLeaving = state != AppLifecycleState.resumed;
    // Drawn already when a question of the phone lies over the app. Once the app is out of
    // sight it draws nothing, and the picture for the list of recent apps would show a book.
    setState(() => _covered = isLeaving && ref.read(accountProvider) != null);
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      ExcludeSemantics(excluding: _covered, child: widget.child),
      Positioned.fill(
        child: IgnorePointer(
          ignoring: !_covered,
          // There at once, because the phone takes its picture right away. It leaves softly.
          child: AnimatedSwitcher(
            duration: Duration.zero,
            reverseDuration: isStill(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            child: _covered
                ? const ExcludeSemantics(child: AppCover())
                : const SizedBox.shrink(),
          ),
        ),
      ),
    ],
  );
}
