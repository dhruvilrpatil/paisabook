import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account_erasure.dart';
import '../../app/account_shell.dart';
import '../../app/action_state.dart';
import '../../app/failure_text.dart';
import '../../app/providers.dart';
import '../../data/local/account_namespace.dart';
import '../../domain/book.dart';
import '../../ui/head.dart';
import '../../ui/status_mark.dart';
import '../../ui/theme.dart';

/// Deletes the account of somebody with everything that is theirs. It says before what that
/// is, and wants a word to be typed.
class EraseScreen extends StatelessWidget {
  const EraseScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      AccountGate(builder: (_, account) => _Erase(account));
}

class _Erase extends ConsumerStatefulWidget {
  const _Erase(this.account);

  final AccountNamespace account;

  @override
  ConsumerState<_Erase> createState() => _EraseState();
}

class _EraseState extends ConsumerState<_Erase> with ActionState<_Erase> {
  final _word = TextEditingController();
  final _password = TextEditingController();
  bool _readable = false;

  @override
  void dispose() {
    _word.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _isMeant => _word.text.trim().toLowerCase() == 'confirm';

  bool get _usesGoogle => ref.read(profileProvider)?.usesGoogle ?? false;

  Future<void> _erase() async {
    FocusScope.of(context).unfocus();
    final sessions = ref.read(sessionRepositoryProvider);
    final asTest = ref.read(testConfirmationProvider);
    final erasure = ref.read(accountErasureProvider.notifier);
    var isConfirmed = false;
    // Before anything is deleted. Nobody can do this with a phone that lay around.
    await run(() async {
      if (_usesGoogle && asTest != null) {
        await asTest();
        isConfirmed = true;
      } else {
        isConfirmed = await sessions.confirmIdentity(
          password: _usesGoogle ? null : _password.text,
        );
      }
    });
    if (isConfirmed && mounted) await erasure.start(widget.account);
  }

  @override
  Widget build(BuildContext context) {
    final erasure = ref.watch(accountErasureProvider);
    return PopScope(
      canPop: !busy && !erasure.isRunning,
      child: SheetPage(
        title: 'Delete account',
        body: switch (erasure.step) {
          final step? => _Progress(step),
          null => _question(context, erasure),
        },
      ),
    );
  }

  Widget _question(BuildContext context, ErasureState erasure) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final usesGoogle = ref.watch(profileProvider)?.usesGoogle ?? false;
    final canErase =
        !busy && _isMeant && (usesGoogle || _password.text.isNotEmpty);
    return FormPage(
      children: [
        Semantics(
          header: true,
          child: Text('This is deleted for good', style: text.titleMedium),
        ),
        const SizedBox(height: 10),
        _Listed(widget.account),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const StatusMark(Mark.attention),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'It cannot be undone. Nobody can bring it back.',
                style: TextStyle(color: colors.attention),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        TextField(
          key: const Key('erase-word'),
          controller: _word,
          enabled: !busy,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: usesGoogle
              ? TextInputAction.done
              : TextInputAction.next,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Type confirm',
            helperText: 'Type the word confirm to go on.',
          ),
        ),
        const SizedBox(height: 16),
        if (usesGoogle)
          Text('Google then asks once more who you are.', style: text.bodySmall)
        else
          TextField(
            key: const Key('erase-password'),
            controller: _password,
            enabled: !busy,
            obscureText: !_readable,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => canErase ? _erase() : null,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(
              labelText: 'Your password',
              suffixIcon: IconButton(
                onPressed: () => setState(() => _readable = !_readable),
                icon: Icon(
                  _readable
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                tooltip: _readable ? 'Hide password' : 'Show password',
              ),
            ),
          ),
        if (problem != null)
          problemText()
        else if (_stopped(erasure) case final words?) ...[
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: Text(words, style: TextStyle(color: colors.attention)),
          ),
        ],
        const SizedBox(height: 24),
        FilledButton(
          key: const Key('erase'),
          style: FilledButton.styleFrom(
            backgroundColor: colors.attention,
            foregroundColor: colors.page,
          ),
          onPressed: canErase ? _erase : null,
          child: Text(busy ? 'Please wait…' : 'Delete my account and data'),
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: busy ? null : () => context.pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  /// Why it stopped the last time, and that it can go on.
  static String? _stopped(ErasureState erasure) => switch (erasure.failure) {
    null => null,
    final failure when erasure.isOnlyAccountLeft =>
      '${failureText(failure)} Your books and data are deleted. Only the '
          'account itself is left. Press the button once more.',
    final failure =>
      '${failureText(failure)} Not everything is deleted yet. Press the '
          'button once more to go on.',
  };
}

/// What goes, and what stays.
class _Listed extends ConsumerWidget {
  const _Listed(this.account);

  final AccountNamespace account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(booksProvider(account)).value ?? const <Book>[];
    final unsent =
        (ref.watch(pendingProvider(account)).value ?? const []).length;
    final email = ref.watch(profileProvider)?.email;
    final own = [
      for (final book in books)
        if (book.isOwner) book,
    ];
    final shared = [
      for (final book in own)
        if (book.kind == BookKind.group) book,
    ];
    final joined = [
      for (final book in books)
        if (!book.isOwner) book,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaisaCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              _Line(
                Icons.person_off_outlined,
                'Your account',
                [?email, 'with your username and picture'].join(', '),
              ),
              if (own.isNotEmpty)
                _Line(
                  Icons.library_books_outlined,
                  own.length == 1
                      ? 'The book you created, with every entry in it'
                      : 'The ${own.length} books you created, with every '
                            'entry in them',
                  _names(own),
                ),
              if (shared.isNotEmpty)
                _Line(
                  Icons.group_off_outlined,
                  'Gone for all members too',
                  '${_names(shared)}. '
                      '${shared.length == 1 ? 'It disappears' : 'They disappear'}'
                      ' for everybody you shared '
                      '${shared.length == 1 ? 'it' : 'them'} with.',
                ),
              _Line(
                Icons.phonelink_erase_outlined,
                'The copy on this device',
                switch (unsent) {
                  0 => 'Nothing of this account stays on it',
                  1 => 'With 1 change that was not sent yet',
                  _ => 'With $unsent changes that were not sent yet',
                },
              ),
            ],
          ),
        ),
        if (joined.isNotEmpty) ...[
          const SizedBox(height: 20),
          Semantics(
            header: true,
            child: Text(
              'This stays',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 10),
          PaisaCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: _Line(
              Icons.receipt_long_outlined,
              'Your entries in books of others',
              '${_names(joined)}. The sums there would be wrong without them. '
                  'Your name is taken off.',
            ),
          ),
        ],
      ],
    );
  }

  static String _names(List<Book> books) =>
      books.map((book) => book.name).join(', ');
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.title, this.words);

  final IconData icon;
  final String title;
  final String words;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(words),
  );
}

class _Progress extends StatelessWidget {
  const _Progress(this.step);

  final ({String? book, int done, int total}) step;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return FormPage(
      children: [
        const SizedBox(height: 32),
        const Center(child: StatusMark(Mark.working, size: 48)),
        const SizedBox(height: 24),
        Semantics(
          liveRegion: true,
          child: Text(
            switch (step.book) {
              final book? => 'Deleting “$book”…',
              null => 'Deleting your account…',
            },
            style: text.titleLarge,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 20),
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: step.done / step.total,
            minHeight: 6,
            borderRadius: const BorderRadius.all(Radius.circular(3)),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Keep PaisaBook open. This can take a minute.',
          style: text.bodyMedium,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
