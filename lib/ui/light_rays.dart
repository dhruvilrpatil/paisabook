import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'aurora.dart' show drawNet;
import 'ground_light.dart';
import 'theme.dart';

/// The colours of the rays: beside the source, far from it, and the source itself.
/// The first two are the lightest on which words can be read.
@immutable
class RayTone {
  const RayTone(this.near, this.far, this.source);

  final Color near;
  final Color far;
  final Color source;

  static const rest = RayTone(
    Color(0xFF565D7C),
    Color(0xFF22365F),
    Color(0xFFC9D0EC),
  );
  static const income = RayTone(
    Color(0xFF006E44),
    Color(0xFF00573F),
    Color(0xFF4BE3A4),
  );
  static const expense = RayTone(
    Color(0xFFBD1030),
    Color(0xFF8C1238),
    Color(0xFFFF7A78),
  );

  static RayTone lerp(RayTone a, RayTone b, double t) => RayTone(
    Color.lerp(a.near, b.near, t)!,
    Color.lerp(a.far, b.far, t)!,
    Color.lerp(a.source, b.source, t)!,
  );

  /// The light at one point in front of the night. [far] and [source] say how much of
  /// each colour is in it.
  int mix(double strength, {required double far, required double source}) {
    double part(double near, double distant, double bright) {
      final light = near + (distant - near) * far;
      return light + (bright - light) * source;
    }

    return GroundLight.mix(
      HeadColors.night,
      part(near.r, this.far.r, this.source.r),
      part(near.g, this.far.g, this.source.g),
      part(near.b, this.far.b, this.source.b),
      strength,
    );
  }
}

/// Something that was just done, which the light answers in [tone].
@immutable
class LightSignal {
  const LightSignal(this.tone, this.at);

  final RayTone tone;
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is LightSignal && other.tone == tone && other.at == at;

  @override
  int get hashCode => Object.hash(tone, at);
}

/// Shafts of light from above the page, which turn a little towards a finger or a mouse.
/// After React Bits' Light Rays.
///
/// A [signal] sends a wave down the shafts and gives them its colour for three seconds.
class LightRays extends StatefulWidget {
  const LightRays({super.key, this.signal, this.centre});

  final LightSignal? signal;

  /// Where the source stands, in pixels from the left. Null for the middle.
  final double? centre;

  static const answers = Duration(seconds: 3);

  @override
  State<LightRays> createState() => _LightRaysState();
}

class _LightRaysState extends State<LightRays> {
  final _light = _RaysLight();

  @override
  void initState() {
    super.initState();
    _light.centre = widget.centre;
    _answer();
  }

  @override
  void didUpdateWidget(LightRays old) {
    super.didUpdateWidget(old);
    _light.centre = widget.centre;
    if (old.signal != widget.signal) _answer();
  }

  void _answer() {
    final signal = widget.signal;
    if (signal == null) return;
    // A page that opens later only shows what is left of it.
    final gone = DateTime.now().difference(signal.at);
    if (gone < LightRays.answers) {
      _light.answer(signal.tone, LightRays.answers - gone);
    }
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LivingGround(_light);
}

class _RaysLight extends GroundLight {
  double? centre;

  /// The colours now, on their way to those of [_answering] or back.
  RayTone _tone = RayTone.rest;
  RayTone? _answering;

  /// How much stronger the light is because of that, from 0 to 1.
  double _joy = 0;

  /// Seconds until the colour goes again, and since the wave began.
  double _left = 0;
  double _wave = double.infinity;
  Timer? _end;

  /// Where the beam points, as an angle from straight down.
  double _aim = 0;
  double _wanted = 0;

  void answer(RayTone tone, Duration time) {
    _answering = tone;
    _left = time.inMicroseconds / Duration.microsecondsPerSecond;
    _wave = 0;
    // Where nothing moves, the colour still says what happened.
    _end?.cancel();
    _end = isResting ? Timer(time, _stop) : null;
    if (isResting) {
      _tone = tone;
      _joy = 1;
      notifyListeners();
    }
  }

  void _stop() {
    _answering = null;
    _tone = RayTone.rest;
    _joy = 0;
    notifyListeners();
  }

  @override
  void rest() {
    _aim = _wanted = 0;
    _wave = double.infinity;
    _tone = _answering ?? RayTone.rest;
    _joy = _answering == null ? 0 : 1;
    if (_answering != null) {
      _end ??= Timer(
        Duration(milliseconds: max(_left * 1000, 0).round()),
        _stop,
      );
    }
    super.rest();
  }

  @override
  void dispose() {
    _end?.cancel();
    super.dispose();
  }

  @override
  void move(double step) {
    _wave += step;
    if (_answering != null) {
      _left -= step;
      if (_left <= 0) _answering = null;
    }
    // It comes at once and goes more slowly.
    final part = GroundLight.part(step, _answering == null ? 0.3 : 0.07);
    _tone = RayTone.lerp(_tone, _answering ?? RayTone.rest, part);
    _joy += ((_answering == null ? 0 : 1) - _joy) * part;
    _aim += (_wanted - _aim) * GroundLight.part(step, 0.5);
  }

  /// How far above the page the source is, as a part of the height.
  static const _above = 0.2;
  static const _rows = 24;

  @override
  void paint(Canvas canvas, Size size) {
    final (width, height) = (size.width, size.height);
    final source = centre ?? width / 2;
    final above = _above * height;
    _wanted = switch (finger) {
      final at? => 0.12 * atan2(at.dx * width - source, at.dy * height + above),
      null => 0,
    };
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = HeadColors.night);

    // One line of points for every degree or so, from the left corner to the right one.
    final left = atan2(-source, above);
    final right = atan2(width - source, above);
    final columns = ((right - left) * 60).round().clamp(40, 180);
    final count = (columns + 1) * (_rows + 1);
    final points = Float32List(count * 2);
    final colors = Int32List(count);
    final reach = max(width, height);
    var i = 0;
    for (var column = 0; column <= columns; column++) {
      final angle = left + (right - left) * column / columns;
      final facing = cos(angle - _aim);
      final shaft = _shaft(facing);
      for (var row = 0; row <= _rows; row++) {
        // Closer together near the top, where the light changes most.
        final y = height * pow(row / _rows, 1.6);
        final x = tan(angle) * (y + above);
        final distance = sqrt(x * x + (y + above) * (y + above));
        final strength = _strength(angle, facing, shaft, distance / reach);
        points[i * 2] = source + x;
        points[i * 2 + 1] = y;
        colors[i++] = _tone.mix(
          strength * HeadColors.depth(y / height) * shown,
          // Its colour cools on the way down.
          far: 1 - (1.3 - distance / (height * 0.7)).clamp(0.0, 1.0),
          source: HeadColors.source(x, y),
        );
      }
    }
    drawNet(canvas, points, colors, columns, _rows);
    canvas.restore();
  }

  /// How bright a shaft is by its direction. Two sets that pass through each other, so
  /// they never look like a pattern.
  double _shaft(double facing) {
    double set(double a, double b, double pace) {
      final wave =
          0.5 +
          0.32 * sin(facing * a + time * pace) +
          0.3 * cos(-facing * b + time * pace);
      return GroundLight.ease((wave - 0.19) / 0.62);
    }

    return 0.38 +
        0.62 * (0.55 * set(45.3, 26.4, 0.75) + 0.45 * set(28, 22.5, 0.55));
  }

  double _strength(double angle, double facing, double shaft, double depth) {
    final open = max(facing, 0);
    final beam =
        open * open * max(1 - depth / 3, 0) * (1 - depth).clamp(0.5, 1.0);
    // Dust in the air, which drifts down the shafts.
    final dust =
        0.94 +
        0.105 * sin(angle * 6.6 + depth * 9 - time * 0.2) +
        0.055 * sin(angle * 15 + depth * 17 - time * 0.5 + 1.3);
    var light = beam * shaft * dust;
    if (_wave < 2) {
      final width = 0.14 + _wave * 0.14;
      final away = (depth - 0.05 - _wave * 1.05) / width;
      light *=
          1 +
          0.9 *
              GroundLight.ease(_wave / 0.15) *
              (1 - GroundLight.ease(_wave / 2)) *
              exp(-away * away);
    }
    final glow =
        0.22 *
        (0.9 * exp(-depth * depth * 9) + 0.25 * exp(-depth * 3.2)) *
        GroundLight.ease((facing + 0.2) / 0.8);
    return min((light + glow) * (1.12 + 0.6 * _joy), 1);
  }
}
