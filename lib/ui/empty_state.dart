import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Stands where a list would be when there is nothing in it: what belongs here, and what
/// can be done about it.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.text,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final texts = Theme.of(context).textTheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: colors.brandSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 40, color: colors.onBrandSoft),
                ),
              ),
              const SizedBox(height: 20),
              Text(title, style: texts.titleLarge, textAlign: TextAlign.center),
              if (text case final words?) ...[
                const SizedBox(height: 8),
                Text(
                  words,
                  style: texts.bodyMedium!.copyWith(color: colors.muted),
                  textAlign: TextAlign.center,
                ),
              ],
              if (action case final label?) ...[
                const SizedBox(height: 20),
                FilledButton(onPressed: onAction, child: Text(label)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
