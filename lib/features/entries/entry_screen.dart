import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/action_state.dart';
import '../../app/message_screen.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../data/local/ledger_store.dart';
import '../../domain/book.dart';
import '../../domain/entry_event.dart';
import '../../domain/money.dart';
import '../../domain/person.dart';
import '../../domain/reducer.dart';
import '../../ui/head.dart';
import '../../ui/rolling_figures.dart';
import '../../ui/skeleton.dart';
import '../../ui/status_mark.dart';
import '../../ui/theme.dart';
import '../books/book_gate.dart';
import '../members/person_picture.dart';
import 'entry_actions.dart';
import 'entry_form.dart';
import 'entry_labels.dart';
import 'place_line.dart';
import 'timeline.dart' show CategoryBadge;

class EntryScreen extends StatelessWidget {
  const EntryScreen({super.key, required this.ledgerId, required this.entryId});

  final String ledgerId;
  final String entryId;

  @override
  Widget build(BuildContext context) => BookGate(
    ledgerId: ledgerId,
    builder: (account, book) => Consumer(
      builder: (_, ref, _) {
        final detail = ref.watch(entryProvider((account, ledgerId, entryId)));
        if (detail.hasError) {
          return const MessageScreen(
            mark: Mark.attention,
            title: 'Entry',
            message:
                'The history of this entry does not fit together. Connect so '
                'this book can be checked.',
          );
        }
        if (!detail.hasValue) {
          return const SheetPage(
            title: 'Entry',
            body: FormPage(
              children: [
                Skeleton(
                  label: 'Opening…',
                  child: Bone(height: 320, radius: 20),
                ),
              ],
            ),
          );
        }
        return switch (detail.value) {
          null => const MessageScreen(
            title: 'Entry',
            message: 'This entry is not available.',
          ),
          final value => _Detail(account, book, value),
        };
      },
    ),
  );
}

class _Detail extends ConsumerStatefulWidget {
  const _Detail(this.account, this.book, this.detail);

  final AccountNamespace account;
  final Book book;
  final EntryDetail detail;

  @override
  ConsumerState<_Detail> createState() => _DetailState();
}

class _DetailState extends ConsumerState<_Detail> with ActionState<_Detail> {
  EntryState get _state => widget.detail.state;

  Future<void> _save(EventKind kind, EntryPatch patch) => run(
    () => saveEntryEvent(
      ref,
      widget.account,
      widget.book.id,
      changeTo(_state, kind, patch, by: widget.account.uid),
    ),
  );

  Future<void> _askToDelete() async {
    if (await confirmDelete(context) && mounted) {
      await _save(EventKind.delete, EntryPatch.empty);
    }
  }

  Future<void> _useAgain(EntryPatch patch) async {
    final changed = patch.changedFrom(_state.values);
    if (changed.isEmpty) return;
    if (!await confirm(
      context,
      title: 'Use these values again?',
      message: [
        for (final field in changed.fields)
          '${fieldLabel(field)}: ${fieldValue(changed, field)}',
      ].join('\n'),
      action: 'Use them',
    )) {
      return;
    }
    if (mounted) await _save(EventKind.edit, changed);
  }

  @override
  Widget build(BuildContext context) {
    final canWrite =
        widget.book.role != MemberRole.viewer && !widget.book.archived;
    final canChange = canWrite && !_state.isDeleted;
    final text = Theme.of(context).textTheme;
    final people = widget.book.kind == BookKind.personal
        ? const <String, Person>{}
        : ref.watch(peopleProvider((widget.account, widget.book.id)));
    return SheetPage(
      title: 'Entry',
      actions: [
        if (canChange)
          IconButton(
            onPressed: busy
                ? null
                : () => context.push(
                    Routes.editEntry(widget.book.id, _state.entryId),
                  ),
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit',
          ),
      ],
      body: FormPage(
        children: [
          _receipt(context),
          if (_state.isDeleted) ...[
            const SizedBox(height: 16),
            const Text('Deleted. It does not count towards the balance.'),
            if (canWrite)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => context.push(
                    Routes.newEntry(widget.book.id),
                    extra: EntryTemplate(_state.values),
                  ),
                  child: const Text('Copy to a new entry'),
                ),
              ),
          ],
          problemText(),
          const SizedBox(height: 28),
          Semantics(
            header: true,
            child: Text('History', style: text.titleLarge),
          ),
          const SizedBox(height: 12),
          for (final line in widget.detail.history.reversed)
            _line(line, people, canChange: canChange),
          if (canChange) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: PaisaColors.of(context).attention,
              ),
              onPressed: busy ? null : _askToDelete,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete entry'),
            ),
          ],
        ],
      ),
    );
  }

  /// The entry as it is now, laid out like a receipt.
  Widget _receipt(BuildContext context) {
    final values = _state.values;
    final money = values.money!;
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    return PaisaCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CategoryBadge(values.category!, money.direction, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      categoryLabel(values.category!),
                      style: text.titleLarge,
                    ),
                    Text(
                      directionLabel(money.direction),
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: RollingFigures(
                signedAmount(money),
                style: text.displaySmall!.copyWith(
                  color: _state.isDeleted
                      ? colors.muted
                      : money.direction == Direction.credit
                      ? colors.income
                      : colors.expense,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final field in const [
            EntryField.occurredAt,
            EntryField.paymentMode,
            EntryField.note,
          ])
            _detail(fieldLabel(field), fieldValue(values, field), text),
          if (values.place case final place?)
            PlaceOfEntry(place)
          else
            NoPlaceOfEntry(widget.account, widget.book, _state),
        ],
      ),
    );
  }

  static Widget _detail(String label, String value, TextTheme text) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.bodySmall),
          Text(value, style: text.bodyLarge),
        ],
      ),
    ),
  );

  Widget _line(
    HistoryLine line,
    Map<String, Person> people, {
    required bool canChange,
  }) {
    final event = line.event;
    final text = Theme.of(context).textTheme;
    final who = event.updatedBy == widget.account.uid
        ? 'You'
        : memberName(event.updatedBy, people);
    final what = switch (event.kind) {
      EventKind.create => 'added this entry',
      EventKind.edit when event.patch.withoutPlace.isEmpty => 'added the place',
      EventKind.edit => 'changed it',
      EventKind.delete => 'deleted it',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PersonPicture(
            event.updatedBy,
            people[event.updatedBy]?.avatar,
            size: 40,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$who $what', style: text.titleMedium),
                Text(
                  event.updatedAt == null
                      ? 'Not sent yet'
                      : formatMoment(event.updatedAt!.toLocal()),
                  style: text.bodySmall,
                ),
                const SizedBox(height: 4),
                for (final field in event.patch.fields)
                  Text(
                    '${fieldLabel(field)}: ${fieldValue(event.patch, field)}'
                    '${line.replaced.contains(field) ? ' (replaced later)' : ''}',
                  ),
                if (line.competed)
                  _remark(
                    'Someone else changed the same version. The change that '
                    'reached the server last counts.',
                  ),
                if (line.hiddenByDelete)
                  _remark('Made without knowing the entry was deleted.'),
                if (canChange &&
                    line.replaced.any((field) => field != EntryField.place))
                  TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: busy
                        ? null
                        : () => _useAgain(event.patch.withoutPlace),
                    child: const Text('Use these values again'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _remark(String text) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall!
          .copyWith(color: PaisaColors.of(context).waiting),
    ),
  );
}
