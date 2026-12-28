import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../data/local/ledger_store.dart';
import '../../domain/book.dart';
import '../../domain/category.dart';
import '../../domain/entry_filter.dart';
import '../../domain/money.dart';
import '../../ui/empty_state.dart';
import '../../ui/head.dart';
import '../../ui/status_mark.dart';
import '../../ui/theme.dart';
import '../books/book_gate.dart';
import '../categories/category_scope.dart';
import 'entry_labels.dart';
import 'filter_dialog.dart';
import 'timeline.dart';

/// Entries of a book by date, usually those of one category and one period.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({
    super.key,
    required this.ledgerId,
    this.filter = const EntryFilter(),
  });

  final String ledgerId;
  final EntryFilter filter;

  @override
  Widget build(BuildContext context) => BookGate(
    ledgerId: ledgerId,
    builder: (account, book) =>
        _History(account, book, filter, key: ValueKey(ledgerId)),
  );
}

class _History extends ConsumerStatefulWidget {
  const _History(this.account, this.book, this.filter, {super.key});

  final AccountNamespace account;
  final Book book;
  final EntryFilter filter;

  @override
  ConsumerState<_History> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<_History> {
  static const _width = 640.0;

  late EntryFilter _filter = widget.filter;

  (List<EntryItem>, BookCategories, EntryFilter)? _arranged;

  /// A day without an entry stands for its heading.
  List<({EntryDay day, EntryItem? entry})> _rows = const [];
  int _count = 0;
  Totals _totals = Totals.zero;

  /// Only when something changed. A book may have thousands of entries.
  void _arrange(List<EntryItem> all, BookCategories known) {
    if (_arranged case (final from, final by, final filter)
        when identical(from, all) &&
            identical(by, known) &&
            identical(filter, _filter)) {
      return;
    }
    _arranged = (all, known, _filter);
    final inside = switch (_filter.category) {
      final wanted? => known.keysInside(wanted),
      null => const <String>{},
    };
    final shown = [
      for (final entry in all)
        if (_filter.matches(
          entry.values,
          isDeleted: entry.deleted,
          inside: inside,
        ))
          entry,
    ];
    _count = shown.length;
    _totals = shown.fold(
      Totals.zero,
      (sum, entry) => sum + Totals.of(entry.values.money!),
    );
    _rows = [
      for (final month in groupByMonth(shown))
        for (final day in month.days) ...[
          (day: day, entry: null),
          for (final entry in day.entries) (day: day, entry: entry),
        ],
    ];
  }

  Future<void> _chooseFilter(List<EntryItem> all, BookCategories known) async {
    final chosen = await askForFilter(
      context,
      initial: _filter,
      entries: all,
      known: known,
    );
    if (chosen != null && mounted) setState(() => _filter = chosen);
  }

  @override
  Widget build(BuildContext context) {
    final key = (widget.account, widget.book.id);
    final known = CategoryScope.of(context);
    final loaded = ref.watch(entriesProvider(key)).value;
    final all = loaded ?? const <EntryItem>[];
    _arrange(all, known);
    return SheetPage(
      title: 'Transactions',
      icon: Icons.history,
      maxWidth: _width,
      actions: [
        TextButton(
          onPressed: loaded == null ? null : () => _chooseFilter(all, known),
          child: const Text('Filter'),
        ),
        const SizedBox(width: 4),
      ],
      body: CustomScrollView(
        slivers: [
          if (_filter.isActive) SliverToBoxAdapter(child: _band(context)),
          if (loaded != null && _rows.isEmpty)
            SliverToBoxAdapter(
              child: _filter.isActive
                  ? EmptyState(
                      icon: Icons.filter_alt_off_outlined,
                      title: 'No entries match this filter.',
                      action: 'Show all entries',
                      onAction: () =>
                          setState(() => _filter = const EntryFilter()),
                    )
                  : const EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'No entries yet.',
                      text: 'What you record in this book appears here.',
                    ),
            ),
          SliverList.builder(
            itemCount: _rows.length,
            itemBuilder: (context, i) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _width),
                child: switch (_rows[i]) {
                  (:final day, entry: null) => _DayHeading(
                    day,
                    showNet: !_filter.deleted,
                  ),
                  (day: _, :final entry?) => _HistoryRow(
                    entry,
                    hasNext: i + 1 < _rows.length && _rows[i + 1].entry != null,
                    onTap: () => unawaited(
                      context.push<void>(
                        Routes.entry(widget.book.id, entry.entryId),
                      ),
                    ),
                  ),
                },
              ),
            ),
          ),
          const SliverToBoxAdapter(
            child: SafeArea(child: SizedBox(height: 24)),
          ),
        ],
      ),
    );
  }

  /// Says what is shown, and what it adds up to.
  Widget _band(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final ink = colors.onBrandSoft;
    return ColoredBox(
      color: colors.brandSoft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
        child: Row(
          children: [
            Icon(Icons.filter_alt_outlined, color: ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    filterText(_filter),
                    style: text.bodyLarge!.copyWith(
                      color: ink,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  Text(
                    [
                      '$_count ${_count == 1 ? 'entry' : 'entries'}',
                      if (_filter.deleted)
                        'These do not count'
                      else ...[
                        if (_totals.expense > BigInt.zero)
                          'Expense ${formatRupees(_totals.expense)}',
                        if (_totals.income > BigInt.zero)
                          'Income ${formatRupees(_totals.income)}',
                      ],
                    ].join(' · '),
                    style: text.bodySmall!.copyWith(
                      color: ink,
                      fontFeatures: figures,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => setState(() => _filter = const EntryFilter()),
              icon: Icon(Icons.close, color: ink),
              tooltip: 'Show all entries',
            ),
          ],
        ),
      ),
    );
  }
}

/// The number of the day, large, with its month and weekday beside it.
class _DayHeading extends StatelessWidget {
  const _DayHeading(this.day, {required this.showNet});

  final EntryDay day;
  final bool showNet;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final small = text.bodyMedium!.copyWith(color: colors.muted, height: 1.25);
    final net = showNet && day.entries.length > 1 ? signedSum(day.net) : null;
    return Semantics(
      header: true,
      label: [
        DateFormat('EEEE, d MMMM y').format(day.day),
        if (net != null) 'Day total $net',
      ].join(', '),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: [
            Text(
              '${day.day.day}',
              style: text.headlineMedium!.copyWith(
                fontSize: 36,
                height: 1.1,
                color: colors.muted,
                fontFeatures: figures,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(DateFormat('MMMM y').format(day.day), style: small),
                      Text(DateFormat('EEEE').format(day.day), style: small),
                    ],
                  ),
                  if (net != null)
                    Text(net, style: small.copyWith(fontFeatures: figures)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow(this.entry, {required this.hasNext, required this.onTap});

  final EntryItem entry;

  /// Whether another entry of the same day follows.
  final bool hasNext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final values = entry.values;
    final money = values.money!;
    final ink = entry.deleted
        ? colors.muted
        : money.direction == Direction.credit
        ? colors.income
        : colors.expense;
    final isWaiting = entry.pendingCount > 0;
    return Material(
      color: colors.card,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 16,
                runSpacing: 4,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: directionLabel(money.direction),
                          style: TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w500,
                          ),
                          children: [
                            TextSpan(
                              text:
                                  '  ${momentText(localTime(values.occurredAtMicros!), DateTime.now())}',
                              style: TextStyle(
                                color: colors.muted,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                        style: text.bodySmall!.copyWith(fontSize: 13.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        categoryLabel(values.category!),
                        style: text.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(
                          children: [
                            if (isWaiting) ...[
                              const WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Padding(
                                  padding: EdgeInsets.only(right: 6),
                                  child: StatusMark(Mark.waiting, size: 14),
                                ),
                              ),
                              TextSpan(
                                text: 'Not sent yet · ',
                                style: TextStyle(color: colors.waiting),
                              ),
                            ],
                            TextSpan(
                              text: accountLabel(values.paymentMode!),
                              style: TextStyle(color: colors.brand),
                            ),
                            if (values.note!.isNotEmpty)
                              TextSpan(text: ' · ${values.note!}'),
                            if (entry.deleted)
                              const TextSpan(text: ' · Deleted'),
                          ],
                        ),
                        style: text.bodySmall!.copyWith(fontSize: 13.5),
                      ),
                    ],
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      signedAmount(money),
                      style: text.titleLarge!.copyWith(
                        color: ink,
                        fontWeight: FontWeight.w400,
                        fontFeatures: figures,
                        decoration: entry.deleted
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (hasNext) Divider(color: colors.line, indent: 16, endIndent: 16),
          ],
        ),
      ),
    );
  }
}
