import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/entrances.dart';
import '../ui/aurora.dart';
import '../ui/status_mark.dart';
import '../ui/theme.dart';

/// A centred message that scrolls when text is large or the screen is small.
class MessageScreen extends StatelessWidget {
  const MessageScreen({
    super.key,
    required this.title,
    required this.message,
    this.busy = false,
    this.mark,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final bool busy;

  /// A sign above the title. Being busy has its own.
  final Mark? mark;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: deviceBars(context, isNight: true),
    child: OnHead(
      child: Scaffold(
        backgroundColor: HeadColors.night,
        body: Stack(
          children: [
            const Positioned.fill(child: Aurora()),
            SafeArea(child: Builder(builder: _message)),
            // Waiting for a connection may take long. There is always a way back.
            if (ModalRoute.canPopOf(context) ?? false)
              const SafeArea(
                child: Padding(padding: EdgeInsets.all(4), child: BackButton()),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _message(BuildContext context) {
    final theme = Theme.of(context);
    final mark = busy ? Mark.working : this.mark;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 56, 24, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (mark != null) ...[
                StatusMark(mark, size: 48),
                const SizedBox(height: 24),
              ],
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 12),
              ShinyText(message, shining: busy, align: TextAlign.center),
              if (actionLabel case final label?) ...[
                const SizedBox(height: 28),
                FilledButton(onPressed: onAction, child: Text(label)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
