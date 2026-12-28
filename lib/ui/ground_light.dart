import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// A light behind a page: what it looks like at one moment, and how to draw that.
abstract class GroundLight extends ChangeNotifier {
  /// Seconds since the first light of the app. All pages share them, so a light goes on
  /// as it was when another page opens.
  double time = 20;

  /// How far it has unfolded, from 0 to 1. Only when the app starts.
  double shown = 1;

  /// Where somebody points, as parts of the page. Null when nowhere.
  Offset? finger;

  /// On a device that asked for less movement.
  bool isResting = false;

  void goOn(Duration clock) {
    final now = clock.inMicroseconds / Duration.microsecondsPerSecond;
    final step = (now - time).clamp(0.0, 0.1);
    isResting = false;
    time = now;
    shown = 1 - pow(1 - min(now / 2.4, 1), 3).toDouble();
    move(step);
    notifyListeners();
  }

  void rest() {
    isResting = true;
    time = 20;
    shown = 1;
    finger = null;
    notifyListeners();
  }

  /// Follows what happened, [step] seconds after the last picture.
  void move(double step);

  void paint(Canvas canvas, Size size);

  /// How much of the way to go in [step] seconds, when most of it takes [seconds].
  static double part(double step, double seconds) => 1 - exp(-step / seconds);

  /// From 0 to 1, soft at both ends.
  static double ease(double t) {
    final x = t.clamp(0.0, 1.0);
    return x * x * x * (x * (x * 6 - 15) + 10);
  }

  /// [light] in front of [night], as an opaque colour. Without transparency every way of
  /// drawing blends it in the same way.
  static int mix(Color night, double r, double g, double b, double strength) {
    int part(double night, double light) =>
        ((night + (light - night) * strength) * 255).round();
    return 0xFF000000 |
        part(night.r, r) << 16 |
        part(night.g, g) << 8 |
        part(night.b, b);
  }
}

/// One clock for every light, so that they go on as they were when another page opens. It
/// only runs while one of them can be seen.
abstract final class _Clock {
  /// The lights move slowly, so 24 pictures a second are enough.
  static const _pace = Duration(milliseconds: 42);

  static Duration now = Duration.zero;
  static final _lights = <GroundLight>{};
  static Timer? _timer;

  static void add(GroundLight light) {
    _lights.add(light);
    light.goOn(now);
    if (_timer != null) return;
    final before = now;
    _timer = Timer.periodic(_pace, (timer) {
      // Counts the moments that a busy device left out as well.
      now = before + _pace * timer.tick;
      for (final light in _lights.toList()) {
        light.goOn(now);
      }
    });
  }

  static void remove(GroundLight light) {
    _lights.remove(light);
    if (_lights.isNotEmpty) return;
    _timer?.cancel();
    _timer = null;
  }
}

/// Shows a [GroundLight] behind a page and lets it move. It rests while nobody can see it.
class LivingGround extends StatefulWidget {
  const LivingGround(this.light, {super.key});

  final GroundLight light;

  @override
  State<LivingGround> createState() => _LivingGroundState();
}

class _LivingGroundState extends State<LivingGround>
    with WidgetsBindingObserver {
  bool _isMoving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_follow);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _update();

  void _update() {
    final still = isStill(context);
    final app = WidgetsBinding.instance.lifecycleState;
    // A window beside another one is inactive, but can still be seen.
    final seen =
        TickerMode.valuesOf(context).enabled &&
        (app == null ||
            app == AppLifecycleState.resumed ||
            app == AppLifecycleState.inactive);
    final moves = seen && !still;
    if (moves != _isMoving) {
      _isMoving = moves;
      moves ? _Clock.add(widget.light) : _Clock.remove(widget.light);
    }
    if (still) widget.light.rest();
  }

  void _follow(PointerEvent event) {
    if (!_isMoving) return;
    final isGone =
        event is PointerRemovedEvent ||
        event is PointerCancelEvent ||
        (event is PointerUpEvent && event.kind != PointerDeviceKind.mouse);
    final box = context.findRenderObject();
    if (isGone || box is! RenderBox || !box.hasSize) {
      widget.light.finger = null;
      return;
    }
    final at = box.globalToLocal(event.position);
    widget.light.finger = (Offset.zero & box.size).contains(at)
        ? Offset(at.dx / box.size.width, at.dy / box.size.height)
        : null;
  }

  @override
  void dispose() {
    _Clock.remove(widget.light);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_follow);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _GroundPainter(widget.light),
      ),
    ),
  );
}

class _GroundPainter extends CustomPainter {
  _GroundPainter(this.light) : super(repaint: light);

  final GroundLight light;

  @override
  void paint(Canvas canvas, Size size) {
    if (!size.isEmpty) light.paint(canvas, size);
  }

  @override
  bool shouldRepaint(_GroundPainter old) => old.light != light;
}
