import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/action_state.dart' show confirm;
import '../../app/failure_text.dart';
import '../../app/providers.dart';
import '../../domain/category.dart';
import '../../ui/status_mark.dart' show Mark;
import '../../ui/theme.dart';
import '../../ui/toast.dart';
import 'category_form.dart';
import 'category_scope.dart';

enum _Wish { add, removeInside, change, remove }

/// What can be done with a category: add one inside it, remove one, or change it.
/// [held] is what was held, and the menu opens there. Returns the name of a category
/// that was added.
Future<String?> showCategoryMenu(
  BuildContext held,
  WidgetRef ref,
  BookKey book,
  Category category,
) async {
  final all = ref.read(categoriesProvider(book));
  final below = all.below(category);
  final isInside = all.upperOf(category) != null;
  final wish = await showMenu<_Wish>(
    context: held,
    position: _at(held),
    constraints: const BoxConstraints(minWidth: 220, maxWidth: 320),
    items: [
      // There is one level, so nothing goes inside one that is inside itself.
      if (!isInside) _item(_Wish.add, Icons.add, 'Add subcategory'),
      if (below.isNotEmpty)
        _item(_Wish.removeInside, Icons.remove, 'Remove subcategory'),
      _item(_Wish.change, Icons.edit_outlined, 'Change ${category.label}'),
      // Whoever skips the choice needs it.
      if (category.key != Category.keyOf(otherCategory))
        _item(_Wish.remove, Icons.delete_outline, 'Remove ${category.label}'),
    ],
  );
  if (wish == null || !held.mounted) return null;
  switch (wish) {
    case _Wish.add:
      return showCategoryForm(held, book, upper: category.name);
    case _Wish.change:
      await showCategoryForm(held, book, editing: category);
    case _Wish.remove:
      await _remove(held, ref, book, category);
    case _Wish.removeInside:
      final gone = below.length == 1
          ? below.single
          : await _chooseOne(held, category, below);
      if (gone != null && held.mounted) await _remove(held, ref, book, gone);
  }
  return null;
}

PopupMenuItem<_Wish> _item(_Wish wish, IconData icon, String text) =>
    PopupMenuItem(
      value: wish,
      child: Row(
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );

/// Just below what was held, a little to the right of its beginning.
RelativeRect _at(BuildContext held) {
  final box = held.findRenderObject()! as RenderBox;
  final overlay =
      Navigator.of(held).overlay!.context.findRenderObject()! as RenderBox;
  final place = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
  final left = place.left + min(56, place.width / 4);
  return RelativeRect.fromLTRB(
    left,
    place.bottom - 4,
    overlay.size.width - left,
    0,
  );
}

Future<Category?> _chooseOne(
  BuildContext context,
  Category upper,
  List<Category> below,
) => showDialog<Category>(
  context: context,
  builder: (context) => SimpleDialog(
    title: Text('Remove from ${upper.label}'),
    children: [
      for (final each in below)
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, each),
          child: Row(
            children: [
              CategoryMark(each.name, each),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  each.label,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
              Icon(Icons.delete_outline, color: PaisaColors.of(context).muted),
            ],
          ),
        ),
    ],
  ),
);

/// Takes a category and all inside it out of the lists. What entries use, and what
/// is built in, is only hidden. It would come back by itself.
Future<void> _remove(
  BuildContext context,
  WidgetRef ref,
  BookKey book,
  Category category,
) async {
  final all = ref.read(categoriesProvider(book));
  final below = all.below(category);
  final sure = await confirm(
    context,
    title: 'Remove ${category.label}?',
    message: [
      if (below.isNotEmpty)
        'This also removes ${below.map((each) => each.label).join(', ')}.',
      'Entries keep their category. You can add it again at any time.',
    ].join(' '),
    action: 'Remove',
    isSerious: true,
  );
  if (!sure || !context.mounted) return;
  final branch = [category, ...below];
  try {
    final store = await ref.read(ledgerStoreProvider(book.$1).future);
    await store.saveCategories(
      book.$2,
      keep: [
        for (final each in branch)
          if (all.outlivesRemoval(each)) each.removed,
      ],
      gone: branch.where((each) => !all.outlivesRemoval(each)),
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    ToastHost.show(context, failureText(error), mark: Mark.attention);
  }
}
