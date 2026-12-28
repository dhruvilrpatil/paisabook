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
import '../../domain/person.dart';
import '../../ui/empty_state.dart';
import '../../ui/head.dart';
import '../../ui/skeleton.dart';
import '../../ui/status_mark.dart';
import '../../ui/theme.dart';
import '../books/book_gate.dart';
import '../books/books_screen.dart';
import 'person_picture.dart';

class MembersScreen extends StatelessWidget {
  const MembersScreen({super.key, required this.ledgerId});

  final String ledgerId;

  @override
  Widget build(BuildContext context) => BookGate(
    ledgerId: ledgerId,
    builder: (account, book) => book.kind == BookKind.group
        ? _Members(account, book)
        : const MessageScreen(
            title: 'Members',
            message: 'A personal book is only for you.',
          ),
  );
}

class _Members extends ConsumerStatefulWidget {
  const _Members(this.account, this.book);

  final AccountNamespace account;
  final Book book;

  @override
  ConsumerState<_Members> createState() => _MembersState();
}

enum _Change { makeEditor, makeViewer, suspend, restore }

class _MembersState extends ConsumerState<_Members> with ActionState<_Members> {
  Future<void> _apply(Member member, _Change change) async {
    if (change == _Change.suspend &&
        !await confirm(
          context,
          title: 'Suspend this member?',
          message:
              'They lose access to this book and cannot rejoin with a code. '
              'Entries they added stay. You can restore them later.',
          action: 'Suspend',
          isSerious: true,
        )) {
      return;
    }
    if (!mounted) return;
    final (role, active) = switch (change) {
      _Change.makeEditor => (MemberRole.editor, true),
      // Restoring never brings back an earlier editor role by accident.
      _Change.makeViewer || _Change.restore => (MemberRole.viewer, true),
      _Change.suspend => (member.role, false),
    };
    await run(
      () => ref
          .read(ledgerRepositoryProvider(widget.account))
          .updateMember(widget.book.id, member.uid, role: role, active: active),
    );
  }

  @override
  Widget build(BuildContext context) {
    final key = (widget.account, widget.book.id);
    final members = ref.watch(membersProvider(key));
    if (members.hasError) {
      return MessageScreen(
        mark: Mark.attention,
        title: 'We could not load the members',
        message: failureText(members.error!),
        actionLabel: 'Try again',
        onAction: () => ref.invalidate(membersProvider(key)),
      );
    }
    final rows = members.value;
    final people = ref.watch(peopleProvider(key));
    if (rows == null) {
      return const SheetPage(
        title: 'Members',
        body: FormPage(
          children: [
            Skeleton(
              label: 'Loading…',
              child: PaisaCard(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: BoneRows(
                  count: 3,
                  picture: 44,
                  hasAmount: false,
                  space: 16,
                  hasLines: false,
                ),
              ),
            ),
            SizedBox(height: 16),
            Text('Connect to see the members.', textAlign: TextAlign.center),
          ],
        ),
      );
    }
    return SheetPage(
      title: 'Members',
      body: FormPage(
        children: [
          if (widget.book.isOwner && widget.book.archived)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text('Reopen this book to change its members.'),
            ),
          PaisaCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [for (final row in rows) _tile(row, people)],
            ),
          ),
          problemText(),
          if (rows.length == 1 && widget.book.canManageMembers)
            EmptyState(
              icon: Icons.group_add_outlined,
              title: 'Only you so far',
              text: 'Send a code to share this book with others.',
              action: 'Invite someone',
              onAction: () => context.push(Routes.invite(widget.book.id)),
            ),
        ],
      ),
    );
  }

  Widget _tile(Member member, Map<String, Person> people) {
    final name = memberName(member.uid, people);
    final isMe = member.uid == widget.account.uid;
    final canChange = widget.book.canManageMembers && !isMe && !busy;
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      leading: PersonPicture(
        member.uid,
        people[member.uid]?.avatar,
        faded: !member.active,
      ),
      title: Text(
        !isMe
            ? name
            : people.containsKey(member.uid)
            ? '$name (you)'
            : 'You',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(member.active ? roleLabel(member.role) : 'Suspended'),
      trailing: isMe || !widget.book.isOwner
          ? null
          : PopupMenuButton<_Change>(
              enabled: canChange,
              tooltip: 'Change $name',
              onSelected: (change) => _apply(member, change),
              itemBuilder: (_) => [
                if (!member.active)
                  const PopupMenuItem(
                    value: _Change.restore,
                    child: Text('Restore as viewer'),
                  )
                else ...[
                  if (member.role == MemberRole.viewer)
                    const PopupMenuItem(
                      value: _Change.makeEditor,
                      child: Text('Make editor'),
                    )
                  else
                    const PopupMenuItem(
                      value: _Change.makeViewer,
                      child: Text('Make viewer'),
                    ),
                  const PopupMenuItem(
                    value: _Change.suspend,
                    child: Text('Suspend'),
                  ),
                ],
              ],
            ),
    );
  }
}
