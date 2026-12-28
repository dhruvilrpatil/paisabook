import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/action_state.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../data/local/ledger_store.dart';
import '../../domain/book.dart';
import '../../domain/category.dart';
import '../../domain/entry_event.dart';
import '../../domain/entry_filter.dart';
import '../../domain/figures.dart';
import '../../domain/money.dart';
import '../../domain/sync_status.dart';
import '../../ui/entrances.dart';
import '../../ui/head.dart';
import '../../ui/light_rays.dart';
import '../../ui/pill_nav.dart';
import '../../ui/skeleton.dart';
import '../../ui/status_mark.dart';
import '../../ui/swipe_row.dart';
import '../../ui/theme.dart';
import '../../ui/toast.dart';
import '../categories/category_scope.dart';
import '../entries/entry_actions.dart';
import '../entries/filter_dialog.dart';
import '../entries/place_line.dart';
import '../entries/timeline.dart';
import '../sync_status/status_bar.dart';
import 'accounts_view.dart';
import 'book_gate.dart';
import 'book_head.dart';
import 'book_menu.dart';
import 'book_switcher.dart';

class BookScreen extends StatelessWidget {
  const BookScreen({super.key, required this.ledgerId});

  final String ledgerId;

  @override
  Widget build(BuildContext context) => BookGate(
    ledgerId: ledgerId,
    // Another book starts afresh, without the filter of the one before.
    builder: (account, book) => _Ledger(account, book, key: ValueKey(ledgerId)),
  );
}

class _Ledger extends ConsumerStatefulWidget {
  const _Ledger(this.account, this.book, {super.key});

  final AccountNamespace account;
  final Book book;

  @override
  ConsumerState<_Ledger> createState() => _LedgerState();
}

enum _Place { accounts, transactions }

/// One line of the list: a day, or an entry of that day.
typedef _Row = ({EntryDay day, EntryItem? entry});

class _LedgerState extends ConsumerState<_Ledger> with ActionState<_Ledger> {
  _Place _place = _Place.transactions;

  /// Each place remembers what was last looked at above it.
  final _views = {
    _Place.accounts: HeadView.overview,
    _Place.transactions: HeadView.month,
  };
  EntryFilter _filter = const EntryFilter();
  bool _isSearching = false;
  final _search = TextEditingController();

  final _arrivals = Arrivals();
  List<EntryItem>? _arrangedFrom;
  BookCategories? _arrangedBy;
  List<EntryItem>? _addedUpFrom;
  List<EntryItem> _shown = const [];
  List<(EntryMonth, List<_Row>)> _months = const [];
  BookFigures _figures = BookFigures.of(const []);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setFilter(EntryFilter filter) => setState(() {
    _filter = filter;
    _arrangedFrom = null;
    if (filter.text != _search.text) _search.text = filter.text;
  });

  /// Shows some entries because of something that was chosen elsewhere.
  void _look(EntryFilter filter) {
    _place = _Place.transactions;
    _setFilter(filter);
  }

  /// Only when the entries, the filter or the categories changed. A book may have
  /// thousands of entries.
  void _arrange(List<EntryItem> all, BookCategories known) {
    // The sums have nothing to do with the filter, or with what is searched for.
    if (!identical(all, _addedUpFrom)) {
      _addedUpFrom = all;
      _figures = BookFigures.of([
        for (final entry in all)
          if (!entry.deleted) entry.values,
      ]);
    }
    if (identical(all, _arrangedFrom) && identical(known, _arrangedBy)) return;
    _arrangedFrom = all;
    _arrangedBy = known;
    final inside = switch (_filter.category) {
      final wanted? => known.keysInside(wanted),
      null => const <String>{},
    };
    _shown = [
      for (final entry in all)
        if (_filter.matches(
          entry.values,
          isDeleted: entry.deleted,
          inside: inside,
        ))
          entry,
    ];
    _months = [
      for (final month in groupByMonth(_shown))
        (
          month,
          [
            for (final day in month.days) ...[
              (day: day, entry: null),
              for (final entry in day.entries) (day: day, entry: entry),
            ],
          ],
        ),
    ];
    _arrivals.record(_shown.map((entry) => entry.entryId));
  }

  Future<void> _chooseFilter(List<EntryItem> all) async {
    final chosen = await askForFilter(
      context,
      initial: _filter,
      entries: all,
      known: ref.read(categoriesProvider((widget.account, widget.book.id))),
    );
    if (chosen == null || !mounted) return;
    // Nothing is being searched for, so the bar with the balance comes back.
    if (chosen.text.trim().isEmpty) _isSearching = false;
    _look(chosen);
  }

  void _closeSearch() {
    _isSearching = false;
    _setFilter(_filter.withText(''));
  }

  void _record(Direction direction) => unawaited(
    context.push<void>(
      Routes.newEntry(
        widget.book.id,
        direction: direction,
        // Looking at one account means recording with it.
        mode: _filter.paymentMode,
      ),
    ),
  );

  Future<void> _delete(EntryItem entry) async {
    if (!await confirmDelete(context) || !mounted) return;
    final account = widget.account;
    final deleted = await run(
      () => saveChangeTo(
        ref,
        account,
        widget.book.id,
        entry.entryId,
        (now) =>
            changeTo(now, EventKind.delete, EntryPatch.empty, by: account.uid),
      ),
    );
    if (!mounted) return;
    if (deleted) {
      showNote('Entry deleted.');
    } else if (problem case final text?) {
      ToastHost.show(context, text, mark: Mark.attention);
    }
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    final key = (widget.account, book.id);
    final downloaded =
        ref.watch(replicaProvider(key)).value?.downloaded ?? false;
    final sums = ref.watch(sumsProvider(key)).value;
    final loaded = ref.watch(entriesProvider(key)).value;
    final all = loaded ?? const <EntryItem>[];
    final canWrite =
        book.role != MemberRole.viewer && !book.archived && sums != null;
    final isSyncing = ref.watch(
      bookStatusProvider(key)
          .select((status) => status.kind == StatusKind.syncing),
    );
    // Not when it can only come with a connection that is not there.
    final isComing =
        !downloaded &&
        ref.watch(
          bookStatusProvider(key)
              .select((status) => status.kind == StatusKind.downloading),
        );
    _arrange(all, CategoryScope.of(context));

    final bar = OnHead(
      child: _isSearching && downloaded
          ? _searchBar(all)
          : _topBar(sums, canSearch: downloaded),
    );
    final head = OnHead(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: BookStatusBar(bookKey: key),
          ),
          if (downloaded && sums == null)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Text(
                'Totals are hidden until this book has been checked against the '
                'server.',
              ),
            ),
          if (downloaded && sums != null)
            BookHead(
              view: _views[_place]!,
              onView: (view) => setState(() => _views[_place] = view),
              sums: sums,
              archived: book.archived,
              isSyncing: isSyncing,
              entries: all,
              figures: _figures,
              day: _filter.from == _filter.to ? _filter.from : null,
              onDay: (day) {
                // The calendar stays, also when it was opened above the accounts.
                _views[_Place.transactions] = HeadView.calendar;
                _look(EntryFilter(from: day, to: day));
              },
              onDistribution: (month) => unawaited(
                context.push<void>(Routes.distribution(book.id, month: month)),
              ),
            )
          else if (isComing)
            const Skeleton(label: 'Downloading this book', child: BoneHead())
          else
            const SizedBox(height: 12),
        ],
      ),
    );
    final nav = PillNav(
      current: _place.index,
      actions: [
        PillAction(
          icon: Icons.menu_book_outlined,
          label: 'Accounts',
          isPlace: true,
          onPressed: () => setState(() => _place = _Place.accounts),
        ),
        PillAction(
          icon: Icons.check_circle_outline,
          label: 'Transactions',
          isPlace: true,
          onPressed: () => setState(() => _place = _Place.transactions),
        ),
        if (canWrite) ...[
          PillAction(
            icon: Icons.add_circle_outline,
            label: 'Income',
            tint: PaisaColors.of(context).income,
            onPressed: () => _record(Direction.credit),
          ),
          PillAction(
            icon: Icons.remove_circle_outline,
            label: 'Expense',
            tint: PaisaColors.of(context).expense,
            onPressed: () => _record(Direction.debit),
          ),
        ],
      ],
    );

    return PopScope(
      // The way back leaves the search first, and then the book.
      canPop: !_isSearching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeSearch();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: deviceBars(context),
        child: Scaffold(
          backgroundColor: HeadColors.night,
          drawer: BookMenu(account: widget.account, book: book),
          body: Stack(
            children: [
              Positioned.fill(
                child: LightRays(
                  signal: _answerTo(ref.watch(lastAddedProvider)),
                  // Above the name of the book, wherever that stands.
                  centre: MediaQuery.sizeOf(context).width < _wideFrom
                      ? null
                      : _headWidth / 2,
                ),
              ),
              SafeArea(
                bottom: false,
                child: SwipeRows(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      List<Widget> sheet(double width) => _sheet(
                        width,
                        downloaded: downloaded,
                        loaded: loaded != null,
                        isComing: isComing,
                        canWrite: canWrite,
                      );
                      return width < _wideFrom
                          ? _narrow(bar, head, sheet(width), nav)
                          : _wide(bar, head, sheet(width - _headWidth), nav);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _headWidth = 440.0;
  static const _wideFrom = 900.0;

  /// Green light for income that was just added here, and red for an expense.
  LightSignal? _answerTo(AddedEntry? added) =>
      added == null || added.ledgerId != widget.book.id
      ? null
      : LightSignal(
          added.direction == Direction.credit
              ? RayTone.income
              : RayTone.expense,
          added.at,
        );

  /// The sheet slides over the light, and the bar at the top stays.
  static Widget _narrow(
    Widget bar,
    Widget head,
    List<Widget> sheet,
    Widget nav,
  ) => Stack(
    children: [
      Column(
        children: [
          bar,
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: head),
                ...sheet,
              ],
            ),
          ),
        ],
      ),
      Align(alignment: Alignment.bottomCenter, child: nav),
    ],
  );

  /// The head stays in place beside the sheet.
  static Widget _wide(
    Widget bar,
    Widget head,
    List<Widget> sheet,
    Widget nav,
  ) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        width: _headWidth,
        child: Column(
          children: [
            bar,
            Expanded(child: SingleChildScrollView(child: head)),
          ],
        ),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Stack(
            children: [
              CustomScrollView(slivers: sheet),
              Align(alignment: Alignment.bottomCenter, child: nav),
            ],
          ),
        ),
      ),
    ],
  );

  // ----------------------------------------------------------- The bar

  Widget _topBar(BookSums? sums, {required bool canSearch}) => Builder(
    builder: (context) => MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: SizedBox(
        height: 72,
        child: Row(
          children: [
            SizedBox(
              width: 84,
              child: TextButton(
                onPressed: () => Scaffold.of(context).openDrawer(),
                child: Text(
                  'Menu',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: BookPill(
                  book: widget.book,
                  balance: sums?.provisional.balance,
                  onPressed: () => showBookSwitcher(
                    context,
                    account: widget.account,
                    current: widget.book.id,
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 84,
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: IconButton(
                    onPressed: canSearch
                        ? () => setState(() => _isSearching = true)
                        : null,
                    icon: const Icon(Icons.search, size: 28),
                    tooltip: 'Search',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _searchBar(List<EntryItem> all) => Builder(
    builder: (context) => SizedBox(
      height: 72,
      child: Row(
        children: [
          const SizedBox(width: 4),
          IconButton(
            onPressed: _closeSearch,
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Close search',
          ),
          Expanded(
            child: TextField(
              controller: _search,
              autofocus: true,
              onChanged: (text) => _look(_filter.withText(text)),
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Note, category or amount',
                isDense: true,
              ),
            ),
          ),
          IconButton(
            onPressed: () => _chooseFilter(all),
            isSelected: _filter.withText('').isActive,
            icon: const Icon(Icons.filter_list),
            selectedIcon: const Icon(Icons.filter_list_alt),
            tooltip: _filter.withText('').isActive
                ? 'Change filter (on)'
                : 'Filter entries',
          ),
          const SizedBox(width: 4),
        ],
      ),
    ),
  );

  // --------------------------------------------------------- The sheet

  List<Widget> _sheet(
    double width, {
    required bool downloaded,
    required bool loaded,
    required bool isComing,
    required bool canWrite,
  }) {
    final colors = PaisaColors.of(context);
    final isList = _place == _Place.transactions && downloaded;
    return [
      SliverToBoxAdapter(
        child: Sheet(
          color: isList ? colors.bar : colors.page,
          child: const SizedBox(height: 14, width: double.infinity),
        ),
      ),
      if (isList)
        ..._entries(width, loaded: loaded, canWrite: canWrite)
      else if (downloaded)
        SliverToBoxAdapter(
          child: ColoredBox(
            color: colors.page,
            child: AccountsView(
              figures: _figures,
              onChosen: (mode) => unawaited(
                context.push<void>(Routes.money(widget.book.id, mode)),
              ),
            ),
          ),
        )
      else if (isComing)
        const SliverToBoxAdapter(
          child: Skeleton(
            label: 'Downloading its entries',
            child: BoneRows(count: 6, picture: 34),
          ),
        ),
      SliverFillRemaining(
        hasScrollBody: false,
        child: ColoredBox(
          color: colors.page,
          child: SizedBox(height: PillNav.roomOf(context)),
        ),
      ),
    ];
  }

  List<Widget> _entries(
    double width, {
    required bool loaded,
    required bool canWrite,
  }) {
    final line = timelineAt(width);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final now = DateTime.now();
    SliverPersistentHeader bar(EntryMonth month) => SliverPersistentHeader(
      pinned: true,
      delegate: MonthBar(
        month,
        line: line,
        scale: scale,
        isFiltered: _filter.isActive,
      ),
    );
    return [
      if (_filter.isActive)
        SliverToBoxAdapter(
          child: _Subtotal(
            shown: _shown,
            filter: _filter,
            onClear: () {
              _isSearching = false;
              _setFilter(const EntryFilter());
            },
          ),
        ),
      if (loaded && _shown.isEmpty) ...[
        if (!_filter.isActive) ...[
          bar(EntryMonth(DateTime(now.year, now.month))),
          SliverToBoxAdapter(
            child: DayRow(
              EntryDay(DateTime(now.year, now.month, now.day)),
              line: line,
              showNet: false,
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: ColoredBox(
            color: PaisaColors.of(context).card,
            child: EmptyRow(
              _filter.isActive
                  ? 'No entries match this filter.'
                  : canWrite
                  ? 'No entries yet. Add the first one.'
                  : 'No entries yet.',
              line: line,
            ),
          ),
        ),
      ],
      for (final (month, rows) in _months)
        SliverMainAxisGroup(
          key: ValueKey(month.month),
          slivers: [
            bar(month),
            SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) => _row(rows[i], line, canWrite: canWrite),
            ),
          ],
        ),
    ];
  }

  Widget _row(_Row row, double line, {required bool canWrite}) {
    final entry = row.entry;
    if (entry == null) {
      return DayRow(row.day, line: line, showNet: !_filter.deleted);
    }
    final colors = PaisaColors.of(context);
    final ledger = widget.book.id;
    return SpringIn(
      key: ValueKey(entry.entryId),
      order: _arrivals.orderOf(entry.entryId),
      child: SwipeRow(
        ground: colors.card,
        actions: [
          if (entry.values.place case final place?)
            SwipeAction(
              icon: Icons.map_outlined,
              label: 'Map',
              onPressed: () => openInGoogleMaps(context, ref, place),
            ),
          if (canWrite && !entry.deleted) ...[
            SwipeAction(
              icon: Icons.edit_outlined,
              label: 'Edit',
              onPressed: () =>
                  context.push(Routes.editEntry(ledger, entry.entryId)),
            ),
            SwipeAction(
              icon: Icons.delete_outline,
              label: 'Delete',
              serious: true,
              onPressed: () => _delete(entry),
            ),
          ],
        ],
        child: EntryRow(
          entry,
          line: line,
          onTap: () => context.push(Routes.entry(ledger, entry.entryId)),
        ),
      ),
    );
  }
}

/// Always worded so it cannot be mistaken for the balance of the book.
class _Subtotal extends StatelessWidget {
  const _Subtotal({
    required this.shown,
    required this.filter,
    required this.onClear,
  });

  final List<EntryItem> shown;
  final EntryFilter filter;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    var sum = Totals.zero;
    for (final entry in shown) {
      sum += Totals.of(entry.values.money!);
    }
    final count = '${shown.length} ${shown.length == 1 ? 'entry' : 'entries'}';
    return ColoredBox(
      color: colors.page,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    filter.deleted
                        ? 'Deleted entries: $count'
                        : 'Filtered subtotal: ${formatRupees(sum.balance)}',
                    style: text.titleMedium,
                  ),
                  Text(
                    filter.deleted
                        ? 'These do not count towards the balance.'
                        : '$count · Income ${formatRupees(sum.income)} · '
                              'Expense ${formatRupees(sum.expense)}',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            TextButton(onPressed: onClear, child: const Text('Clear')),
          ],
        ),
      ),
    );
  }
}
