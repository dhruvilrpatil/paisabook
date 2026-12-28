import 'dart:async';

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// Whether the person asked their device for less movement. Everything that moves
/// asks this first, and then shows its end state straight away.
bool isStill(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

abstract final class PaisaSprings {
  /// Arrives quickly, with one small overshoot.
  static const lively = SpringDescription(mass: 1, stiffness: 420, damping: 30);

  /// Follows behind. Two edges on different springs look stretched.
  static const trailing = SpringDescription(
    mass: 1,
    stiffness: 200,
    damping: 25,
  );
}

/// Follows [target] on a spring. Starts at [from] when given.
class SpringValue extends StatefulWidget {
  const SpringValue({
    super.key,
    required this.target,
    required this.builder,
    this.from,
    this.spring = PaisaSprings.lively,
    this.delay = Duration.zero,
  });

  final double target;
  final double? from;
  final SpringDescription spring;
  final Duration delay;
  final Widget Function(BuildContext context, double value) builder;

  @override
  State<SpringValue> createState() => _SpringValueState();
}

class _SpringValueState extends State<SpringValue>
    with SingleTickerProviderStateMixin {
  late final AnimationController _value = AnimationController.unbounded(
    vsync: this,
    value: widget.from ?? widget.target,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started && !isStill(context)) return;
    _started = true;
    unawaited(_go(widget.delay));
  }

  @override
  void didUpdateWidget(SpringValue old) {
    super.didUpdateWidget(old);
    if (old.target != widget.target) unawaited(_go(Duration.zero));
  }

  Future<void> _go(Duration delay) async {
    if (isStill(context)) {
      _value
        ..stop()
        ..value = widget.target;
      return;
    }
    if (_value.value == widget.target && !_value.isAnimating) return;
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
      if (!mounted) return;
    }
    unawaited(springTo(_value, widget.target, widget.spring));
  }

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _value,
    builder: (context, _) => widget.builder(context, _value.value),
  );
}

/// Moves [controller] to [target], keeping the speed it already has.
TickerFuture springTo(
  AnimationController controller,
  double target,
  SpringDescription spring, {
  double? velocity,
}) => controller.animateWith(
  SpringSimulation(
    spring,
    controller.value,
    target,
    velocity ?? controller.velocity,
    snapToEnd: true,
  ),
);

/// Two edges that move to a new place on different springs, so that whatever lies
/// between them stretches on the way and squashes into place.
class RubberEdges {
  RubberEdges(TickerProvider vsync, double start, double end)
    : _start = AnimationController.unbounded(vsync: vsync, value: start),
      _end = AnimationController.unbounded(vsync: vsync, value: end);

  final AnimationController _start;
  final AnimationController _end;

  double get start => _start.value;
  double get end => _end.value;
  late final Listenable changes = Listenable.merge([_start, _end]);

  void moveTo(double start, double end, {required bool still}) {
    if (still) {
      _start.value = start;
      _end.value = end;
      return;
    }
    // The edge in front hurries ahead.
    final forward = start + end > _start.value + _end.value;
    final (ahead, behind) = (PaisaSprings.lively, PaisaSprings.trailing);
    unawaited(springTo(_start, start, forward ? behind : ahead));
    unawaited(springTo(_end, end, forward ? ahead : behind));
  }

  void dispose() {
    _start.dispose();
    _end.dispose();
  }
}
