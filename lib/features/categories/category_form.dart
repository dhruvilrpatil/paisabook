import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/action_state.dart';
import '../../app/providers.dart';
import '../../domain/calculator.dart';
import '../../domain/category.dart';
import '../../domain/entry_event.dart' show maxCategoryLength;
import '../../domain/money.dart';
import '../../ui/glide_select.dart';
import '../../ui/theme.dart';
import 'category_scope.dart';

/// Adds a category, inside [upper] if that is given, or changes [editing]. Returns
/// the name once it is saved.
Future<String?> showCategoryForm(
  BuildContext context,
  BookKey book, {
  Category? editing,
  String name = '',
  String? upper,
}) => showDialog<String>(
  context: context,
  builder: (_) =>
      CategoryForm(book, editing: editing, name: name, upper: upper),
);

class CategoryForm extends ConsumerStatefulWidget {
  const CategoryForm(
    this.book, {
    super.key,
    this.editing,
    this.name = '',
    this.upper,
  });

  final BookKey book;
  final Category? editing;
  final String name;
  final String? upper;

  @override
  ConsumerState<CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends ConsumerState<CategoryForm>
    with ActionState<CategoryForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: widget.editing?.label ?? widget.name,
  );
  late final _limit = TextEditingController(
    text: switch (widget.editing?.limitMinor) {
      final limit? => rupeesForInput(limit),
      null => '',
    },
  );
  late String? _upper = widget.editing?.upper ?? widget.upper;

  /// Null as long as nobody chose one.
  late String? _sign = widget.editing?.sign;

  @override
  void initState() {
    super.initState();
    // The letter in the picture follows what is typed.
    _name.addListener(_redraw);
  }

  void _redraw() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _limit.dispose();
    super.dispose();
  }

  BookCategories get _all => ref.read(categoriesProvider(widget.book));

  String get _label => _name.text.trim();

  /// The one that is changed, or a removed one that comes back as it was.
  Category? get _known => widget.editing ?? _all.find(_label, upper: _upper);

  Category get _result {
    final known = _known;
    return Category(
      known?.name ??
          (_upper == null ? _label : Category.inside(_upper!, _label)),
      tone: known?.tone ?? _all.freeTone,
      upper: _upper,
      sign: _sign ?? known?.sign,
      limitMinor: _limit.text.trim().isEmpty
          ? null
          : calculateRupees(_limit.text),
    );
  }

  Future<void> _save() async {
    if (!checkForm(_form)) return;
    final category = _result;
    final saved = await run(() async {
      final store = await ref.read(ledgerStoreProvider(widget.book.$1).future);
      await store.saveCategories(widget.book.$2, keep: [category]);
    });
    if (saved && mounted) Navigator.pop(context, category.name);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final all = ref.watch(categoriesProvider(widget.book));
    final editing = widget.editing;
    // One that has others below it stays at the top. And where the place is a part
    // of the name, entries have stored it.
    final canMove =
        editing == null ||
        editing.label == editing.name && all.below(editing).isEmpty;
    final uppers = [
      for (final each in all.tops)
        if (each.key != editing?.key) each.name,
    ];
    // Another way of writing the name still means the same category.
    final upper = uppers
        .where((name) => Category.keyOf(name) == Category.keyOf(_upper ?? ''))
        .firstOrNull;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      constraints: const BoxConstraints(maxWidth: 420),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CategoryMark(_name.text, _result, size: 44),
                  const SizedBox(width: 14),
                  Expanded(
                    // Larger letters would break the word in two.
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.3,
                      child: Semantics(
                        header: true,
                        namesRoute: true,
                        child: Text(
                          editing?.label ??
                              (widget.upper == null
                                  ? 'New category'
                                  : 'New subcategory'),
                          style: text.titleLarge,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: busy ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Entries store the name, so it cannot change later.
              if (editing == null) ...[
                TextFormField(
                  key: const Key('category-name'),
                  controller: _name,
                  enabled: !busy,
                  autofocus: true,
                  maxLength: maxCategoryLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    counterText: '',
                    semanticCounterText: '',
                  ),
                  validator: (value) {
                    if (_label.isEmpty) return 'Enter a name.';
                    if (_result.name.length > maxCategoryLength) {
                      return 'Use a shorter name.';
                    }
                    return _known?.hidden ?? true
                        ? null
                        : 'There is already a category with this name.';
                  },
                ),
                const SizedBox(height: 14),
              ],
              if (canMove) ...[
                GlideSelect<String?>(
                  label: 'Upper category',
                  value: upper,
                  options: {
                    null: 'None',
                    for (final name in uppers) name: name,
                  },
                  onChanged: busy
                      ? null
                      : (name) => setState(() => _upper = name),
                ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                key: const Key('category-limit'),
                controller: _limit,
                enabled: !busy,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Monthly limit',
                  helperText: 'Leave empty for none.',
                  prefixText: '₹ ',
                ),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ||
                        calculateRupees(value!) != null
                    ? null
                    : 'Enter an amount like 5000, without commas.',
              ),
              const SizedBox(height: 18),
              Text('Picture', style: text.bodySmall),
              const SizedBox(height: 6),
              SizedBox(
                // Ends in the middle of a row, so that more can be expected.
                height: 188,
                child: GridView.extent(
                  maxCrossAxisExtent: 56,
                  children: [
                    for (final sign in {
                      letterSign,
                      // Those that are likely to be wanted, where they are seen.
                      signOf(_label, null),
                      signOf(_label, editing?.sign),
                      ...signs.keys,
                    })
                      _picture(sign, _result),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Only you see this, on all your devices. Other members see only '
                'the name.',
                style: text.bodySmall,
              ),
              problemText(),
              const SizedBox(height: 18),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 8,
                overflowSpacing: 8,
                children: [
                  FilledButton(
                    key: const Key('category-save'),
                    onPressed: busy ? null : _save,
                    child: Text(editing == null ? 'Add' : 'Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _picture(String sign, Category result) {
    final colors = PaisaColors.of(context);
    final chosen = sign == signOf(result.label, result.sign);
    return Semantics(
      button: true,
      selected: chosen,
      label: sign == letterSign ? 'First letter' : sign,
      excludeSemantics: true,
      onTap: busy ? null : () => setState(() => _sign = sign),
      child: InkResponse(
        onTap: busy ? null : () => setState(() => _sign = sign),
        child: Center(
          child: Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: chosen ? colors.brand : Colors.transparent,
                width: 2,
              ),
            ),
            child: sign == letterSign
                ? Text(
                    'Aa',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontSize: 17, color: colors.ink),
                  )
                : Icon(
                    signs[sign],
                    size: 24,
                    color: chosen ? colors.tone(result.tone) : colors.muted,
                  ),
          ),
        ),
      ),
    );
  }
}
