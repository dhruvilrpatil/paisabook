import 'dart:math';

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../data/local/ledger_store.dart';
import '../../domain/money.dart';
import '../../ui/status_mark.dart';
import '../../ui/theme.dart';
import '../categories/category_scope.dart';
import 'entry_labels.dart';

/// The entries of one calendar day.
class EntryDay {
  EntryDay(this.day);

  final DateTime day;
  final List<EntryItem> entries = [];

  BigInt get net => entries.fold(
    BigInt.zero,
    (sum, entry) => sum + Totals.of(entry.values.money!).balance,
  );
}

/// The days of one month that have entries.
class EntryMonth {
  EntryMonth(this.month);

  /// Its first day.
  final DateTime month;
  final List<EntryDay> days = [];

  late final BigInt net = days.fold(BigInt.zero, (sum, day) => sum + day.net);
}

/// Splits [entries], sorted newest first, into months and days.
List<EntryMonth> groupByMonth(Iterable<EntryItem> entries) {
  final months = <EntryMonth>[];
  EntryDay? day;
  var start = 0;
  for (final entry in entries) {
    final at = entry.values.occurredAtMicros!;
    // Looking up the day of every entry would be slow in a large book.
    if (day == null || at < start) {
      day = EntryDay(localDay(at));
      start = day.day.microsecondsSinceEpoch;
      final month = DateTime(day.day.year, day.day.month);
      if (months.isEmpty || months.last.month != month) {
        months.add(EntryMonth(month));
      }
      months.last.days.add(day);
    }
    day.entries.add(entry);
  }
  return months;
}

/// Where the line of the timeline stands: amounts to its left, words to its right.
double timelineAt(double width) => (width * 0.375).clamp(124, 200).toDouble();

/// A piece of the line, as high as whatever it stands behind.
class _Line extends CustomPainter {
  _Line(this.x, this.color, {this.from = 0, this.to = 1});

  final double x;
  final Color color;

  /// Where it begins and ends, as a part of the height.
  final double from;
  final double to;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawLine(
    Offset(x, size.height * from),
    Offset(x, size.height * to),
    Paint()
      ..color = color
      ..strokeWidth = 1.2,
  );

  @override
  bool shouldRepaint(_Line old) =>
      old.x != x || old.color != color || old.from != from || old.to != to;
}

Color _lineColor(PaisaColors colors) => colors.brand.withValues(alpha: 0.45);

/// Names a month and what it brought. Stays on top while its entries pass below.
class MonthBar extends SliverPersistentHeaderDelegate {
  MonthBar(
    this.month, {
    required this.line,
    required this.scale,
    required this.isFiltered,
  });

  final EntryMonth month;
  final double line;

  /// How much larger the reader has made the text.
  final double scale;

  /// Then the sum is not that of the whole month.
  final bool isFiltered;

  @override
  double get minExtent => 40 * max(scale, 1);

  @override
  double get maxExtent => minExtent;

  @override
  bool shouldRebuild(MonthBar old) =>
      old.month != month ||
      old.line != line ||
      old.scale != scale ||
      old.isFiltered != isFiltered;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final first = month.month;
    final last = DateTime(first.year, first.month + 1, 0).day;
    // The bar is dark on every page, so its ring is always a light blue.
    final ring = PaisaColors.head.brand;
    return ColoredBox(
      color: colors.bar,
      child: CustomPaint(
        painter: _Line(line, ring.withValues(alpha: 0.45), from: 0.5),
        child: Semantics(
          header: true,
          label:
              '${DateFormat('MMMM y').format(first)}, '
              '${isFiltered ? 'filtered ' : ''}${signedSum(month.net)}',
          excludeSemantics: true,
          child: Row(
            children: [
              SizedBox(
                width: line - 14,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          if (isFiltered) ...[
                            Icon(
                              Icons.filter_list,
                              size: 16,
                              color: colors.onBar,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            signedSum(month.net),
                            style: text.titleMedium!.copyWith(
                              color: colors.onBar,
                              fontWeight: FontWeight.w400,
                              fontFeatures: figures,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.symmetric(horizontal: 9.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.bar,
                  border: Border.all(color: ring, width: 1.8),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '1–$last ${DateFormat('MMMM y').format(first)}',
                        style: text.bodyMedium!.copyWith(
                          color: colors.onBar,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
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

/// Names a day, with its sum when there is something to add up.
class DayRow extends StatelessWidget {
  const DayRow(
    this.day, {
    super.key,
    required this.line,
    required this.showNet,
  });

  final EntryDay day;
  final double line;
  final bool showNet;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final title = dayTitle(day.day, DateTime(now.year, now.month, now.day));
    final date = DateFormat('d MMMM').format(day.day);
    final net = showNet && day.entries.length > 1 ? signedSum(day.net) : null;
    return Semantics(
      header: true,
      label: [date, title, if (net != null) 'Day total $net'].join(', '),
      excludeSemantics: true,
      child: ColoredBox(
        color: colors.page,
        child: CustomPaint(
          painter: _Line(line, _lineColor(colors)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                SizedBox(
                  width: line - 10,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        date.toUpperCase(),
                        style: text.bodySmall!.copyWith(
                          fontSize: 13.5,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 10,
                      children: [
                        if (net != null)
                          Text(
                            net,
                            style: text.bodySmall!.copyWith(
                              fontSize: 13.5,
                              fontFeatures: figures,
                            ),
                          ),
                        Text(
                          title,
                          style: text.bodySmall!.copyWith(
                            fontSize: 13.5,
                            color: colors.brand,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The category of an entry in its own colour. A screen reader hears here whether
/// it is income or expense.
class CategoryBadge extends StatelessWidget {
  const CategoryBadge(
    this.category,
    this.direction, {
    super.key,
    this.size = 38,
  });

  final String category;
  final Direction direction;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: directionLabel(direction),
    child: CategoryMark(
      category,
      CategoryScope.of(context)[category],
      size: size,
    ),
  );
}

/// One entry: its amount left of the line, what it was for on the right.
class EntryRow extends StatelessWidget {
  const EntryRow(
    this.entry, {
    super.key,
    required this.line,
    required this.onTap,
  });

  final EntryItem entry;
  final double line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final values = entry.values;
    final money = values.money!;
    final isWaiting = entry.pendingCount > 0;
    const badge = 38.0;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: CustomPaint(
          painter: _Line(line, _lineColor(colors)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                SizedBox(
                  width: line - badge / 2,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12, right: 10),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        signedAmount(money),
                        style: text.titleMedium!.copyWith(
                          fontFeatures: figures,
                          color: entry.deleted
                              ? colors.muted
                              : money.direction == Direction.credit
                              ? colors.income
                              : colors.expense,
                          decoration: entry.deleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
                CategoryBadge(values.category!, money.direction, size: badge),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            categoryLabel(values.category!),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleMedium,
                          ),
                          Text(
                            formatTime(localTime(values.occurredAtMicros!)),
                            style: text.bodySmall!.copyWith(fontSize: 12.5),
                          ),
                          if (values.place != null)
                            Icon(
                              Icons.location_on_outlined,
                              size: 14,
                              color: colors.muted,
                              semanticLabel: 'with its place',
                            ),
                        ],
                      ),
                      Row(
                        children: [
                          if (isWaiting) ...[
                            const StatusMark(Mark.waiting, size: 14),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  // First, so a long note never cuts it off.
                                  if (isWaiting)
                                    TextSpan(
                                      text: 'Not sent yet · ',
                                      style: TextStyle(color: colors.waiting),
                                    ),
                                  TextSpan(
                                    text: [
                                      paymentLabel(values.paymentMode!),
                                      if (values.note!.isNotEmpty) values.note!,
                                      if (entry.deleted) 'Deleted',
                                    ].join(' · '),
                                  ),
                                ],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Stands where the first entry will be.
class EmptyRow extends StatelessWidget {
  const EmptyRow(this.text, {super.key, required this.line});

  final String text;
  final double line;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return CustomPaint(
      painter: _Line(line, _lineColor(colors), to: 0.4),
      child: ColoredBox(
        color: Colors.transparent,
        child: Padding(
          padding: EdgeInsets.fromLTRB(line - 14, 28, 24, 28),
          child: Row(
            children: [
              ColoredBox(
                color: colors.page,
                child: Icon(Icons.flag_outlined, size: 28, color: colors.brand),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.bodyLarge!
                      .copyWith(color: colors.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
