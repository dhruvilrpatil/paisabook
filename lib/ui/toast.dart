import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'status_mark.dart';
import 'theme.dart';

@immutable
class _Message {
  const _Message(this.id, this.text, this.mark);

  final int id;
  final String text;
  final Mark mark;
}

/// Shows short messages above everything else. One at a time; it leaves by
/// itself, shown by a line that burns down, or when it is swiped away. After
/// React Bits' Swipe Toast.
class ToastHost extends StatefulWidget {
  const ToastHost({super.key, required this.child});

  final Widget child;

  static void show(
    BuildContext context,
    String text, {
    Mark mark = Mark.done,
  }) => context.findAncestorStateOfType<ToastHostState>()?.show(text, mark);

  @override
  State<ToastHost> createState() => ToastHostState();
}

class ToastHostState extends State<ToastHost> {
  _Message? _message;
  int _count = 0;

  void show(String text, Mark mark) =>
      setState(() => _message = _Message(++_count, text, mark));

  void _remove(_Message message) {
    if (mounted && _message == message) setState(() => _message = null);
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      if (_message case final message?)
        Positioned(
          left: 16,
          right: 16,
          // Above the round button of a list, so that can be used right away,
          // and above the keyboard.
          bottom: max(84, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: _Toast(
                key: ValueKey(message.id),
                message: message,
                onGone: () => _remove(message),
              ),
            ),
          ),
        ),
    ],
  );
}

class _Toast extends StatefulWidget {
  const _Toast({super.key, required this.message, required this.onGone});

  final _Message message;
  final VoidCallback onGone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with TickerProviderStateMixin {
  static const _stay = Duration(milliseconds: 3600);

  late final _fuse = AnimationController(vsync: this, duration: _stay)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _leave();
    });

  /// 0 is out of sight below, 1 is in place.
  late final _rise = AnimationController.unbounded(vsync: this);
  Timer? _timer;
  bool _started = false;
  bool _leaving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (isStill(context)) {
      // The same time on screen, without anything moving.
      _rise.value = 1;
      _timer = Timer(_stay, widget.onGone);
    } else {
      unawaited(springTo(_rise, 1, PaisaSprings.lively));
      unawaited(_fuse.forward());
    }
  }

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    if (!isStill(context)) {
      await _rise.animateTo(
        0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeIn,
      );
    }
    widget.onGone();
  }

  // Someone who is reading or touching it gets the time they need.
  void _pause() => _fuse.stop();
  void _resume() {
    if (!_leaving && !isStill(context)) unawaited(_fuse.forward());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _fuse.dispose();
    _rise.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return AnimatedBuilder(
      animation: _rise,
      builder: (context, child) => Opacity(
        opacity: _rise.value.clamp(0, 1),
        alwaysIncludeSemantics: true,
        child: Transform.translate(
          offset: Offset(0, 60 * (1 - _rise.value)),
          child: child,
        ),
      ),
      child: MouseRegion(
        onEnter: (_) => _pause(),
        onExit: (_) => _resume(),
        child: GestureDetector(
          onTapDown: (_) => _pause(),
          onTapUp: (_) => _resume(),
          onTapCancel: _resume,
          onVerticalDragUpdate: (details) {
            _pause();
            _rise.value = (_rise.value - details.delta.dy / 60).clamp(0, 1.15);
          },
          onVerticalDragEnd: (details) {
            if (_rise.value < 0.6 || (details.primaryVelocity ?? 0) > 300) {
              unawaited(_leave());
            } else {
              unawaited(springTo(_rise, 1, PaisaSprings.lively));
              _resume();
            }
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Material(
              color: colors.raised,
              elevation: 8,
              shadowColor: Colors.black54,
              shape: RoundedRectangleBorder(
                borderRadius: controlRadius,
                side: BorderSide(color: colors.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 20, 16),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusMark(widget.message.mark, size: 22),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Semantics(
                            liveRegion: true,
                            child: Text(widget.message.text),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isStill(context))
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 2,
                      child: AnimatedBuilder(
                        animation: _fuse,
                        builder: (context, _) => FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: 1 - _fuse.value,
                          child: ColoredBox(color: colors.brand),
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
