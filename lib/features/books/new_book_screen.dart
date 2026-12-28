import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account_shell.dart';
import '../../app/action_state.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../domain/book.dart';
import '../../ui/engraving.dart';
import '../../ui/head.dart';
import '../../ui/motion.dart';
import '../../ui/theme.dart';
import 'books_screen.dart';

String? validateBookName(String? value) =>
    normalizeBookName(value ?? '') == null
    ? 'Enter a name of 1 to $maxBookNameLength characters.'
    : null;

class NewBookScreen extends StatelessWidget {
  const NewBookScreen({super.key, this.kind = BookKind.personal});

  /// Chosen at first.
  final BookKind kind;

  @override
  Widget build(BuildContext context) =>
      AccountGate(builder: (_, account) => _NewBookForm(account, kind));
}

class _NewBookForm extends ConsumerStatefulWidget {
  const _NewBookForm(this.account, this.kind);

  final AccountNamespace account;
  final BookKind kind;

  @override
  ConsumerState<_NewBookForm> createState() => _NewBookFormState();
}

class _NewBookFormState extends ConsumerState<_NewBookForm>
    with ActionState<_NewBookForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  late BookKind _kind = widget.kind;

  /// Kept for the life of this form, so a retry cannot make a second book.
  final String _id = newRandomId();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!checkForm(_form)) return;
    final created = await run(
      () => ref
          .read(ledgerRepositoryProvider(widget.account))
          .create(BookDraft(id: _id, name: _name.text, kind: _kind)),
    );
    if (created && mounted) context.go(Routes.books);
  }

  @override
  Widget build(BuildContext context) => SheetPage(
    title: 'New book',
    body: Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      child: FormPage(
        children: [
          Row(
            children: [
              Seal(_id, size: 72),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  'Every book gets its own pattern, so you can tell them apart. '
                  'You can choose a photo later, under “Manage book”.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _name,
            enabled: !busy,
            maxLength: maxBookNameLength,
            validator: validateBookName,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          const SizedBox(height: 12),
          RadioGroup<BookKind>(
            groupValue: _kind,
            onChanged: (kind) {
              if (!busy && kind != null) setState(() => _kind = kind);
            },
            child: Column(
              children: [
                for (final kind in BookKind.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _kindCard(context, kind),
                  ),
              ],
            ),
          ),
          problemText(),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: busy ? null : _create,
            child: Text(busy ? 'Creating…' : 'Create book'),
          ),
        ],
      ),
    ),
  );

  Widget _kindCard(BuildContext context, BookKind kind) {
    final colors = PaisaColors.of(context);
    final chosen = kind == _kind;
    return AnimatedContainer(
      duration: isStill(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: chosen ? colors.brandSoft : colors.card,
        borderRadius: cardRadius,
        border: Border.all(color: chosen ? colors.brand : colors.line),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: RadioListTile(
          value: kind,
          title: Text(kindLabel(kind)),
          subtitle: Text(
            kind == BookKind.personal
                ? 'Only you can see it. It can never be shared.'
                : 'You can invite others and choose who can edit.',
          ),
        ),
      ),
    );
  }
}
