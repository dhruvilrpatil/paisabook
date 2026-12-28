import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/action_state.dart';
import '../../app/failure_text.dart';
import '../../app/message_screen.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../domain/book.dart';
import '../../domain/invite.dart';
import '../../ui/head.dart';
import '../../ui/key_reveal.dart';
import '../../ui/rubber_segment.dart';
import '../../ui/skeleton.dart';
import '../../ui/status_mark.dart';
import '../../ui/theme.dart';
import '../books/book_gate.dart';
import '../entries/entry_labels.dart' show formatMoment;

class InviteScreen extends StatelessWidget {
  const InviteScreen({super.key, required this.ledgerId});

  final String ledgerId;

  @override
  Widget build(BuildContext context) => BookGate(
    ledgerId: ledgerId,
    builder: (account, book) => book.canManageMembers
        ? _Invite(account, book)
        : book.isOwner && book.kind == BookKind.personal
        ? MessageScreen(
            title: 'This book is only for you',
            message:
                'A personal book is never shared. To share entries with '
                'others, make a new book of the kind “Group”, and invite them '
                'to it.',
            actionLabel: 'New group book',
            onAction: () => context.push(Routes.newGroup),
          )
        : const MessageScreen(
            title: 'Invitation code',
            message: 'Only the owner of an open group can invite people.',
          ),
  );
}

class _Invite extends ConsumerStatefulWidget {
  const _Invite(this.account, this.book);

  final AccountNamespace account;
  final Book book;

  @override
  ConsumerState<_Invite> createState() => _InviteState();
}

class _InviteState extends ConsumerState<_Invite> with ActionState<_Invite> {
  int _hours = defaultInviteLifetime;

  Future<void> _issue(InviteStatus current) async {
    if (current.isLive(DateTime.now()) &&
        !await confirm(
          context,
          title: 'Replace this code?',
          message:
              'The current code stops working right away. '
              'People who already joined stay in the book.',
          action: 'Replace',
        )) {
      return;
    }
    if (!mounted) return;
    await run(
      () => ref
          .read(inviteRepositoryProvider(widget.account))
          .issue(widget.book.id, hours: _hours, current: current),
    );
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) showNote('Code copied.');
  }

  @override
  Widget build(BuildContext context) {
    final key = (widget.account, widget.book.id);
    final status = ref.watch(inviteStatusProvider(key));
    if (status.hasError) {
      return MessageScreen(
        mark: Mark.attention,
        title: 'We could not load the invitation',
        message: failureText(status.error!),
        actionLabel: 'Try again',
        onAction: () => ref.invalidate(inviteStatusProvider(key)),
      );
    }
    final invite = status.value;
    if (invite == null) {
      return const SheetPage(
        title: 'Invitation code',
        body: FormPage(
          children: [
            Skeleton(
              label: 'Loading…',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Bone(height: 62, radius: 20),
                  SizedBox(height: 32),
                  Bone(height: 48, radius: 14),
                  SizedBox(height: 24),
                  Bone(height: 54, radius: 14),
                ],
              ),
            ),
            SizedBox(height: 16),
            Text('Connect to manage codes.', textAlign: TextAlign.center),
          ],
        ),
      );
    }
    final text = Theme.of(context).textTheme;
    return SheetPage(
      title: 'Invitation code',
      body: FormPage(
        children: [
          PaisaCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _current(context, invite),
            ),
          ),
          const SizedBox(height: 28),
          Text('A new code works for', style: text.titleSmall),
          const SizedBox(height: 10),
          RubberSegment<int>(
            label: 'A new code works for',
            value: _hours,
            options: {
              for (final hours in inviteLifetimes) hours: '${hours ~/ 24} days',
            },
            onChanged: busy
                ? null
                : (chosen) => setState(() => _hours = chosen),
          ),
          problemText(),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: busy || waitSeconds > 0 ? null : () => _issue(invite),
            child: Text(
              busy
                  ? 'Please wait…'
                  : invite.exists
                  ? 'Replace code'
                  : 'Create code',
            ),
          ),
          if (invite.exists) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: busy
                  ? null
                  : () => run(
                      () => ref
                          .read(inviteRepositoryProvider(widget.account))
                          .revoke(widget.book.id),
                    ),
              child: const Text('Turn off this code'),
            ),
          ],
          const SizedBox(height: 32),
          Text('How to share this book', style: text.titleSmall),
          const SizedBox(height: 10),
          for (final (i, step) in _steps.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${i + 1}.', style: text.bodyMedium),
                  const SizedBox(width: 10),
                  Expanded(child: Text(step, style: text.bodyMedium)),
                ],
              ),
            ),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: () => context.push(Routes.members(widget.book.id)),
            icon: const Icon(Icons.group_outlined),
            label: const Text('Members'),
          ),
        ],
      ),
    );
  }

  static const _steps = [
    'Create a code and send it to the other person.',
    'They press “Join a book” in their own app and enter the code.',
    'At first they can only look. Make them an editor under “Members”, and they '
        'can add entries too.',
  ];

  List<Widget> _current(BuildContext context, InviteStatus invite) {
    if (!invite.exists) return const [Text('There is no code yet.')];
    if (!invite.isLive(DateTime.now())) {
      return const [Text('The last code has expired.')];
    }
    return [
      KeyReveal(
        value: invite.code,
        alphabet: inviteAlphabet,
        onCopy: () => _copy(invite.code),
      ),
      const SizedBox(height: 14),
      Text('Works until ${formatMoment(invite.expiresAt!.toLocal())}'),
      const SizedBox(height: 6),
      Text(
        'Anyone with this code can join as a viewer, so share it only with '
        'people you want in this book.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
  }
}
