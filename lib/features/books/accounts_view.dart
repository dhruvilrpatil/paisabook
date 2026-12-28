import 'package:material_ui/material_ui.dart';

import '../../domain/entry_event.dart';
import '../../domain/figures.dart';
import '../../domain/money.dart';
import '../../ui/rolling_figures.dart';
import '../../ui/theme.dart';
import '../entries/entry_labels.dart';

/// Where the money of a book is: what came in and went out in cash, through the
/// bank and by card. These are the ways of payment every entry has.
class AccountsView extends StatelessWidget {
  const AccountsView({
    super.key,
    required this.figures,
    required this.onChosen,
  });

  final BookFigures figures;
  final ValueChanged<PaymentMode> onChosen;

  static const _groups = [
    (null, [PaymentMode.cash]),
    ('BANK', [PaymentMode.bank, PaymentMode.upi]),
    ('CARD', [PaymentMode.card]),
    ('OTHER', [PaymentMode.other]),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Greeting(
          icon: Icons.account_balance_wallet_outlined,
          text: 'Your accounts are listed here. Choose one to see its entries.',
        ),
        for (final (name, modes) in _groups) ...[
          if (name != null) GroupHeading(name),
          for (final (i, mode) in modes.indexed) ...[
            if (i > 0) Divider(color: colors.line),
            _row(context, mode),
          ],
        ],
      ],
    );
  }

  Widget _row(BuildContext context, PaymentMode mode) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final totals = figures.accounts[mode] ?? Totals.zero;
    return Material(
      color: colors.card,
      child: InkWell(
        onTap: () => onChosen(mode),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            children: [
              Text(
                accountLabel(mode),
                style: text.titleLarge!.copyWith(fontWeight: FontWeight.w400),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: RollingFigures(
                  formatRupees(totals.balance),
                  style: text.titleLarge!.copyWith(
                    fontSize: 22,
                    fontWeight: FontWeight.w400,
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

class GroupHeading extends StatelessWidget {
  const GroupHeading(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
      child: Text(
        name,
        style: Theme.of(context).textTheme.bodyMedium!
            .copyWith(color: PaisaColors.of(context).muted, letterSpacing: 0.3),
      ),
    ),
  );
}

/// Says hello at the top of a list, and what it is for.
class Greeting extends StatelessWidget {
  const Greeting({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 24, 24),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.raised,
            ),
            child: Icon(icon, size: 26, color: colors.brand),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              'Hello,\n$text',
              style: Theme.of(context).textTheme.bodyLarge!
                  .copyWith(color: colors.muted, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}
