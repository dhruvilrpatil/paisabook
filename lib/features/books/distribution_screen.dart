import 'dart:async';

import 'package:flutter/services.dart';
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
import '../../domain/figures.dart';
import '../../domain/money.dart';
import '../../ui/calendar.dart';
import '../../ui/head.dart';
import '../../ui/labelled_ring.dart';
import '../../ui/motion.dart';
import '../../ui/pill_nav.dart';
import '../../ui/theme.dart';
import '../categories/category_menu.dart';
import '../categories/category_scope.dart';
import '../entries/entry_labels.dart';
import 'book_gate.dart';
import 'book_switcher.dart';

/// How the money of a period went to the categories, as a ring and as a list. Each
/// category leads to its entries.
class DistributionScreen extends StatelessWidget {
  const DistributionScreen({super.key, required this.ledgerId, this.month});

  final String ledgerId;

  /// Any day of the month to begin with. Null stands for the present month.
  final DateTime? month;

  @override
  Widget build(BuildContext context) => BookGate(
    ledgerId: ledgerId,
    builder: (account, book) => _Distribution(
      account,
      book,
      month: month ?? DateTime.now(),
      key: ValueKey(ledgerId),
    ),
  );
}

class _Distribution extends ConsumerStatefulWidget {
  const _Distribution(
    this.account,
    this.book, {
    super.key,
    required this.month,
  });

  final AccountNamespace account;
  final Book book;
  final DateTime month;

  @override
  ConsumerState<_Distribution> createState() => _DistributionState();
}

class _DistributionState extends ConsumerState<_Distribution> {
  static const _width = 640.0;

  /// Null stands for all time.
  late Days? _days = monthOf(widget.month);

  /// Null until someone chooses one.
  Direction? _chosen;

  (List<EntryItem>, BookCategories, Days?)? _addedUp;
  Totals _totals = Totals.zero;
  Map<Direction, List<CategorySum>> _sums = const {};

  BookKey get _key => (widget.account, widget.book.id);

  /// Only when something changed. A book may have thousands of entries.
  void _addUp(List<EntryItem> entries, BookCategories by) {
    if (_addedUp case (final from, final known, final days)
        when identical(from, entries) &&
            identical(known, by) &&
            days == _days) {
      return;
    }
    _addedUp = (entries, by, _days);
    final filter = EntryFilter(from: _days?.from, to: _days?.to);
    final live = [
      for (final entry in entries)
        if (filter.matches(entry.values, isDeleted: entry.deleted))
          entry.values,
    ];
    _totals = live.fold(
      Totals.zero,
      (sum, entry) => sum + Totals.of(entry.money!),
    );
    _sums = {
      for (final direction in Direction.values)
        direction: sumByCategory(
          live,
          direction,
          nameOf: by.nameOf,
          topOf: by.topOf,
        ),
    };
  }

  void _open(String category) => unawaited(
    context.push<void>(
      Routes.history(widget.book.id),
      extra: EntryFilter(category: category, from: _days?.from, to: _days?.to),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    final categories = CategoryScope.of(context);
    // Without all entries, or when they do not fit together, there are no sums.
    final isReady = ref.watch(sumsProvider(_key)).value != null;
    _addUp(ref.watch(entriesProvider(_key)).value ?? const [], categories);
    final direction =
        _chosen ??
        (_totals.expense == BigInt.zero && _totals.income > BigInt.zero
            ? Direction.credit
            : Direction.debit);
    final sums = _sums[direction]!;
    final hasLimit = categories.tops.any((each) => each.limitMinor != null);
    return SheetPage(
      title: 'Category Distribution',
      icon: Icons.pie_chart_outline,
      maxWidth: _width,
      actions: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 128),
          child: TextButton(
            onPressed: () => showBookSwitcher(
              context,
              account: widget.account,
              current: book.id,
            ),
            child: Text(
              book.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: 4),
      ],
      floating: isReady ? _limits(context) : null,
      body: isReady
          ? ListView(
              padding: EdgeInsets.only(bottom: PillNav.roomOf(context)),
              children: [
                _Band(
                  days: _days,
                  onDays: (days) => setState(() => _days = days),
                  totals: _totals,
                  direction: direction,
                  onDirection: (chosen) => setState(() => _chosen = chosen),
                ),
                _middle(_ring(context, direction, sums)),
                for (final sum in sums)
                  _middle(_group(context, categories, direction, sum)),
                if (!hasLimit)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(32, 20, 32, 0),
                    child: Text(
                      'Set monthly limits for categories to control your '
                      'budget.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall!
                          .copyWith(fontStyle: FontStyle.italic),
                    ),
                  ),
              ],
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'The sums appear once this book has been downloaded and '
                  'checked.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ),
    );
  }

  static Widget _middle(Widget child) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _width),
      child: child,
    ),
  );

  Widget _ring(
    BuildContext context,
    Direction direction,
    List<CategorySum> sums,
  ) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final categories = CategoryScope.of(context);
    final total = direction == Direction.credit
        ? _totals.income
        : _totals.expense;
    final word = directionLabel(direction);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: LabelledRing(
        shares: [
          for (final sum in sums)
            (sum.amount * BigInt.from(10000) ~/ total).toInt(),
        ],
        names: [for (final sum in sums) categoryLabel(sum.name)],
        colors: [
          for (final sum in sums)
            switch (categories[sum.name]) {
              final known? => colors.tone(known.tone),
              null => colors.muted,
            },
        ],
        onPressed: (part) => _open(sums[part].name),
        child: Column(
          children: [
            Text(
              word.toUpperCase(),
              semanticsLabel: sums.isEmpty ? 'No ${word.toLowerCase()}' : '',
              style: text.bodySmall!.copyWith(
                color: colors.ink,
                letterSpacing: 0.4,
              ),
            ),
            Text(
              sums.isEmpty ? 'No data' : formatRupees(total),
              // The band above says the same.
              semanticsLabel: '',
              style: text.titleMedium!.copyWith(fontFeatures: figures),
            ),
          ],
        ),
      ),
    );
  }

  /// A category, and below it what it consists of.
  Widget _group(
    BuildContext context,
    BookCategories categories,
    Direction direction,
    CategorySum sum,
  ) {
    final colors = PaisaColors.of(context);
    // Limits are for months.
    final month = _days;
    final isMonth = month != null && month == monthOf(month.from);
    return ColoredBox(
      color: colors.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _row(
            context,
            sum,
            categories[sum.name],
            limit: isMonth && direction == Direction.debit
                ? categories[sum.name]?.limitMinor
                : null,
          ),
          for (final each in sum.inside)
            _row(context, each, categories[each.name], upper: sum.name),
          Divider(color: colors.line),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    CategorySum sum,
    Category? known, {
    String? upper,
    int? limit,
  }) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final isInside = upper != null;
    // What was put on the upper one itself, beside its parts.
    final isItself = upper == sum.name;
    final name = categoryLabel(
      isInside ? Category.labelOf(sum.name) : sum.name,
    );
    final label = isItself ? 'Only “$name”' : name;
    final entries = '${sum.count} ${sum.count == 1 ? 'entry' : 'entries'}';
    Widget line(BuildContext row) => Semantics(
      button: !isItself,
      label: '$label, $entries, ${formatRupees(sum.amount)}',
      child: InkWell(
        onTap: isItself ? null : () => _open(sum.name),
        onLongPress: isItself || known == null
            ? null
            : () => unawaited(showCategoryMenu(row, ref, _key, known)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            isInside ? 40 : 16,
            isInside ? 5 : 10,
            16,
            isInside ? 9 : 10,
          ),
          child: Row(
            children: [
              if (isItself)
                const SizedBox(width: 32)
              else
                CategoryMark(sum.name, known, size: isInside ? 32 : 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  // As wide as it can be, so that the amounts line up.
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ExcludeSemantics(
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 16,
                        children: [
                          Text.rich(
                            TextSpan(
                              text: label,
                              children: [
                                TextSpan(
                                  text: '   ${sum.count}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: colors.brand,
                                  ),
                                ),
                              ],
                            ),
                            style: isInside
                                ? text.bodyMedium!.copyWith(
                                    color: isItself ? colors.muted : null,
                                  )
                                : text.titleMedium,
                          ),
                          Text(
                            formatRupees(sum.amount),
                            style:
                                (isInside ? text.bodyMedium! : text.titleLarge!)
                                    .copyWith(
                                      fontWeight: FontWeight.w400,
                                      color: isInside ? colors.muted : null,
                                      fontFeatures: figures,
                                    ),
                          ),
                        ],
                      ),
                    ),
                    if (limit != null)
                      LimitLine(
                        spent: sum.amount,
                        limitMinor: limit,
                        tone: colors.tone(known!.tone),
                        period: 'in ${DateFormat('MMMM').format(_days!.from)}',
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Builder(builder: line);
  }

  Widget _limits(BuildContext context) => SafeArea(
    minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _width),
      child: Align(
        alignment: Alignment.centerRight,
        heightFactor: 1,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.5,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              shape: const StadiumBorder(),
              elevation: 6,
            ),
            onPressed: () => context.push(Routes.categories(widget.book.id)),
            icon: const Icon(Icons.tune),
            label: const Text('Limits'),
          ),
        ),
      ),
    ),
  );
}

enum _Period {
  month('This month'),
  before('Last month'),
  year('This year'),
  ever('All time'),
  chosen('Choose dates');

  const _Period(this.label);

  final String label;
}

/// The period, and what came in and went out during it. One of the two is chosen,
/// and has a notch that glides below it.
class _Band extends StatelessWidget {
  const _Band({
    required this.days,
    required this.onDays,
    required this.totals,
    required this.direction,
    required this.onDirection,
  });

  final Days? days;
  final ValueChanged<Days?> onDays;
  final Totals totals;
  final Direction direction;
  final ValueChanged<Direction> onDirection;

  Future<void> _choosePeriod(BuildContext cell) async {
    final box = cell.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(cell).overlay!.context.findRenderObject()! as RenderBox;
    final at = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    final chosen = await showMenu<_Period>(
      context: cell,
      position: RelativeRect.fromLTRB(
        at.left + 12,
        at.bottom + 4,
        overlay.size.width - at.left - 12,
        0,
      ),
      items: [
        for (final period in _Period.values)
          PopupMenuItem(value: period, child: Text(period.label)),
      ],
    );
    if (chosen == null || !cell.mounted) return;
    final now = DateTime.now();
    switch (chosen) {
      case _Period.month:
        onDays(monthOf(now));
      case _Period.before:
        onDays(monthOf(DateTime(now.year, now.month - 1)));
      case _Period.year:
        onDays((from: DateTime(now.year), to: DateTime(now.year, 12, 31)));
      case _Period.ever:
        onDays(null);
      case _Period.chosen:
        final range = await askForDays(
          cell,
          present: days == null
              ? null
              : DateTimeRange(start: days!.from, end: days!.to),
        );
        if (range != null) onDays((from: range.start, to: range.end));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    return ColoredBox(
      color: colors.raised,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.5,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 10,
                child: Builder(
                  builder: (cell) => Semantics(
                    button: true,
                    hint: 'Changes the period',
                    child: InkWell(
                      onTap: () => _choosePeriod(cell),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 16,
                        ),
                        child: Center(
                          child: Text(
                            daysText(days),
                            textAlign: TextAlign.center,
                            style: text.titleSmall!.copyWith(
                              color: colors.onBrandSoft,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              VerticalDivider(width: 1, color: colors.outline),
              Expanded(
                flex: 18,
                child: Stack(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _side(context, Direction.credit)),
                        Expanded(child: _side(context, Direction.debit)),
                      ],
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedAlign(
                          duration: isStill(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          alignment: direction == Direction.credit
                              ? Alignment.bottomLeft
                              : Alignment.bottomRight,
                          child: FractionallySizedBox(
                            widthFactor: 0.5,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: CustomPaint(
                                size: const Size(24, 11),
                                painter: _Notch(colors.page),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _side(BuildContext context, Direction side) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final isCredit = side == Direction.credit;
    final isChosen = side == direction;
    final ink = isCredit ? colors.income : colors.expense;
    return Semantics(
      button: true,
      selected: isChosen,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onDirection(side);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 14, 6, 18),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                directionLabel(side),
                style: text.titleSmall!.copyWith(
                  color: ink,
                  fontWeight: isChosen ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatRupees(isCredit ? totals.income : totals.expense),
                  style: text.titleMedium!.copyWith(
                    fontWeight: FontWeight.w400,
                    fontFeatures: figures,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small triangle that looks cut out of what it lies on.
class _Notch extends CustomPainter {
  _Notch(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..close(),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_Notch old) => old.color != color;
}
