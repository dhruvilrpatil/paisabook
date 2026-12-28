import 'package:material_ui/material_ui.dart';

import 'entrances.dart';
import 'motion.dart';
import 'status_mark.dart';
import 'theme.dart';

/// One line that says how something is going, and what can be done about it.
/// Quiet while all is well, on a coloured ground when it is not.
class Notice extends StatelessWidget {
  const Notice({
    super.key,
    required this.mark,
    required this.text,
    this.action,
    this.onAction,
  });

  final Mark mark;
  final String text;

  /// What pressing the line does.
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final ground = switch (mark) {
      Mark.attention => colors.attentionSoft,
      Mark.waiting => colors.waitingSoft,
      _ => null,
    };
    final text = Theme.of(context).textTheme;
    return AnimatedContainer(
      duration: isStill(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: ground ?? colors.page.withValues(alpha: 0),
        borderRadius: controlRadius,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onAction,
          borderRadius: controlRadius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: ground == null ? 4 : 14,
                vertical: 8,
              ),
              child: Row(
                children: [
                  StatusMark(mark),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ShinyText(
                      this.text,
                      shining: mark == Mark.working,
                      style: ground == null
                          ? text.bodySmall
                          : text.bodyMedium!.copyWith(height: 1.3),
                    ),
                  ),
                  if (action case final label?) ...[
                    const SizedBox(width: 12),
                    Text(
                      label,
                      style: text.labelLarge!.copyWith(color: colors.brand),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
