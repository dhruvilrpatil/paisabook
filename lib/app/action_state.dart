import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/failures.dart';
import '../ui/head.dart';
import '../ui/motion.dart';
import '../ui/status_mark.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import 'failure_text.dart';

/// Runs one server action at a time for a screen and shows its result.
mixin ActionState<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  bool busy = false;
  String? problem;
  int waitSeconds = 0;
  Timer? _wait;

  /// Returns whether [action] succeeded. Taps while busy are ignored.
  Future<bool> run(Future<void> Function() action) async {
    if (busy) return false;
    setState(() {
      busy = true;
      problem = null;
    });
    Object? failure;
    try {
      await action();
    } on Object catch (error) {
      failure = error;
    }
    if (!mounted) return failure == null;
    setState(() {
      busy = false;
      if (failure case RemoteFailure(
        problem: RemoteProblem.coolingDown,
        :final retryAfter,
      )) {
        _startWait(retryAfter ?? const Duration(seconds: 60));
      } else if (failure != null) {
        problem = failureText(failure);
      }
    });
    return failure == null;
  }

  void _startWait(Duration duration) {
    _wait?.cancel();
    waitSeconds = duration.inSeconds;
    _wait = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => waitSeconds--);
      if (waitSeconds <= 0) timer.cancel();
    });
  }

  /// The current problem or countdown, announced by screen readers.
  Widget problemText() {
    final text = waitSeconds > 0
        ? 'You can use another code in $waitSeconds seconds.'
        : problem;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Semantics(
        liveRegion: waitSeconds == 0,
        child: Row(
          children: [
            StatusMark(waitSeconds > 0 ? Mark.waiting : Mark.attention),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void showNote(String text) => ToastHost.show(context, text);

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }
}

/// A centred column that scrolls and stays readable on wide screens.
///
/// Everything is built at once. A lazy list would drop form fields that are
/// scrolled out of view, and those would then not be checked.
class FormPage extends StatelessWidget {
  const FormPage({super.key, required this.children, this.footer});

  final List<Widget> children;

  /// Stays in view below the part that scrolls, also above a keyboard.
  final Widget? footer;

  static Widget _column(Widget child) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: SheetPage.formWidth),
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final footer = this.footer;
        // With hardly any room left, everything scrolls together.
        final pinned = footer != null && constraints.maxHeight > 320;
        final page = SingleChildScrollView(
          child: _column(
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...children,
                  if (footer != null && !pinned) ...[
                    const SizedBox(height: 16),
                    footer,
                  ],
                ],
              ),
            ),
          ),
        );
        if (!pinned) return page;
        return Column(
          children: [
            Expanded(child: page),
            _column(
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: footer,
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Checks a form. When something is wrong, brings the first such field into
/// view, because its message may be out of sight.
bool checkForm(GlobalKey<FormState> form) {
  final wrong = form.currentState!.validateGranularly();
  if (wrong.isEmpty) return true;
  final field = wrong.first.context;
  unawaited(
    Scrollable.ensureVisible(
      field,
      alignment: 0.1,
      duration: isStill(field)
          ? Duration.zero
          : const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    ),
  );
  return false;
}

/// [isSerious] is for what removes something. Its button then looks like that.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool isSerious = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(message)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: isSerious
                ? FilledButton.styleFrom(
                    backgroundColor: PaisaColors.of(context).attention,
                    foregroundColor: PaisaColors.of(context).page,
                  )
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
