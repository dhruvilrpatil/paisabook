import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/action_state.dart';
import '../../app/place_finder.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../data/local/ledger_store.dart';
import '../../domain/book.dart';
import '../../domain/calculator.dart';
import '../../domain/entry_event.dart';
import '../../domain/entry_filter.dart';
import '../../domain/money.dart';
import '../../ui/amount_size.dart';
import '../../ui/head.dart';
import '../../ui/keypad.dart';
import '../../ui/rolling_figures.dart';
import '../../ui/skeleton.dart';
import '../../ui/status_mark.dart';
import '../../ui/theme.dart';
import '../categories/category_list.dart';
import '../entries/entry_form.dart' show EntryTemplate;
import '../entries/entry_labels.dart';
import '../entries/place_line.dart';
import 'book_gate.dart';

IconData accountIcon(PaymentMode mode) => switch (mode) {
  PaymentMode.cash => Icons.account_balance_wallet_outlined,
  PaymentMode.upi => Icons.qr_code_2,
  PaymentMode.card => Icons.credit_card_outlined,
  PaymentMode.bank => Icons.account_balance_outlined,
  PaymentMode.other => Icons.savings_outlined,
};

/// One account, such as cash or UPI: its entries from the oldest to the newest, what they
/// add up to, and keys to add the next one at once.
class MoneyScreen extends StatelessWidget {
  const MoneyScreen({super.key, required this.ledgerId, required this.mode});

  final String ledgerId;
  final PaymentMode mode;

  @override
  Widget build(BuildContext context) => BookGate(
    ledgerId: ledgerId,
    builder: (account, book) =>
        _Money(account, book, mode, key: ValueKey((ledgerId, mode))),
  );
}

enum _Wish { history, details }

class _Money extends ConsumerStatefulWidget {
  const _Money(this.account, this.book, this.mode, {super.key});

  final AccountNamespace account;
  final Book book;
  final PaymentMode mode;

  @override
  ConsumerState<_Money> createState() => _MoneyState();
}

class _MoneyState extends ConsumerState<_Money> with ActionState<_Money> {
  final _amount = TextEditingController();
  Direction _direction = Direction.debit;

  /// Outlives this page, because it may go on for a moment after saving.
  late final PlaceFinder _finder = ref.read(placeFinderProvider.notifier);
  bool _isLooking = false;
  bool _isChoosing = false;

  /// Chosen anew after each entry, so pressing Save twice never makes two.
  String _opId = newRandomId();

  List<EntryItem>? _arrangedFrom;
  List<EntryItem> _shown = const [];
  BigInt _total = BigInt.zero;

  @override
  void initState() {
    super.initState();
    _finder;
    _amount.addListener(_typed);
  }

  @override
  void dispose() {
    if (_isLooking) _finder.stop();
    _amount.dispose();
    super.dispose();
  }

  BookKey get _key => (widget.account, widget.book.id);

  void _typed() {
    setState(() {});
    // Whoever only looks at the account is not located.
    _lookForPlace(_amount.text.isNotEmpty && widget.book.withPlace);
  }

  void _lookForPlace(bool wanted) {
    if (wanted == _isLooking) return;
    _isLooking = wanted;
    wanted ? _finder.look() : _finder.stop();
  }

  @override
  void didUpdateWidget(_Money old) {
    super.didUpdateWidget(old);
    if (old.book.withPlace == widget.book.withPlace) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _lookForPlace(_amount.text.isNotEmpty && widget.book.withPlace);
      }
    });
  }

  /// Only when the entries changed. An account may have thousands of them.
  void _arrange(List<EntryItem> all) {
    if (identical(all, _arrangedFrom)) return;
    _arrangedFrom = all;
    _shown = [
      for (final entry in all)
        if (!entry.deleted && entry.values.paymentMode == widget.mode) entry,
    ];
    _total = _shown.fold(
      BigInt.zero,
      (sum, entry) => sum + Totals.of(entry.values.money!).balance,
    );
  }

  Future<void> _save() async {
    if (_isChoosing || busy) return;
    final amount = calculateRupees(_amount.text);
    if (amount == null) {
      setState(
        () => problem = 'Enter an amount like 250 or 99.50, without commas.',
      );
      return;
    }
    setState(() => _isChoosing = true);
    final category = await showCategoryPicker(context, _key, canSkip: true);
    if (!mounted) return;
    setState(() => _isChoosing = false);
    if (category == null) return;
    final opId = _opId;
    final direction = _direction;
    final event = EntryEvent.create(
      opId: opId,
      actor: widget.account.uid,
      patch: EntryPatch(
        money: Money(direction, amount),
        category: ref.read(categoriesProvider(_key)).resolve(category),
        paymentMode: widget.mode,
        note: '',
        occurredAtMicros: DateTime.now().microsecondsSinceEpoch,
        place: _isLooking
            ? _finder.take(
                better: (place) => unawaited(
                  _finder.addTo(widget.account, widget.book.id, opId, place),
                ),
              )
            : null,
      ),
    );
    // Taking the place ended the search for it.
    _isLooking = false;
    final saved = await run(
      () => saveEntryEvent(ref, widget.account, widget.book.id, event),
    );
    if (!mounted) return;
    if (!saved) return _lookForPlace(widget.book.withPlace);
    _opId = newRandomId();
    ref.read(lastAddedProvider.notifier).add(widget.book.id, direction);
    _amount.clear();
    showNote(
      ref.read(databaseOpenerProvider).keepsData
          ? 'Saved on this device.'
          : 'Added.',
    );
  }

  /// The large panel, for a date, a note or a place. It takes along what was typed.
  Future<void> _withDetails() async {
    final before = ref.read(lastAddedProvider);
    final amount = calculateRupees(_amount.text);
    _lookForPlace(false);
    await context.push<void>(
      Routes.newEntry(widget.book.id, direction: _direction, mode: widget.mode),
      extra: amount == null
          ? null
          : EntryTemplate(
              EntryPatch(
                money: Money(_direction, amount),
                paymentMode: widget.mode,
              ),
            ),
    );
    if (!mounted) return;
    if (ref.read(lastAddedProvider) != before) {
      _amount.clear();
    } else {
      _lookForPlace(_amount.text.isNotEmpty && widget.book.withPlace);
    }
  }

  void _choose(_Wish wish) => unawaited(switch (wish) {
    _Wish.history => context.push<void>(
      Routes.history(widget.book.id),
      extra: EntryFilter(paymentMode: widget.mode),
    ),
    _Wish.details => _withDetails(),
  });

  // ------------------------------------------------------------- Layout

  @override
  Widget build(BuildContext context) {
    final downloaded =
        ref.watch(replicaProvider(_key)).value?.downloaded ?? false;
    final isChecked = ref.watch(sumsProvider(_key)).value != null;
    final loaded = ref.watch(entriesProvider(_key)).value;
    final canWrite =
        widget.book.role != MemberRole.viewer &&
        !widget.book.archived &&
        isChecked;
    _arrange(loaded ?? const []);
    final list = !downloaded || loaded == null
        ? const Skeleton(
            label: 'Opening its entries',
            child: BoneRows(count: 5),
          )
        : _entries(context, isChecked: isChecked);
    return SheetPage(
      title: accountLabel(widget.mode),
      icon: accountIcon(widget.mode),
      maxWidth: 640,
      actions: [
        PopupMenuButton<_Wish>(
          tooltip: 'Menu of this account',
          onSelected: _choose,
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: _Wish.history,
              child: Text('Search by date and category'),
            ),
            if (canWrite)
              const PopupMenuItem(
                value: _Wish.details,
                child: Text('Add with date and note'),
              ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              'Menu',
              style: Theme.of(context).textTheme.bodyLarge!
                  .copyWith(color: PaisaColors.head.brand),
            ),
          ),
        ),
      ],
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (!canWrite) return _middle(list);
                // A phone lying on its side has no room above the keys.
                final isLying =
                    constraints.maxHeight < 480 && constraints.maxWidth >= 560;
                if (isLying) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: list),
                      Expanded(child: SingleChildScrollView(child: _panel())),
                    ],
                  );
                }
                return Column(
                  children: [
                    Expanded(child: _middle(list)),
                    // With large letters on a small phone even the keys scroll.
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight * 0.72,
                        maxWidth: 640,
                      ),
                      child: SingleChildScrollView(
                        reverse: true,
                        child: _panel(),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  static Widget _middle(Widget child) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: child,
    ),
  );

  /// Begins at the top while there are few, and else shows the newest at the bottom.
  Widget _entries(BuildContext context, {required bool isChecked}) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_shown.isEmpty)
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 28, 16, 28),
              child: Text(
                'No entries in ${accountLabel(widget.mode)} yet.',
                style: text.bodyLarge!.copyWith(color: colors.muted),
              ),
            ),
          )
        else
          Flexible(
            child: ListView.separated(
              reverse: true,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: _shown.length,
              separatorBuilder: (_, _) =>
                  Divider(color: colors.line, indent: 16, endIndent: 16),
              itemBuilder: (_, i) => _AccountRow(
                _shown[i],
                key: ValueKey(_shown[i].entryId),
                onTap: () => context.push(
                  Routes.entry(widget.book.id, _shown[i].entryId),
                ),
              ),
            ),
          ),
        ColoredBox(
          color: colors.raised,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: isChecked
                ? MergeSemantics(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 16,
                      children: [
                        Text('TOTAL', style: text.bodyMedium),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: RollingFigures(
                            formatRupees(_total),
                            style: text.titleLarge!.copyWith(
                              fontSize: 24,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : const Text(
                    'The total is hidden until this book has been checked '
                    'against the server.',
                  ),
          ),
        ),
      ],
    );
  }

  /// The amount and Save, what kind it is, and the keys.
  Widget _panel() => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: Builder(
      builder: (context) {
        final colors = PaisaColors.of(context);
        return Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
          child: Material(
            color: Color.alphaBlend(colors.brandSoft, colors.page),
            shape: RoundedRectangleBorder(
              borderRadius: const BorderRadius.all(Radius.circular(10)),
              side: BorderSide(color: colors.brand, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) =>
                        _amountLine(context, constraints.maxWidth),
                  ),
                  if (problem != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      child: problemText(),
                    ),
                  _kinds(context),
                  Keypad(controller: _amount, enabled: !busy),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _amountLine(BuildContext context, double width) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final large = text.headlineSmall!.copyWith(
      fontWeight: FontWeight.w400,
      fontFeatures: figures,
    );
    final result = calculateRupees(_amount.text);
    final isReady = result != null && !busy;
    const button = 118.0;
    return SizedBox(
      height: 66,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ColoredBox(
              color: colors.card,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Semantics(
                    label: 'Amount in rupees',
                    child: TextField(
                      key: const Key('quick-amount'),
                      controller: _amount,
                      enabled: !busy,
                      // The keys below write here. A real keyboard works as well.
                      keyboardType: TextInputType.none,
                      textAlign: TextAlign.end,
                      maxLength: 60,
                      onSubmitted: (_) => _save(),
                      style: large.copyWith(
                        fontSize: amountSize(
                          context,
                          _amount.text,
                          large,
                          width - button,
                        ),
                      ),
                      strutStyle: StrutStyle.fromTextStyle(
                        large,
                        forceStrutHeight: true,
                      ),
                      cursorColor: colors.brand,
                      decoration: InputDecoration(
                        prefixIcon: Padding(
                          padding: const EdgeInsets.only(left: 12, right: 4),
                          child: Text(
                            '₹',
                            style: large.copyWith(color: colors.muted),
                          ),
                        ),
                        prefixIconConstraints: const BoxConstraints(),
                        counterText: '',
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.only(right: 12),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  // Commas make a missing zero easy to see, and a sum shows its result.
                  if (result != null &&
                      (result >= 100000 || isCalculation(_amount.text)))
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '= ${formatRupees(BigInt.from(result))}',
                            style: text.bodySmall!.copyWith(
                              fontFeatures: figures,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: button,
            child: Semantics(
              button: true,
              enabled: !busy,
              label: 'Save ${directionLabel(_direction)}',
              excludeSemantics: true,
              onTap: busy ? null : _save,
              child: Material(
                color: !isReady
                    ? colors.raised
                    : _direction == Direction.debit
                    ? colors.expenseFill
                    : colors.incomeFill,
                child: InkWell(
                  key: const Key('quick-save'),
                  onTap: busy ? null : _save,
                  child: Center(
                    child: Text(
                      busy ? 'SAVING…' : 'SAVE',
                      style: text.labelLarge!.copyWith(
                        color: isReady ? colors.onFill : colors.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kinds(BuildContext context) => SizedBox(
    height: 54,
    child: Row(
      children: [
        // Smaller rather than cut off, where the letters are large.
        Expanded(
          flex: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                for (final each in const [Direction.debit, Direction.credit])
                  _kind(context, each),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Align(
            alignment: Alignment.centerRight,
            child:
                _amount.text.isEmpty || ref.watch(placeDeviceProvider) == null
                ? null
                : PlaceChip(
                    account: widget.account,
                    book: widget.book,
                    enabled: !busy,
                    isShort: true,
                  ),
          ),
        ),
        IconButton(
          onPressed: busy ? null : _withDetails,
          icon: const Icon(Icons.assignment_outlined),
          tooltip: 'Add date, note and more',
        ),
      ],
    ),
  );

  Widget _kind(BuildContext context, Direction direction) {
    final colors = PaisaColors.of(context);
    final isChosen = direction == _direction;
    final tone = direction == Direction.debit ? colors.expense : colors.income;
    return Semantics(
      button: true,
      selected: isChosen,
      child: InkWell(
        onTap: busy ? null : () => setState(() => _direction = direction),
        child: Container(
          height: 54,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isChosen ? tone : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Text(
            directionLabel(direction).toUpperCase(),
            style: Theme.of(context).textTheme.bodyLarge!.copyWith(
              color: isChosen ? tone : colors.muted,
              fontWeight: isChosen ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow(this.entry, {super.key, required this.onTap});

  final EntryItem entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final values = entry.values;
    final money = values.money!;
    final ink = money.direction == Direction.credit
        ? colors.income
        : colors.expense;
    final small = text.bodySmall!.copyWith(fontSize: 13.5);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                flex: 9,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: directionLabel(money.direction).toUpperCase(),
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
                      style: small,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      categoryLabel(values.category!),
                      style: text.titleMedium,
                    ),
                    if (values.note!.isNotEmpty)
                      Text(
                        values.note!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: small,
                      ),
                    if (entry.pendingCount > 0)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const StatusMark(Mark.waiting, size: 14),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Not sent yet',
                              style: small.copyWith(color: colors.waiting),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 5,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    signedAmount(money),
                    style: text.titleLarge!.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w400,
                      fontFeatures: figures,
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
