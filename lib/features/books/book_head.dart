import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../data/local/ledger_store.dart';
import '../../domain/category.dart';
import '../../domain/figures.dart';
import '../../domain/money.dart';
import '../../domain/trend.dart';
import '../../ui/balance_ribbon.dart';
import '../../ui/donut.dart';
import '../../ui/icon_rail.dart';
import '../../ui/month_bars.dart';
import '../../ui/month_grid.dart';
import '../../ui/motion.dart';
import '../../ui/rolling_figures.dart';
import '../../ui/rubber_segment.dart';
import '../../ui/slosh_gauge.dart';
import '../../ui/status_mark.dart';
import '../../ui/theme.dart';
import '../categories/category_scope.dart';
import '../entries/entry_labels.dart';

/// What can be shown on the aurora above the entries.
enum HeadView {
  month(Icons.donut_large, 'Categories of a month'),
  overview(Icons.account_balance_wallet_outlined, 'Balance'),
  trend(Icons.show_chart, 'Balance over time'),
  calendar(Icons.calendar_month_outlined, 'Calendar'),
  bars(Icons.bar_chart, 'Month by month');

  const HeadView(this.icon, this.label);

  final IconData icon;
  final String label;
}

/// The head of a book: a column of signs, and beside it what they stand for.
class BookHead extends StatefulWidget {
  const BookHead({
    super.key,
    required this.view,
    required this.onView,
    required this.sums,
    required this.archived,
    required this.isSyncing,
    required this.entries,
    required this.figures,
    required this.day,
    required this.onDay,
    required this.onDistribution,
  });

  final HeadView view;
  final ValueChanged<HeadView> onView;
  final BookSums sums;
  final bool archived;

  /// While changes are on their way, the status line says so. Only when they have
  /// to wait is the confirmed balance told as well. The page would otherwise move
  /// with every entry.
  final bool isSyncing;

  /// Everything in the book, newest first. The same list means nothing changed.
  final List<EntryItem> entries;
  final BookFigures figures;

  /// The day whose entries are shown below, if only one is.
  final DateTime? day;
  final ValueChanged<DateTime?> onDay;

  /// Opens all categories of a month.
  final ValueChanged<DateTime> onDistribution;

  @override
  State<BookHead> createState() => _BookHeadState();
}

class _BookHeadState extends State<BookHead> {
  /// Null until someone chooses a month.
  DateTime? _chosenMonth;
  int? _part;
  int? _period;

  /// Null when it has to be calculated again.
  ({DateTime today, Trend year})? _known;

  static DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void didUpdateWidget(BookHead old) {
    super.didUpdateWidget(old);
    if (identical(old.entries, widget.entries)) return;
    _known = null;
    _part = null;
  }

  /// This month. While it is still empty, the newest one before it that is not.
  DateTime get _month {
    if (_chosenMonth case final month?) return month;
    final now = DateTime(_today.year, _today.month);
    final months = widget.figures.months.keys;
    if (months.contains(now)) return now;
    return months
            .where((month) => month.isBefore(now))
            .fold<DateTime?>(
              null,
              (a, b) => a == null || b.isAfter(a) ? b : a,
            ) ??
        now;
  }

  void _setMonth(DateTime month) => setState(() {
    _chosenMonth = month;
    _part = null;
  });

  Trend get _year {
    final today = _today;
    if (_known case final known? when known.today == today) return known.year;
    final year = Trend.of(
      [
        for (final entry in widget.entries)
          if (!entry.deleted)
            (entry.values.occurredAtMicros!, entry.values.money!),
      ],
      today: today,
      days: 365,
    );
    _known = (today: today, year: year);
    return year;
  }

  @override
  Widget build(BuildContext context) {
    final view = KeyedSubtree(
      key: ValueKey(widget.view),
      child: switch (widget.view) {
        HeadView.month => _categories(context),
        HeadView.overview => _overview(context),
        HeadView.trend => _trend(context),
        HeadView.calendar => _calendar(context),
        HeadView.bars => _bars(context),
      },
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconRail<HeadView>(
            value: widget.view,
            options: {
              for (final view in HeadView.values) view: (view.icon, view.label),
            },
            onChanged: widget.onView,
          ),
          const SizedBox(width: 14),
          Expanded(
            // Charts have to keep their shape. Their words are also in the list
            // below, where they grow without a limit.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: widget.view == HeadView.overview ? 9 : 1.35,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: IconRail.slot * HeadView.values.length,
                ),
                child: isStill(context)
                    ? view
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        layoutBuilder: (now, before) => Stack(
                          alignment: Alignment.topLeft,
                          children: [...before, ?now],
                        ),
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween(
                              begin: const Offset(0.06, 0),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                        child: view,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- Months

  /// Reaches from the oldest month with entries to the newest one, and to this month.
  Widget _monthSwitch(BuildContext context, DateTime month) {
    final now = DateTime(_today.year, _today.month);
    final months = widget.figures.months.keys;
    return Row(
      children: [
        IconButton(
          onPressed: month.isAfter(now) || months.any(month.isAfter)
              ? () => _setMonth(DateTime(month.year, month.month - 1))
              : null,
          icon: const Icon(Icons.chevron_left),
          tooltip: 'Month before',
        ),
        Expanded(
          child: Text(
            DateFormat('MMMM y').format(month),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        IconButton(
          onPressed: month.isBefore(now) || months.any(month.isBefore)
              ? () => _setMonth(DateTime(month.year, month.month + 1))
              : null,
          icon: const Icon(Icons.chevron_right),
          tooltip: 'Month after',
        ),
      ],
    );
  }

  Widget _categories(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final month = _month;
    final figures = widget.figures.month(month);
    // Income only when there is nothing else to show. The page behind the middle
    // has both.
    final isExpense =
        figures.totals.expense > BigInt.zero ||
        figures.totals.income == BigInt.zero;
    final direction = isExpense ? Direction.debit : Direction.credit;
    final categories = CategoryScope.of(context);
    // A category counts together with all inside it. “food” and “Food” are the
    // same.
    final byTop = <String, Totals>{};
    final inside = <String, Map<String, Totals>>{};
    for (final MapEntry(:key, :value) in figures.categories.entries) {
      final name = categories.nameOf(key);
      final top = categories.topOf(key);
      byTop[top] = (byTop[top] ?? Totals.zero) + value;
      final parts = inside[top] ??= {};
      parts[name] = (parts[name] ?? Totals.zero) + value;
    }
    final shares = largestShares(byTop, direction);
    final part = _part == null || _part! >= shares.length ? null : _part;
    final total = isExpense ? figures.totals.expense : figures.totals.income;
    String name(Share share) => switch (share.name) {
      null => 'The rest',
      final name => categoryLabel(name),
    };
    Color inkOf(Share share) =>
        switch (share.name == null ? null : categories[share.name!]) {
          final known? => colors.tone(known.tone),
          null => colors.muted,
        };
    // What the chosen part consists of, beside the ring.
    final named = {for (final share in shares) share.name};
    final parts = part == null
        ? const <Share>[]
        : largestShares(switch (shares[part].name) {
            final name? => inside[name]!,
            null => {
              for (final MapEntry(:key, :value) in byTop.entries)
                if (!named.contains(key)) key: value,
            },
          }, direction);
    final isOpen = parts.any((each) => each.name != shares[part!].name);
    final caption = text.bodySmall!.copyWith(
      color: colors.ink,
      letterSpacing: 0.4,
      height: 1.25,
    );
    return Column(
      children: [
        _monthSwitch(context, month),
        LayoutBuilder(
          builder: (context, constraints) {
            final size = (constraints.maxWidth * 0.58).clamp(120.0, 184.0);
            return Row(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Donut(
                      size: size,
                      shares: [
                        for (final share in shares) share.tenThousandths,
                      ],
                      colors: [for (final share in shares) inkOf(share)],
                      chosen: part,
                      onChosen: (part) => setState(() => _part = part),
                      child: Column(
                        children: [
                          Text(
                            part == null
                                ? DateFormat('MMMM').format(month).toUpperCase()
                                : name(shares[part]),
                            style: caption,
                          ),
                          if (total > BigInt.zero)
                            RollingFigures(
                              formatRupees(
                                part == null ? total : shares[part].amount,
                              ),
                              style: text.titleMedium,
                            ),
                          Row(
                            children: [
                              Text(
                                isExpense ? 'EXPENSE' : 'INCOME',
                                style: caption,
                              ),
                              Icon(
                                Icons.chevron_right,
                                size: 15,
                                color: colors.muted,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // The middle leads to all categories.
                    Semantics(
                      button: true,
                      label: 'Category distribution',
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => widget.onDistribution(month),
                          child: SizedBox.square(dimension: size * 0.46),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: shares.isEmpty
                      ? Text(
                          'No data',
                          style: caption.copyWith(color: colors.muted),
                          textAlign: TextAlign.center,
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (i, share)
                                in (isOpen ? parts : shares).indexed)
                              _legend(
                                isOpen
                                    ? Category.labelOf(name(share))
                                    : name(share),
                                formatRupees(share.amount),
                                inkOf(share),
                                isChosen: !isOpen && i == part,
                                onTap: () => setState(
                                  () => _part = isOpen || i == part ? null : i,
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _legend(
    String name,
    String amount,
    Color ink, {
    required bool isChosen,
    required VoidCallback onTap,
  }) {
    final colors = PaisaColors.of(context);
    final style = Theme.of(context).textTheme.bodySmall!;
    return Semantics(
      selected: isChosen,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          // Only marks what is read out anyway.
          excludeFromSemantics: true,
          onTap: onTap,
          borderRadius: const BorderRadius.all(Radius.circular(8)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: ink),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style.copyWith(color: colors.ink, height: 1.2),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          amount,
                          style: style.copyWith(
                            fontFeatures: figures,
                            height: 1.2,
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
      ),
    );
  }

  Widget _calendar(BuildContext context) {
    final month = _month;
    final days = widget.figures.month(month).days;
    BigInt size(Totals totals) => totals.income + totals.expense;
    final most = days.values
        .map(size)
        .fold(BigInt.one, (a, b) => a > b ? a : b);
    final day = widget.day;
    return Column(
      children: [
        _monthSwitch(context, month),
        MonthGrid(
          month: month,
          today: _today,
          weights: {
            for (final MapEntry(:key, :value) in days.entries)
              key:
                  (size(value) * BigInt.from(100) ~/ most).toInt() /
                  (value.balance.isNegative ? -100 : 100),
          },
          chosen:
              day != null && day.year == month.year && day.month == month.month
              ? day.day
              : null,
          onChosen: (day) => widget.onDay(
            day == null ? null : DateTime(month.year, month.month, day),
          ),
          describe: (day) => signedSum(days[day]!.balance),
        ),
      ],
    );
  }

  Widget _bars(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = PaisaColors.of(context);
    final month = _month;
    final months = monthsAround(
      now: _today,
      chosen: month,
      first: widget.figures.months.keys.fold<DateTime?>(
        null,
        (a, b) => a == null || b.isBefore(a) ? b : a,
      ),
    );
    final totals = widget.figures.month(month).totals;
    Widget line(String label, BigInt amount, Color color) => MergeSemantics(
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.all(Radius.circular(2)),
            ),
          ),
          const SizedBox(width: 8),
          Text(label, style: text.bodySmall),
          const SizedBox(width: 12),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatRupees(amount),
                  style: text.bodySmall!.copyWith(
                    color: colors.ink,
                    fontFeatures: figures,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        MonthBars(
          months: [
            for (final each in months)
              (
                name: DateFormat('MMM').format(each),
                totals: widget.figures.month(each).totals,
                words: _inWords(each, widget.figures.month(each).totals),
              ),
          ],
          chosen: months.indexOf(month),
          onChosen: (i) => _setMonth(months[i]),
        ),
        const SizedBox(height: 10),
        Text(DateFormat('MMMM y').format(month), style: text.titleSmall),
        const SizedBox(height: 2),
        line('Income', totals.income, HeadMarks.income),
        line('Expense', totals.expense, HeadMarks.expense),
      ],
    );
  }

  static String _inWords(DateTime month, Totals totals) =>
      '${DateFormat('MMMM y').format(month)}, '
      'income ${formatRupees(totals.income)}, '
      'expense ${formatRupees(totals.expense)}';

  // ------------------------------------------------------------ Balance

  Widget _overview(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = PaisaColors.of(context);
    final quiet = text.bodyMedium!.copyWith(color: colors.muted);
    final totals = widget.sums.provisional;
    final percent = spentPercent(totals);
    Widget note(Mark mark, String words) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: StatusMark(mark, size: 18, color: colors.waiting),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(words, style: quiet)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Balance', style: quiet),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: RollingFigures(
                  formatRupees(totals.balance),
                  style: text.displaySmall,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            if (percent != null) ...[
              SloshGauge(percent: percent, width: 46, height: 88),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _side(context, 'Income', totals.income, colors.income),
                  const SizedBox(height: 6),
                  _side(context, 'Expense', totals.expense, colors.expense),
                  if (percent != null) ...[
                    const SizedBox(height: 8),
                    Text(spentText(percent), style: quiet),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (widget.sums.provisional != widget.sums.confirmed &&
            !widget.isSyncing)
          note(
            Mark.waiting,
            'Includes unsent changes. Confirmed balance: '
            '${formatRupees(widget.sums.confirmed.balance)}',
          ),
        if (widget.archived)
          note(Mark.idle, 'Archived. Nothing can be changed.'),
      ],
    );
  }

  /// One side of the account. The amounts of both line up on the right.
  Widget _side(BuildContext context, String label, BigInt amount, Color ink) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Text(
            label,
            style: text.bodyMedium!.copyWith(
              color: PaisaColors.of(context).muted,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: RollingFigures(
              formatRupees(amount),
              style: text.titleMedium!.copyWith(color: ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trend(BuildContext context) {
    final year = _year;
    // A month, unless all that happened in the last year was before that.
    final days = _period ?? (year.last(30).isFlat ? 365 : 30);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BalanceRibbon(trend: year.last(days)),
        const SizedBox(height: 6),
        RubberSegment<int>(
          label: 'Period',
          value: days,
          options: const {7: '7 days', 30: '30 days', 365: '1 year'},
          onChanged: (days) => setState(() => _period = days),
        ),
      ],
    );
  }
}
