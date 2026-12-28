import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/failure_text.dart';
import '../../app/providers.dart';
import '../../data/local/ledger_store.dart';
import '../../domain/category.dart';
import '../../domain/money.dart';
import '../../ui/head.dart';
import '../../ui/status_mark.dart' show Mark;
import '../../ui/theme.dart';
import '../../ui/toast.dart';
import '../entries/entry_labels.dart';
import 'category_form.dart';
import 'category_menu.dart';
import 'category_scope.dart';

/// Lets someone choose from all categories of a book, or add one. Returns the name.
/// With [canSkip] there is a way on without choosing, which returns [otherCategory].
Future<String?> showCategoryPicker(
  BuildContext context,
  BookKey book, {
  String chosen = '',
  bool canSkip = false,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: SheetPage.formWidth),
  builder: (context) => FractionallySizedBox(
    heightFactor: 0.96,
    child: Padding(
      // Stays above the keyboard while searching.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: CategoryList(
        book,
        chosen: chosen,
        onChosen: (name) => Navigator.pop(context, name),
        heading: true,
        canSkip: canSkip,
      ),
    ),
  ),
);

/// All categories with those below them, a search field, and a way to add one.
class CategoryList extends ConsumerStatefulWidget {
  const CategoryList(
    this.book, {
    super.key,
    this.chosen = '',
    this.onChosen,
    this.heading = false,
    this.canSkip = false,
  });

  final BookKey book;
  final String chosen;

  /// Without this, a tap opens a category to change it.
  final ValueChanged<String>? onChosen;

  /// Whether the list has to say itself what it is.
  final bool heading;

  /// Whether [otherCategory] can be chosen without looking for it.
  final bool canSkip;

  @override
  ConsumerState<CategoryList> createState() => _CategoryListState();
}

class _CategoryListState extends ConsumerState<CategoryList> {
  final _search = TextEditingController();
  List<EntryItem>? _addedUpFrom;
  Map<String, BigInt> _spent = const {};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// What was spent this month, by the key of the category.
  void _addUp(List<EntryItem> entries) {
    if (identical(entries, _addedUpFrom)) return;
    _addedUpFrom = entries;
    final now = DateTime.now();
    final from = DateTime(now.year, now.month).microsecondsSinceEpoch;
    final to = DateTime(now.year, now.month + 1).microsecondsSinceEpoch;
    final spent = <String, BigInt>{};
    for (final entry in entries) {
      final at = entry.values.occurredAtMicros!;
      final money = entry.values.money!;
      if (entry.deleted || at < from || at >= to) continue;
      if (money.direction != Direction.debit) continue;
      final key = Category.keyOf(entry.values.category!);
      spent[key] = (spent[key] ?? BigInt.zero) + BigInt.from(money.amountMinor);
    }
    _spent = spent;
  }

  Future<void> _add({String name = ''}) async {
    final added = await showCategoryForm(context, widget.book, name: name);
    if (added == null || !mounted) return;
    // Whoever adds one while recording wants to use it.
    widget.onChosen?.call(added);
  }

  /// What was typed to search, written like the other names.
  static String _asName(String text) {
    final letters = text.trim().characters;
    return letters.isEmpty
        ? ''
        : letters.first.toUpperCase() + letters.skip(1).string;
  }

  void _edit(Category category) =>
      unawaited(showCategoryForm(context, widget.book, editing: category));

  /// Arranged by hand a moment ago. Counts until the store says the same.
  List<String>? _order;

  Future<void> _move(
    BookCategories all,
    List<Category> group,
    int from,
    int to,
  ) async {
    if (from == to) return;
    final order = all.orderAfter(group, from, to);
    setState(() => _order = order);
    try {
      final store = await ref.read(ledgerStoreProvider(widget.book.$1).future);
      await store.saveCategoryOrder(widget.book.$2, order);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _order = null);
      ToastHost.show(context, failureText(error), mark: Mark.attention);
    }
  }

  /// Whoever adds one here is putting things in order, so the list stays.
  void _menu(BuildContext row, Category category) =>
      unawaited(showCategoryMenu(row, ref, widget.book, category));

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    _addUp(
      ref.watch(entriesProvider(widget.book)).value ?? const <EntryItem>[],
    );
    ref.listen(categoryOrderProvider(widget.book), (_, _) => _order = null);
    final stored = ref.watch(categoriesProvider(widget.book));
    final all = switch (_order) {
      final order? => stored.arranged(order),
      null => stored,
    };
    final wanted = Category.keyOf(_search.text);
    // Among only some of them nobody could say where one belongs.
    if (wanted.isEmpty) return _page(context, all, _arrangeable(all));
    final rows = [
      for (final top in all.tops) ...[
        if (top.key.contains(wanted)) (top, false),
        for (final each in all.below(top))
          if (each.key.contains(wanted) || top.key.contains(wanted))
            (each, true),
      ],
    ];
    final typed = _asName(_search.text);
    // What was typed may be a part of other names and still be a new one.
    final isNew = typed.isNotEmpty && (all[typed]?.hidden ?? true);
    final list = rows.isEmpty
        ? SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text(
                  'There is no category called “$typed”.',
                  textAlign: TextAlign.center,
                  style: text.bodyLarge!.copyWith(color: colors.muted),
                ),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () => _add(name: typed),
                  icon: const Icon(Icons.add),
                  label: const Text('Add it'),
                ),
              ],
            ),
          )
        : ListView.separated(
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 16,
            ),
            itemCount: rows.length + (isNew ? 1 : 0),
            separatorBuilder: (_, _) => Divider(color: colors.line),
            itemBuilder: (_, i) => i < rows.length
                ? _row(all, rows[i].$1, isBelow: rows[i].$2)
                : ListTile(
                    leading: Icon(Icons.add, color: colors.brand),
                    title: Text(
                      'Add “$typed”',
                      style: text.bodyLarge!.copyWith(color: colors.brand),
                    ),
                    onTap: () => _add(name: typed),
                  ),
          );
    return _page(context, all, list, newName: isNew ? typed : '');
  }

  Widget _page(
    BuildContext context,
    BookCategories all,
    Widget list, {
    String newName = '',
  }) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, widget.heading ? 12 : 16, 8, 8),
          child: Column(
            children: [
              if (widget.heading)
                Row(
                  children: [
                    Icon(Icons.sell_outlined, color: colors.muted),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Semantics(
                        header: true,
                        namesRoute: true,
                        child: Text('Categories', style: text.titleLarge),
                      ),
                    ),
                    if (widget.canSkip)
                      TextButton(
                        onPressed: () => widget.onChosen!(otherCategory),
                        child: const Text('Skip'),
                      ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('category-search'),
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search',
                        isDense: true,
                        prefixIcon: Icon(Icons.search, color: colors.muted),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: () => _add(name: newName),
                    icon: Icon(Icons.add, size: 32, color: colors.brand),
                    tooltip: 'New category',
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 8, 8, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Hold a category to move it up or down. The dots beside it '
                    'change it, or add one inside it.',
                    style: text.bodySmall,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: list),
      ],
    );
  }

  /// Every category goes along with all inside it. One inside another stays there.
  Widget _arrangeable(BookCategories all) {
    final tops = all.tops;
    return ReorderableListView.builder(
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 16,
      ),
      buildDefaultDragHandles: false,
      proxyDecorator: _lifted,
      onReorderStart: (_) => unawaited(HapticFeedback.mediumImpact()),
      onReorderItem: (from, to) => unawaited(_move(all, tops, from, to)),
      itemCount: tops.length,
      itemBuilder: (context, i) {
        final top = tops[i];
        final below = all.below(top);
        return Column(
          key: ValueKey(top.key),
          mainAxisSize: MainAxisSize.min,
          children: [
            ReorderableDelayedDragStartListener(
              index: i,
              child: _lined(_row(all, top, isBelow: false)),
            ),
            if (below.isNotEmpty)
              ReorderableListView.builder(
                shrinkWrap: true,
                primary: false,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                proxyDecorator: _lifted,
                onReorderStart: (_) => unawaited(HapticFeedback.mediumImpact()),
                onReorderItem: (from, to) =>
                    unawaited(_move(all, below, from, to)),
                itemCount: below.length,
                itemBuilder: (_, i) => ReorderableDelayedDragStartListener(
                  key: ValueKey(below[i].key),
                  index: i,
                  child: _lined(_row(all, below[i], isBelow: true)),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _lined(Widget row) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: PaisaColors.of(context).line)),
    ),
    child: row,
  );

  /// What is being moved floats above the others.
  Widget _lifted(Widget child, int index, Animation<double> animation) =>
      Material(
        color: PaisaColors.of(context).raised,
        elevation: 6,
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: child,
      );

  Widget _row(BookCategories all, Category category, {required bool isBelow}) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final isChosen = category.key == Category.keyOf(widget.chosen);
    final limit = category.limitMinor;
    Widget line(BuildContext row) => Row(
      children: [
        Expanded(
          child: Semantics(
            selected: isChosen,
            child: InkWell(
              onTap: () => widget.onChosen == null
                  ? _edit(category)
                  : widget.onChosen!(category.name),
              child: Padding(
                padding: EdgeInsets.fromLTRB(isBelow ? 40 : 16, 8, 8, 8),
                child: Row(
                  children: [
                    CategoryMark(category.name, category, size: 40),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            categoryLabel(
                              isBelow ? category.label : category.name,
                            ),
                            style: text.bodyLarge,
                          ),
                          if (limit != null)
                            LimitLine(
                              spent: all.spentOn(category, _spent),
                              limitMinor: limit,
                              tone: colors.tone(category.tone),
                            ),
                        ],
                      ),
                    ),
                    if (isChosen) Icon(Icons.check, color: colors.brand),
                  ],
                ),
              ),
            ),
          ),
        ),
        IconButton(
          onPressed: () => _menu(row, category),
          icon: Icon(Icons.more_vert, size: 22, color: colors.muted),
          tooltip: 'More for ${category.label}',
        ),
        const SizedBox(width: 8),
      ],
    );
    return Builder(builder: line);
  }
}
