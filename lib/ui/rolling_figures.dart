import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

/// An amount whose digits roll to each new value, like the counter on a petrol
/// pump. After React Bits' Counter.
///
/// Only the movement is approximate. At rest this is an ordinary [Text] with the
/// exact characters it was given, and that text is also what a screen reader
/// gets from the first moment.
class RollingFigures extends StatefulWidget {
  const RollingFigures(this.text, {super.key, this.style, this.label});

  final String text;
  final TextStyle? style;

  /// Read out instead of the text, when that needs a word with it.
  final String? label;

  @override
  State<RollingFigures> createState() => _RollingFiguresState();
}

class _RollingFiguresState extends State<RollingFigures>
    with SingleTickerProviderStateMixin {
  late final AnimationController _roll = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
    value: 1,
  );

  /// What was shown before. Null the first time, when the digits rise into
  /// place without ever showing a value that is not real.
  String? _before;
  bool _started = false;
  _Glyphs? _glyphs;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!isStill(context)) _roll.forward(from: 0);
  }

  @override
  void didUpdateWidget(RollingFigures old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text) return;
    _before = old.text;
    isStill(context) ? _roll.value = 1 : _roll.forward(from: 0);
  }

  @override
  void dispose() {
    _roll.dispose();
    _glyphs?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style
        .merge(widget.style)
        .copyWith(fontFeatures: figures);
    final scaler = MediaQuery.textScalerOf(context);
    if (_glyphs == null || !_glyphs!.fits(style, scaler)) {
      _glyphs?.dispose();
      _glyphs = _Glyphs(style, scaler);
    }
    final text = Text(
      widget.text,
      style: style,
      maxLines: 1,
      softWrap: false,
      semanticsLabel: widget.label,
    );
    return AnimatedBuilder(
      animation: _roll,
      builder: (context, _) => _roll.value == 1
          ? text
          : CustomPaint(
              foregroundPainter: _RollPainter(
                before: _before,
                now: widget.text,
                progress: _roll.value,
                glyphs: _glyphs!,
              ),
              child: Opacity(
                opacity: 0,
                alwaysIncludeSemantics: true,
                child: text,
              ),
            ),
    );
  }
}

/// Text laid out once per character, so that rolling costs no layout.
class _Glyphs {
  _Glyphs(this.style, this.scaler);

  final TextStyle style;
  final TextScaler scaler;
  final Map<String, TextPainter> _painters = {};

  bool fits(TextStyle style, TextScaler scaler) =>
      style == this.style && scaler == this.scaler;

  TextPainter of(String text) => _painters[text] ??= TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();

  void dispose() {
    for (final painter in _painters.values) {
      painter.dispose();
    }
  }
}

class _RollPainter extends CustomPainter {
  _RollPainter({
    required this.before,
    required this.now,
    required this.progress,
    required this.glyphs,
  });

  final String? before;
  final String now;
  final double progress;
  final _Glyphs glyphs;

  static final _digits = RegExp('[0-9]');

  static BigInt _amount(String text) {
    final size = BigInt.parse('0${text.replaceAll(RegExp('[^0-9]'), '')}');
    return text.startsWith('−') ? -size : size;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final line = glyphs.of(now);
    final oldLine = before == null ? null : glyphs.of(before!);
    final height = line.height;
    final area =
        Offset.zero & Size(max(line.width, oldLine?.width ?? 0), height);
    final up = before == null || _amount(now) >= _amount(before!);

    canvas.saveLayer(area.inflate(2), Paint());
    final length = max(now.length, before?.length ?? 0);
    for (var place = 0; place < length; place++) {
      // Aligned from the right: paise stay paise when a digit is added.
      final to = _charAt(now, place);
      final from = before == null ? null : _charAt(before!, place);
      final start = min(place * 0.03, 0.3);
      final t = Curves.easeOutCubic.transform(
        ((progress - start) / (1 - start)).clamp(0, 1),
      );
      final toX = to == null ? null : _x(line, now, place);
      final fromX = from == null ? null : _x(oldLine!, before!, place);
      final x = lerpDouble(fromX ?? toX, toX ?? fromX, t)!;
      if (from != null &&
          to != null &&
          _digits.hasMatch(from) &&
          _digits.hasMatch(to)) {
        _drum(canvas, int.parse(from), int.parse(to), x, height, t, up: up);
        continue;
      }
      if (from == to) {
        glyphs.of(to!).paint(canvas, Offset(x, 0));
        continue;
      }
      final way = up ? 1 : -1;
      if (from != null) {
        _faded(canvas, from, Offset(x, -height * 0.6 * t * way), 1 - t);
      }
      if (to != null) {
        _faded(canvas, to, Offset(x, height * 0.6 * (1 - t) * way), t);
      }
    }
    // Digits fade at the edges of their window. The fade closes as they settle.
    final edge = max(0.2 * (1 - pow(progress, 3)), 0.001).toDouble();
    canvas
      ..drawRect(
        area.inflate(2),
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [
              Color(0x00000000),
              Color(0xFF000000),
              Color(0xFF000000),
              Color(0x00000000),
            ],
            stops: [0, edge, 1 - edge, 1],
          ).createShader(area),
      )
      ..restore();
  }

  static String? _charAt(String text, int fromRight) =>
      fromRight < text.length ? text[text.length - 1 - fromRight] : null;

  static double _x(TextPainter line, String text, int fromRight) => line
      .getOffsetForCaret(
        TextPosition(offset: text.length - 1 - fromRight),
        Rect.zero,
      )
      .dx;

  void _drum(
    Canvas canvas,
    int from,
    int to,
    double x,
    double height,
    double t, {
    required bool up,
  }) {
    final way = up ? 1 : -1;
    final passed = ((to - from) * way) % 10 * t;
    final face = passed.floor();
    final shift = (passed - face) * height * way;
    String digit(int n) => '${(from + n * way) % 10}';
    glyphs.of(digit(face)).paint(canvas, Offset(x, -shift));
    if (shift != 0) {
      glyphs.of(digit(face + 1)).paint(canvas, Offset(x, height * way - shift));
    }
  }

  void _faded(Canvas canvas, String text, Offset at, double opacity) {
    final painter = glyphs.of(text);
    canvas.saveLayer(
      (at & painter.size).inflate(2),
      Paint()..color = Color.fromRGBO(0, 0, 0, opacity.clamp(0, 1)),
    );
    painter.paint(canvas, at);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RollPainter old) =>
      old.progress != progress ||
      old.now != now ||
      old.before != before ||
      old.glyphs != glyphs;
}
