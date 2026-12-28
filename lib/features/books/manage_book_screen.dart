import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/action_state.dart';
import '../../app/failure_text.dart';
import '../../app/message_screen.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../data/photo/small_photo.dart';
import '../../domain/book.dart';
import '../../domain/book_picture.dart';
import '../../domain/failures.dart';
import '../../ui/head.dart';
import '../../ui/theme.dart';
import 'book_gate.dart';
import 'book_photo.dart';
import 'books_screen.dart';
import 'new_book_screen.dart';
import 'photo_sheet.dart';

class ManageBookScreen extends StatelessWidget {
  const ManageBookScreen({super.key, required this.ledgerId});

  final String ledgerId;

  @override
  Widget build(BuildContext context) => BookGate(
    ledgerId: ledgerId,
    builder: (account, book) => book.isOwner
        ? _BookPage(account, book)
        : const MessageScreen(
            title: 'Manage book',
            message: 'Only the owner can manage a book.',
          ),
  );
}

class _BookPage extends ConsumerStatefulWidget {
  const _BookPage(this.account, this.book);

  final AccountNamespace account;
  final Book book;

  @override
  ConsumerState<_BookPage> createState() => _BookPageState();
}

class _BookPageState extends ConsumerState<_BookPage>
    with ActionState<_BookPage> {
  bool _isSendingPhoto = false;

  Future<void> _changePhoto() async {
    final source = ref.read(photoSourceProvider);
    final choice = await askForPhoto(
      context,
      widget.book,
      offersOwn: source != null,
    );
    if (choice == null || !mounted) return;
    var picture = choice.picture;
    Uint8List? file;
    if (choice.isOwn) {
      // The page stays usable meanwhile. Not every browser says when nobody chose one.
      try {
        file = await source!();
      } on PhotoFailure catch (failure) {
        if (mounted) setState(() => problem = failureText(failure));
        return;
      }
      if (file == null || !mounted) return;
    } else if (picture == widget.book.picture) {
      return;
    }
    _isSendingPhoto = true;
    final changed = await run(() async {
      if (file case final file?) picture = PhotoPicture(await smallPhoto(file));
      await ref
          .read(ledgerRepositoryProvider(widget.account))
          .setPicture(widget.book.id, picture);
    });
    if (!mounted) return;
    setState(() => _isSendingPhoto = false);
    if (changed) showNote('Photo changed.');
  }

  Future<void> _rename() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(widget.book.name),
    );
    if (name == null || !mounted) return;
    await run(
      () => ref
          .read(ledgerRepositoryProvider(widget.account))
          .rename(widget.book.id, name),
    );
  }

  Future<void> _setArchived(bool archived) async {
    if (archived &&
        !await confirm(
          context,
          title: 'Archive this book?',
          message:
              'Everyone can still read it, but nobody can add or change '
              'anything. Any invitation code stops working. You can reopen the '
              'book later.',
          action: 'Archive',
        )) {
      return;
    }
    if (!mounted) return;
    await run(
      () => ref
          .read(ledgerRepositoryProvider(widget.account))
          .setArchived(widget.book.id, archived: archived),
    );
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    return SheetPage(
      title: 'Manage book',
      body: FormPage(
        children: [
          Row(
            children: [
              _photo(book),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      [
                        kindLabel(book.kind),
                        if (book.archived) 'Archived',
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          problemText(),
          const SizedBox(height: 24),
          PaisaCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                if (book.kind == BookKind.group && !book.archived)
                  _choice(
                    Icons.key_outlined,
                    'Invitation code',
                    () => context.push(Routes.invite(book.id)),
                  ),
                if (book.kind == BookKind.group)
                  _choice(
                    Icons.group_outlined,
                    'Members',
                    () => context.push(Routes.members(book.id)),
                  ),
                _choice(
                  Icons.photo_camera_outlined,
                  'Change photo',
                  _changePhoto,
                ),
                _choice(Icons.edit_outlined, 'Rename', _rename),
                _choice(
                  book.archived
                      ? Icons.unarchive_outlined
                      : Icons.archive_outlined,
                  book.archived ? 'Reopen' : 'Archive',
                  () => _setArchived(!book.archived),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Touching the photo changes it as well. A screen reader finds that in the list.
  Widget _photo(Book book) {
    final colors = PaisaColors.of(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 84,
        child: Stack(
          children: [
            BookPhoto.of(book, size: 80),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                customBorder: const CircleBorder(),
                canRequestFocus: false,
                onTap: busy ? null : _changePhoto,
                child: const SizedBox.square(dimension: 80),
              ),
            ),
            if (_isSendingPhoto)
              const SizedBox.square(
                dimension: 80,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
            Positioned(
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: colors.fill,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.page, width: 2),
                  ),
                  child: Icon(
                    Icons.photo_camera,
                    size: 14,
                    color: colors.onFill,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choice(IconData icon, String title, VoidCallback onTap) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    leading: Icon(icon),
    title: Text(title),
    enabled: !busy,
    onTap: onTap,
  );
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog(this.name);

  final String name;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    if (_form.currentState!.validate()) Navigator.pop(context, _name.text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Rename book'),
    content: Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      child: TextFormField(
        controller: _name,
        autofocus: true,
        maxLength: maxBookNameLength,
        validator: validateBookName,
        onFieldSubmitted: (_) => _save(),
        decoration: const InputDecoration(labelText: 'Name'),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
