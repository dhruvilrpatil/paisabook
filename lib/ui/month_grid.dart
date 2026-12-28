import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The days of a month. The more happened on a day, the stronger its disc: green
/// when more came in, red when more went out.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.weights,
    required this.chosen,
    required this.onChosen,
    required this.describe,
  });

  final DateTime month;
  final DateTime today;

  /// How much happened, from 0 to 1, for every day on which something did. Below 0
  /// when more went out than came in.
  final Map<int, double> weights;
  final int? chosen;

  /// Null when the chosen day is touched again.
  final ValueChanged<int?> onChosen;

  /// What happened on a day, for screen readers.
  final String Function(int day) describe;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final words = MaterialLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodySmall!;
    final first = words.firstDayOfWeekIndex;
    // DateTime counts from Monday as 1, these names from Sunday as 0.
    final empty = (DateTime(month.year, month.month).weekday - first) % 7;
    final days = DateTime(month.year, month.month + 1, 0).day;
    return Column(
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Text(
                    words.narrowWeekdays[(first + i) % 7],
                    textAlign: TextAlign.center,
                    style: style,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        for (var week = 0; week * 7 < empty + days; week++)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _cell(
                    context,
                    colors,
                    style,
                    week * 7 + i - empty + 1,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _cell(
    BuildContext context,
    PaisaColors colors,
    TextStyle style,
    int day,
  ) {
    const height = 32.0;
    if (day < 1 || day > DateTime(month.year, month.month + 1, 0).day) {
      return const SizedBox(height: height);
    }
    final weight = weights[day];
    final isChosen = day == chosen;
    final isToday = today == DateTime(month.year, month.month, day);
    final face = Container(
      height: height - 4,
      width: height - 4,
      margin: const EdgeInsets.symmetric(vertical: 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isChosen
            ? colors.fill
            : weight == null
            ? null
            : (weight < 0 ? HeadMarks.expense : HeadMarks.income).withValues(
                alpha: 0.18 + 0.25 * weight.abs(),
              ),
        border: isToday ? Border.all(color: colors.ink) : null,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '$day',
          style: style.copyWith(
            color: isChosen
                ? colors.onFill
                : weight == null
                ? colors.muted
                : colors.ink,
            fontFeatures: figures,
          ),
        ),
      ),
    );
    if (weight == null) return Center(child: ExcludeSemantics(child: face));
    final date = DateTime(month.year, month.month, day);
    return Semantics(
      button: true,
      selected: isChosen,
      label: '${DateFormat('d MMMM').format(date)}, ${describe(day)}',
      excludeSemantics: true,
      onTap: () => onChosen(isChosen ? null : day),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => onChosen(isChosen ? null : day),
        child: Center(child: face),
      ),
    );
  }
}
