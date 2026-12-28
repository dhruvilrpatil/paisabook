import 'package:material_ui/material_ui.dart';

import '../../data/local/ledger_store.dart' show EntryItem;
import '../../domain/category.dart';
import '../../domain/entry_event.dart';
import '../../domain/entry_filter.dart';
import '../../domain/money.dart';
import '../../ui/calendar.dart';
import '../../ui/glide_select.dart';
import '../../ui/rubber_segment.dart';
import '../../ui/squish_switch.dart';
import 'entry_labels.dart';

/// Asks what to show. Offers the categories that [entries] use, and those they stand
/// inside.
Future<EntryFilter?> askForFilter(
  BuildContext context, {
  required EntryFilter initial,
  required List<EntryItem> entries,
  required BookCategories known,
}) => showDialog<EntryFilter>(
  context: context,
  builder: (_) => FilterDialog(
    initial: initial,
    categories: {
      for (final entry in entries) ...[
        known.nameOf(entry.values.category!),
        known.topOf(entry.values.category!),
      ],
    }.toList()..sort(),
  ),
);

class FilterDialog extends StatefulWidget {
  const FilterDialog({
    super.key,
    required this.initial,
    required this.categories,
  });

  final EntryFilter initial;
  final List<String> categories;

  @override
  State<FilterDialog> createState() => _FilterDialogState();
}

class _FilterDialogState extends State<FilterDialog> {
  late Direction? _direction = widget.initial.direction;
  late String? _category = widget.initial.category;
  late PaymentMode? _mode = widget.initial.paymentMode;
  late DateTime? _from = widget.initial.from;
  late DateTime? _to = widget.initial.to;
  late bool _deleted = widget.initial.deleted;

  Future<void> _pickDays() async {
    final range = await askForDays(
      context,
      present: _from != null && _to != null
          ? DateTimeRange(start: _from!, end: _to!)
          : null,
    );
    if (range == null || !mounted) return;
    setState(() {
      _from = range.start;
      _to = range.end;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 600;
    return Dialog(
      // Within reach of a thumb on phones.
      alignment: isWide ? Alignment.center : Alignment.bottomCenter,
      insetPadding: EdgeInsets.all(isWide ? 40 : 12),
      constraints: const BoxConstraints(maxWidth: 440),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              namesRoute: true,
              child: Text(
                'Filter entries',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 18),
            RubberSegment<Direction?>(
              label: 'Type',
              value: _direction,
              options: {
                null: 'Any',
                for (final d in [Direction.debit, Direction.credit])
                  d: directionLabel(d),
              },
              onChanged: (chosen) => setState(() => _direction = chosen),
            ),
            const SizedBox(height: 18),
            GlideSelect<String?>(
              label: 'Category',
              value: _category,
              options: {
                null: 'Any',
                for (final c in {...widget.categories, ?_category})
                  c: categoryLabel(c),
              },
              onChanged: (chosen) => setState(() => _category = chosen),
            ),
            const SizedBox(height: 16),
            GlideSelect<PaymentMode?>(
              label: 'Payment',
              value: _mode,
              options: {
                null: 'Any',
                for (final m in PaymentMode.values) m: paymentLabel(m),
              },
              onChanged: (chosen) => setState(() => _mode = chosen),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickDays,
              icon: const Icon(Icons.calendar_today, size: 20),
              label: Text(
                _from == null || _to == null
                    ? 'Any date'
                    : '${formatDay(_from!)} to ${formatDay(_to!)}',
              ),
            ),
            const SizedBox(height: 8),
            SquishSwitch(
              label: 'Show deleted entries',
              value: _deleted,
              onChanged: (value) => setState(() => _deleted = value),
            ),
            const SizedBox(height: 16),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: 8,
              overflowSpacing: 8,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context, const EntryFilter()),
                  child: const Text('Clear all'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(
                    context,
                    EntryFilter(
                      direction: _direction,
                      category: _category,
                      paymentMode: _mode,
                      from: _from,
                      to: _to,
                      deleted: _deleted,
                      text: widget.initial.text,
                    ),
                  ),
                  child: const Text('Apply'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
