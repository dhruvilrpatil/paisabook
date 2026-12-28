import 'dart:async';
import 'dart:math';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

@immutable
class SwipeAction {
  const SwipeAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.serious = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  /// For something that removes data.
  final bool serious;
}

/// Lets only one [SwipeRow] below it be open, and closes it on scrolling.
class SwipeRows extends StatefulWidget {
  const SwipeRows({super.key, required this.child});

  final Widget child;

  @override
  State<SwipeRows> createState() => _SwipeRowsState();
}

class _SwipeRowsState extends State<SwipeRows> {
  final _open = ValueNotifier<Object?>(null);

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollStartNotification>(
        onNotification: (_) {
          _open.value = null;
          return false;
        },
        child: _SwipeScope(open: _open, child: widget.child),
      );
}

class _SwipeScope extends InheritedWidget {
  const _SwipeScope({required this.open, required super.child});

  final ValueNotifier<Object?> open;

  @override
  bool updateShouldNotify(_SwipeScope old) => old.open != open;
}

/// A row that swipes open to show what can be done with it. A long swipe picks
/// the last action. After React Bits' Swipe Row.
///
/// Swiping is only a shortcut. Screen readers get the same actions by name, and
/// everything must also be possible without swiping.
class SwipeRow extends StatefulWidget {
  const SwipeRow({
    super.key,
    required this.child,
    required this.actions,
    required this.ground,
  });

  final Widget child;
  final List<SwipeAction> actions;

  /// The colour behind the row, which hides the actions while it is closed.
  final Color ground;

  @override
  State<SwipeRow> createState() => _SwipeRowState();
}

class _SwipeRowState extends State<SwipeRow>
    with SingleTickerProviderStateMixin {
  static const _slot = 78.0;

  /// How far the row has moved to the left.
  late final _shift = AnimationController.unbounded(vsync: this);
  ValueNotifier<Object?>? _open;

  double get _drawer => _slot * widget.actions.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final open = context
        .dependOnInheritedWidgetOfExactType<_SwipeScope>()
        ?.open;
    if (open == _open) return;
    _open?.removeListener(_onOther);
    _open = open?..addListener(_onOther);
  }

  void _onOther() {
    if (_open?.value != this && _shift.value != 0) _settle(0);
  }

  @override
  void dispose() {
    _open?.removeListener(_onOther);
    _shift.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails details) {
    final next = _shift.value - details.delta.dx;
    // Beyond the drawer it follows more slowly, like rubber.
    _shift.value = next <= _drawer
        ? max(0, next)
        : _shift.value - details.delta.dx * 0.6;
    if (_shift.value > 0) _open?.value = this;
  }

  void _drop(DragEndDetails details) {
    final speed = -(details.primaryVelocity ?? 0);
    final width = context.size?.width ?? double.infinity;
    // On a wide screen half the row would be too far for one movement.
    final far = max(min(width * 0.55, 260), _drawer + 40);
    if (_shift.value > far) {
      _settle(0);
      widget.actions.last.onPressed();
    } else {
      final opens = speed.abs() > 500 ? speed > 0 : _shift.value > _drawer / 2;
      _settle(opens ? _drawer : 0, speed: speed);
    }
  }

  void _settle(double target, {double speed = 0}) {
    if (target == 0 && _open?.value == this) _open?.value = null;
    if (isStill(context)) {
      _shift.value = target;
      return;
    }
    unawaited(springTo(_shift, target, PaisaSprings.lively, velocity: speed));
  }

  void _run(SwipeAction action) {
    _settle(0);
    action.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.actions.isEmpty) {
      return ColoredBox(color: widget.ground, child: widget.child);
    }
    return MergeSemantics(
      child: Semantics(
        customSemanticsActions: {
          for (final action in widget.actions)
            CustomSemanticsAction(label: action.label): action.onPressed,
        },
        child: _swipeable(),
      ),
    );
  }

  Widget _swipeable() => GestureDetector(
    // The actions have names, so “scroll left” would only confuse.
    excludeFromSemantics: true,
    onHorizontalDragUpdate: _drag,
    onHorizontalDragEnd: _drop,
    onHorizontalDragCancel: () => _settle(0),
    child: ClipRect(
      child: AnimatedBuilder(
        animation: _shift,
        child: ColoredBox(color: widget.ground, child: widget.child),
        builder: (context, child) {
          final shift = max<double>(_shift.value, 0);
          return Stack(
            children: [
              if (shift > 0)
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: shift,
                  child: _Drawer(
                    actions: widget.actions,
                    width: max(shift, _drawer),
                    slot: _slot,
                    onChosen: _run,
                  ),
                ),
              Transform.translate(
                offset: Offset(-shift, 0),
                // Touching an open row closes it.
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: shift > 0 ? () => _settle(0) : null,
                  child: IgnorePointer(ignoring: shift > 0, child: child),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _Drawer extends StatelessWidget {
  const _Drawer({
    required this.actions,
    required this.width,
    required this.slot,
    required this.onChosen,
  });

  final List<SwipeAction> actions;
  final double width;
  final double slot;
  final ValueChanged<SwipeAction> onChosen;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final style = Theme.of(context).textTheme.labelMedium!;
    return ExcludeSemantics(
      child: OverflowBox(
        alignment: Alignment.centerLeft,
        minWidth: width,
        maxWidth: width,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, action) in actions.indexed)
              SizedBox(
                // The last one stretches along with a long swipe.
                width: i == actions.length - 1
                    ? width - slot * (actions.length - 1)
                    : slot,
                child: Material(
                  color: action.serious ? colors.attention : colors.raised,
                  child: InkWell(
                    onTap: () => onChosen(action),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              action.icon,
                              size: 22,
                              color: action.serious ? colors.page : colors.ink,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              action.label,
                              style: style.copyWith(
                                color: action.serious
                                    ? colors.page
                                    : colors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
