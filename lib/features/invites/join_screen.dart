import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account_shell.dart';
import '../../app/action_state.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../domain/invite.dart';
import '../../ui/code_slots.dart';
import '../../ui/head.dart';

class JoinScreen extends StatelessWidget {
  const JoinScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      AccountGate(builder: (_, account) => _JoinForm(account));
}

class _JoinForm extends ConsumerStatefulWidget {
  const _JoinForm(this.account);

  final AccountNamespace account;

  @override
  ConsumerState<_JoinForm> createState() => _JoinFormState();
}

class _JoinFormState extends ConsumerState<_JoinForm>
    with ActionState<_JoinForm> {
  static const _rule =
      'Codes have 8 letters and numbers, and never use I, O, 0 or 1.';

  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    if (!checkForm(_form)) return;
    late JoinResult result;
    final joined = await run(
      () async => result = await ref
          .read(inviteRepositoryProvider(widget.account))
          .join(_code.text),
    );
    if (!joined || !mounted) return;
    // At once, so that nobody sees a stranger. Opening the book would do it as well.
    if (ref.read(meProvider(widget.account)) case final me?) {
      introduceTo(ref, widget.account, result.ledgerId, me);
    }
    showNote(
      result.alreadyMember
          ? 'You are already in this book.'
          : 'You joined as a viewer. The owner can make you an editor.',
    );
    context.go(Routes.books);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider(widget.account));
    return SheetPage(
      title: 'Join a book',
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: FormPage(
          children: [
            const Text(
              'Enter the 8-character code from the owner of the book.',
            ),
            const SizedBox(height: 24),
            CodeSlots(
              controller: _code,
              length: inviteLength,
              alphabet: inviteAlphabet,
              label: 'Code',
              enabled: !busy,
              // Checked here so a typing mistake does not cost a minute's wait.
              wrongCharacter: _rule,
              validator: (value) =>
                  normalizeInviteCode(value ?? '') == null ? _rule : null,
              onSubmitted: _join,
            ),
            if (me != null) ...[
              const SizedBox(height: 16),
              Text(
                'The members will see you as “${me.name}”. You can change that '
                'under “Your account”.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            problemText(),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy || waitSeconds > 0 ? null : _join,
              child: Text(busy ? 'Joining…' : 'Join'),
            ),
          ],
        ),
      ),
    );
  }
}
