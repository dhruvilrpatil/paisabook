import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/action_state.dart';
import '../../app/message_screen.dart';
import '../../app/place_finder.dart';
import '../../app/providers.dart';
import '../../data/local/account_namespace.dart';
import '../../data/local/ledger_store.dart';
import '../../domain/book.dart';
import '../../domain/calculator.dart';
import '../../domain/category.dart';
import '../../domain/entry_event.dart';
import '../../domain/money.dart';
import '../../domain/reducer.dart';
import '../../ui/amount_size.dart';
import '../../ui/calendar.dart';
import '../../ui/glide_select.dart';
import '../../ui/keypad.dart';
import '../../ui/motion.dart';
import '../../ui/rubber_segment.dart';
import '../../ui/theme.dart';
import '../books/book_gate.dart';
import '../categories/category_list.dart';
import '../categories/category_menu.dart';
import '../categories/category_scope.dart';
import 'entry_labels.dart';
import 'place_line.dart';
import 'timeline.dart' show CategoryBadge;

/// Values to start a new entry from, such as a deleted or refused one.
class EntryTemplate {
  const EntryTemplate(this.values, {this.replacesUnsent});

  final EntryPatch values;

  /// The refused change this one replaces. It is discarded once this is saved.
  final int? replacesUnsent;
}

class NewEntryScreen extends StatelessWidget {
  const NewEntryScreen({
    super.key,
    required this.ledgerId,
    this.template,
    this.direction,
    this.mode,
  });

  final String ledgerId;
  final EntryTemplate? template;
  final Direction? direction;
  final PaymentMode? mode;

  @override
  Widget build(BuildContext context) => BookGate(
    ledgerId: ledgerId,
    builder: (account, book) =>
        _writable(book) ??
        EntryForm(
          account,
          book,
          template: template,
          direction: direction,
          mode: mode,
        ),
  );
}

class EditEntryScreen extends StatelessWidget {
  const EditEntryScreen({
    super.key,
    required this.ledgerId,
    required this.entryId,
  });

  final String ledgerId;
  final String entryId;

  @override
  Widget build(BuildContext context) => BookGate(
    ledgerId: ledgerId,
    builder: (account, book) =>
        _writable(book) ??
        Consumer(
          builder: (_, ref, _) {
            final detail = ref.watch(
              entryProvider((account, book.id, entryId)),
            );
            if (detail.isLoading && !detail.hasValue) {
              return const SizedBox.shrink();
            }
            final state = detail.value?.state;
            return state == null
                ? const MessageScreen(
                    title: 'Edit entry',
                    message: 'This entry is not available.',
                  )
                // Keyed, so later changes never replace what is being typed.
                : EntryForm(
                    account,
                    book,
                    key: ValueKey(entryId),
                    editing: state,
                  );
          },
        ),
  );
}

Widget? _writable(Book book) => book.role != MemberRole.viewer && !book.archived
    ? null
    : MessageScreen(
        title: book.name,
        message: book.archived
            ? 'This book is archived. Its owner can reopen it.'
            : 'You can only view this book.',
      );

/// The panel to record with. It slides up over the page it belongs to, and has the
/// colour of what is recorded: red for expense, green for income.
class EntryForm extends ConsumerStatefulWidget {
  const EntryForm(
    this.account,
    this.book, {
    super.key,
    this.editing,
    this.template,
    this.direction,
    this.mode,
  });

  final AccountNamespace account;
  final Book book;
  final EntryState? editing;
  final EntryTemplate? template;
  final Direction? direction;
  final PaymentMode? mode;

  @override
  ConsumerState<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<EntryForm>
    with ActionState<EntryForm> {
  final _form = GlobalKey<FormState>();

  /// Chosen once, so pressing Save twice can never make two changes.
  final String _opId = newRandomId();

  /// The version the user is looking at. Only what differs from it is sent.
  late final EntryState? _original = widget.editing;
  late final EntryPatch? _start = _original?.values ?? widget.template?.values;

  late Direction _direction =
      _start?.money?.direction ?? widget.direction ?? Direction.debit;
  late PaymentMode _mode =
      _start?.paymentMode ?? widget.mode ?? PaymentMode.cash;

  /// Null means the moment of saving.
  late int? _occurredAt = _start?.occurredAtMicros;
  late final _amount = TextEditingController(
    text: switch (_start?.money) {
      final money? => rupeesForInput(money.amountMinor),
      null => '',
    },
  );
  late final _category = TextEditingController(text: _start?.category ?? '');
  late final _note = TextEditingController(text: _start?.note ?? '');
  final _amountFocus = FocusNode();
  final _chipScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // Both show something that follows what is typed.
    _amount.addListener(_redraw);
    _category.addListener(_redraw);
    _finder = ref.read(placeFinderProvider.notifier);
    _lookForPlace();
  }

  @override
  void didUpdateWidget(EntryForm old) {
    super.didUpdateWidget(old);
    if (old.book.withPlace != widget.book.withPlace) _lookForPlace();
  }

  /// Outlives this panel, because it may go on for a moment after saving.
  late final PlaceFinder _finder;

  /// A changed entry keeps the place where it was made.
  bool get _wantsPlace => _original == null && widget.book.withPlace;

  void _lookForPlace() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    _wantsPlace ? _finder.look() : _finder.stop();
  });

  void _redraw() => setState(() {});

  @override
  void dispose() {
    _finder.stop();
    _amount.dispose();
    _category.dispose();
    _note.dispose();
    _amountFocus.dispose();
    _chipScroll.dispose();
    super.dispose();
  }

  BookKey get _key => (widget.account, widget.book.id);

  /// Whether the categories are open because of [_save].
  bool _isChoosing = false;

  Future<void> _save() async {
    if (_isChoosing) return;
    // Someone in a hurry types the amount first. The category can come last, and
    // choosing one then saves.
    if (_category.text.trim().isEmpty &&
        calculateRupees(_amount.text) != null) {
      _isChoosing = true;
      final chosen = await showCategoryPicker(context, _key, canSkip: true);
      _isChoosing = false;
      if (chosen == null || !mounted) return;
      _category.text = chosen;
    }
    if (!checkForm(_form)) return;
    final values = EntryPatch(
      money: Money(_direction, calculateRupees(_amount.text)!),
      category: ref.read(categoriesProvider(_key)).resolve(_category.text),
      paymentMode: _mode,
      note: _note.text,
      occurredAtMicros: _occurredAt ?? DateTime.now().microsecondsSinceEpoch,
      place: _wantsPlace
          ? _finder.take(
              better: (place) => unawaited(
                _finder.addTo(widget.account, widget.book.id, _opId, place),
              ),
            )
          : null,
    );
    final EntryEvent event;
    if (_original case final original?) {
      final patch = values.changedFrom(original.values);
      if (patch.isEmpty) {
        Navigator.pop(context);
        return;
      }
      event = EntryEvent(
        opId: _opId,
        entryId: original.entryId,
        baseId: original.latestBaseId,
        kind: EventKind.edit,
        patch: patch,
        createdBy: original.createdBy,
        updatedBy: widget.account.uid,
      );
    } else {
      event = EntryEvent.create(
        opId: _opId,
        patch: values,
        actor: widget.account.uid,
      );
    }
    final saved = await run(() async {
      await saveEntryEvent(ref, widget.account, widget.book.id, event);
      if (widget.template?.replacesUnsent case final sequence?) {
        final store = await ref.read(
          ledgerStoreProvider(widget.account).future,
        );
        await store.discard(sequence);
      }
    });
    if (!mounted) return;
    if (!saved) return _lookForPlace();
    if (_original == null) {
      ref.read(lastAddedProvider.notifier).add(widget.book.id, _direction);
    }
    // A browser keeps nothing. The bar at the top says when something is not sent yet.
    showNote(
      ref.read(databaseOpenerProvider).keepsData
          ? 'Saved on this device.'
          : 'Added.',
    );
    Navigator.pop(context);
  }

  DateTime get _when => switch (_occurredAt) {
    final micros? => localTime(micros),
    null => DateTime.now(),
  };

  Future<void> _pickDay() async {
    final now = _when;
    final day = await askForDay(context, now);
    if (day == null || !mounted) return;
    _setTime(DateTime(day.year, day.month, day.day, now.hour, now.minute));
  }

  Future<void> _pickTime() async {
    final now = _when;
    final time = await askForTime(context, TimeOfDay.fromDateTime(now));
    if (time == null || !mounted) return;
    _setTime(DateTime(now.year, now.month, now.day, time.hour, time.minute));
  }

  void _setTime(DateTime local) =>
      setState(() => _occurredAt = local.microsecondsSinceEpoch);

  /// Categories to choose from: those used most in this book, then common ones.
  /// After “Food” was chosen, those inside it come first.
  List<String> _suggestions() {
    final entries =
        ref.watch(entriesProvider(_key)).value ?? const <EntryItem>[];
    final categories = CategoryScope.of(context);
    final uses = <String, int>{};
    for (final entry in entries) {
      final name = categories.nameOf(entry.values.category!);
      if (entry.deleted || name.isEmpty) continue;
      if (entry.values.money!.direction != _direction) continue;
      uses[name] = (uses[name] ?? 0) + 1;
    }
    final own = uses.keys.toList()
      ..sort((a, b) => uses[b]!.compareTo(uses[a]!));
    bool isOffered(String name) => !(categories[name]?.hidden ?? false);
    final chosen = categories[categories.resolve(_category.text)];
    final upper = chosen == null ? null : categories.upperOf(chosen) ?? chosen;
    final inside = upper == null ? const <Category>[] : categories.below(upper);
    return {
      if (inside.isNotEmpty) upper!.name,
      for (final each in inside) each.name,
      ...own.where(isOffered).take(8),
      ...commonCategories(_direction).where(isOffered),
    }.toList();
  }

  Future<void> _chooseCategory() async {
    final chosen = await showCategoryPicker(
      context,
      _key,
      chosen: _category.text,
    );
    if (chosen != null && mounted) _pick(chosen);
  }

  void _pick(String name) {
    _category.text = name;
    // What is inside it now stands at the beginning.
    if (_chipScroll.hasClients) _chipScroll.jumpTo(0);
  }

  /// Whoever adds one while recording wants to use it.
  Future<void> _holdChip(BuildContext chip, Category category) async {
    unawaited(Feedback.forLongPress(chip));
    final added = await showCategoryMenu(chip, ref, _key, category);
    if (added != null && mounted) _pick(added);
  }

  // ------------------------------------------------------------- Layout

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final isExpense = _direction == Direction.debit;
    final tone = isExpense ? colors.expenseFill : colors.incomeFill;
    final soft = isExpense ? colors.expenseSoft : colors.incomeSoft;
    final media = MediaQuery.of(context);
    // Writing a note needs the keyboard of the phone, and the room of this one.
    final isTyping = media.viewInsets.bottom > 0;
    // A phone lying on its side has no room above the keys, but beside them.
    final isLying = media.size.height < 480 && media.size.width >= 600;
    final title = MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Builder(builder: _title),
    );
    // Out of the part that scrolls, because a tap here is what makes recording quick.
    final chips = ColoredBox(color: colors.card, child: _chips(context));
    final amount = [
      _amountLine(context, tone),
      if (!isTyping) ...[
        Divider(color: colors.line),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Keypad(controller: _amount, enabled: !busy),
        ),
      ],
    ];
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isLying ? 800 : 480),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                4,
                8,
                4,
                4 + media.viewInsets.bottom,
              ),
              child: AnimatedContainer(
                duration: _quick(context),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(soft, colors.page),
                  borderRadius: const BorderRadius.all(Radius.circular(10)),
                  border: Border.all(color: tone, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x73000000),
                      blurRadius: 24,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                child: Form(
                  key: _form,
                  autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                  child: LayoutBuilder(
                    builder: (context, constraints) => isLying
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    title,
                                    Expanded(
                                      child: ColoredBox(
                                        color: colors.card,
                                        child: SingleChildScrollView(
                                          child: _details(context, soft),
                                        ),
                                      ),
                                    ),
                                    chips,
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: ColoredBox(
                                  color: colors.card,
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: _whole(constraints, amount),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Flexible(
                                child: SingleChildScrollView(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [title, _details(context, soft)],
                                  ),
                                ),
                              ),
                              _whole(constraints, [chips, ...amount]),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// What always stays in view. Only where even that does not fit, because of large text
  /// or a mistake that is being explained, does it scroll.
  static Widget _whole(BoxConstraints panel, List<Widget> children) =>
      ConstrainedBox(
        constraints: BoxConstraints(maxHeight: panel.maxHeight),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );

  static Duration _quick(BuildContext context) =>
      isStill(context) ? Duration.zero : const Duration(milliseconds: 220);

  Widget _title(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Semantics(
                  header: true,
                  namesRoute: true,
                  child: Text(
                    _original == null ? 'New entry' : 'Edit entry',
                    style: text.titleMedium,
                  ),
                ),
                SizedBox(
                  width: 184,
                  child: RubberSegment<Direction>(
                    label: 'Type',
                    value: _direction,
                    options: {
                      for (final d in [Direction.debit, Direction.credit])
                        d: directionLabel(d),
                    },
                    marker: _direction == Direction.debit
                        ? PaisaColors.of(context).expenseFill
                        : PaisaColors.of(context).incomeFill,
                    onChanged: busy
                        ? null
                        : (chosen) => setState(() => _direction = chosen),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.close),
            tooltip: 'Close',
          ),
        ],
      ),
    );
  }

  Widget _details(BuildContext context, Color soft) {
    final colors = PaisaColors.of(context);
    final line = Divider(color: Color.alphaBlend(soft, colors.line));
    return ColoredBox(
      color: colors.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                Expanded(child: _date(context)),
                if (_original == null && ref.watch(placeDeviceProvider) != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth / 2,
                    ),
                    child: PlaceChip(
                      account: widget.account,
                      book: widget.book,
                      enabled: !busy,
                      // A date and a time need the room.
                      isShort: _occurredAt != null,
                    ),
                  ),
              ],
            ),
          ),
          line,
          GlideSelect<PaymentMode>(
            label: 'Account',
            value: _mode,
            options: {
              for (final mode in PaymentMode.values) mode: accountLabel(mode),
            },
            hint: _direction == Direction.debit ? 'paid from' : 'received in',
            onChanged: busy ? null : (mode) => setState(() => _mode = mode),
          ),
          line,
          _description(context),
        ],
      ),
    );
  }

  Widget _date(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    Widget part(String words, String name, VoidCallback onTap) => Semantics(
      button: true,
      label: name,
      value: words,
      excludeSemantics: true,
      onTap: busy ? null : onTap,
      child: InkWell(
        onTap: busy ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Text(words, style: text.bodyLarge),
        ),
      ),
    );
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (_occurredAt == null)
          part('Date: now', 'Date', _pickDay)
        else ...[
          part(formatDay(_when), 'Date', _pickDay),
          part(
            TimeOfDay.fromDateTime(_when).format(context),
            'Time',
            _pickTime,
          ),
          if (_start == null)
            IconButton(
              onPressed: () => setState(() => _occurredAt = null),
              icon: Icon(Icons.restore, size: 20, color: colors.muted),
              tooltip: 'Use the present time',
            ),
        ],
      ],
    );
  }

  Widget _description(BuildContext context) {
    final colors = PaisaColors.of(context);
    InputDecoration plain(String label) => InputDecoration(
      hintText: label,
      semanticCounterText: '',
      counterText: '',
      filled: false,
      isDense: true,
      contentPadding: const EdgeInsets.fromLTRB(12, 16, 8, 16),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
    );
    return Row(
      children: [
        Expanded(
          child: Column(
            children: [
              TextFormField(
                key: const Key('category'),
                controller: _category,
                enabled: !busy,
                maxLength: maxCategoryLength,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                // The field counts letters as people see them. What is stored
                // may be longer, above all in Indian scripts. An empty one is no
                // mistake, because saving asks for it.
                validator: (value) =>
                    (value ?? '').trim().length > maxCategoryLength
                    ? 'Use a shorter category.'
                    : null,
                decoration: plain('Category'),
              ),
              TextFormField(
                key: const Key('note'),
                controller: _note,
                enabled: !busy,
                maxLength: maxNoteLength,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                validator: (value) => (value ?? '').length > maxNoteLength
                    ? 'Use a shorter note.'
                    : null,
                decoration: plain('Note (optional)'),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 76,
          child: IconButton(
            onPressed: busy ? null : _chooseCategory,
            tooltip: 'Choose a category',
            icon: _category.text.trim().isEmpty
                ? Icon(Icons.sell_outlined, size: 28, color: colors.muted)
                : SpringValue(
                    key: ValueKey(_category.text.trim()),
                    from: 0.6,
                    target: 1,
                    builder: (_, value) => Transform.scale(
                      scale: value,
                      child: ExcludeSemantics(
                        child: CategoryBadge(
                          CategoryScope.of(context).resolve(_category.text),
                          _direction,
                          size: 46,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _chips(BuildContext context) => SizedBox(
    height: max(MediaQuery.textScalerOf(context).scale(13) + 28, 48),
    child: Row(
      children: [
        Expanded(
          child: ListView(
            controller: _chipScroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final name in _suggestions())
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Center(
                    child: Builder(builder: (context) => _chip(context, name)),
                  ),
                ),
            ],
          ),
        ),
        // Beside what scrolls, so that the full list can always be found.
        TextButton(
          onPressed: busy ? null : _chooseCategory,
          child: const Text('All'),
        ),
      ],
    ),
  );

  Widget _chip(BuildContext context, String name) {
    final colors = PaisaColors.of(context);
    final chosen = Category.keyOf(_category.text) == Category.keyOf(name);
    final ink = chosen ? colors.onFill : colors.ink;
    final ground = _direction == Direction.debit
        ? colors.expenseFill
        : colors.incomeFill;
    final known = CategoryScope.of(context)[name];
    final label = Category.labelOf(name);
    final icon = signs[signOf(label, known?.sign)];
    final chip = ActionChip(
      avatar: icon == null
          ? null
          : Icon(
              icon,
              size: 18,
              color: chosen || known == null ? ink : colors.tone(known.tone),
            ),
      label: Text(label),
      labelStyle: Theme.of(context).textTheme.labelMedium!.copyWith(color: ink),
      backgroundColor: chosen ? ground : colors.raised,
      side: BorderSide(color: chosen ? ground : colors.line),
      shape: const StadiumBorder(),
      onPressed: busy ? null : () => _pick(name),
    );
    return GestureDetector(
      // The list has a button for the same, which says what it does.
      excludeFromSemantics: true,
      onLongPress: busy || known == null
          ? null
          : () => _holdChip(context, known),
      child: chip,
    );
  }

  Widget _amountLine(BuildContext context, Color tone) => LayoutBuilder(
    builder: (context, constraints) =>
        _amountIn(context, tone, constraints.maxWidth),
  );

  Widget _amountIn(BuildContext context, Color tone, double width) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final large = text.headlineSmall!.copyWith(
      fontWeight: FontWeight.w400,
      fontFeatures: figures,
    );
    final result = calculateRupees(_amount.text);
    // Commas make a missing zero easy to see, and a sum shows its result.
    final isWorth =
        result != null && (result >= 100000 || isCalculation(_amount.text));
    // The amount beside it always has the larger part.
    final button =
        (62 + textWidth(context, _saveLabel.toUpperCase(), text.labelLarge!))
            .clamp(124.0, 148.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: colors.card,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: problemText(),
          ),
        ),
        // As high as the amount and what is said about it. The button follows.
        Stack(
          children: [
            Container(
              color: colors.card,
              constraints: const BoxConstraints(minHeight: 64),
              padding: EdgeInsets.only(right: button),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    label: 'Amount in rupees',
                    child: TextFormField(
                      key: const Key('amount'),
                      controller: _amount,
                      focusNode: _amountFocus,
                      enabled: !busy,
                      autofocus: true,
                      // The keys below write here. A real keyboard, and
                      // pasting, work as well.
                      keyboardType: TextInputType.none,
                      textAlign: TextAlign.end,
                      maxLength: 60,
                      onFieldSubmitted: (_) => _save(),
                      style: large.copyWith(
                        fontSize: amountSize(
                          context,
                          _amount.text,
                          large,
                          width - button,
                        ),
                      ),
                      // As high as ever, so that nothing jumps.
                      strutStyle: StrutStyle.fromTextStyle(
                        large,
                        forceStrutHeight: true,
                      ),
                      cursorColor: colors.brand,
                      validator: (value) => calculateRupees(value ?? '') == null
                          ? 'Enter an amount like 250 or 99.50, without '
                                'commas.'
                          : null,
                      decoration: InputDecoration(
                        // Always there, unlike a hint or a prefix text.
                        prefixIcon: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 16, 4, 0),
                          child: Text(
                            '₹',
                            style: large.copyWith(color: colors.muted),
                          ),
                        ),
                        prefixIconConstraints: const BoxConstraints(),
                        counterText: '',
                        filled: false,
                        isDense: true,
                        errorMaxLines: 3,
                        contentPadding: const EdgeInsets.fromLTRB(0, 16, 12, 0),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  // Always there, so nothing ever jumps.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        isWorth
                            ? '= ${formatRupees(BigInt.from(result))}'
                            : ' ',
                        style: text.bodySmall!.copyWith(fontFeatures: figures),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: button,
              child: _saveButton(context, tone),
            ),
          ],
        ),
      ],
    );
  }

  String get _saveLabel => _original != null
      ? 'Save'
      : _direction == Direction.debit
      ? 'Expense'
      : 'Income';

  Widget _saveButton(BuildContext context, Color tone) {
    final colors = PaisaColors.of(context);
    final isExpense = _direction == Direction.debit;
    final label = _saveLabel;
    return Semantics(
      button: true,
      enabled: !busy,
      label: _original != null ? 'Save' : 'Save $label',
      excludeSemantics: true,
      onTap: busy ? null : _save,
      child: AnimatedContainer(
        duration: _quick(context),
        color: tone,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const Key('save'),
            onTap: busy ? null : _save,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _original != null
                        ? Icons.check
                        : isExpense
                        ? Icons.remove
                        : Icons.add,
                    color: colors.onFill,
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        busy ? 'SAVING…' : label.toUpperCase(),
                        style: Theme.of(context).textTheme.labelLarge!
                            .copyWith(color: colors.onFill),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
