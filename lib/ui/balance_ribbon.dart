import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../domain/chart_scale.dart';
import '../domain/money.dart';
import '../domain/trend.dart';
import 'chart_lines.dart';
import 'motion.dart';
import 'rolling_figures.dart';
import 'theme.dart';

/// The balance of a book over time. Sliding over it reads the balance of any day
/// and what changed on that day. The reading stays when the finger is lifted. After
/// React Bits' Activity Ribbon.
///
/// The arrow keys and a screen reader can move through the days as well.
class BalanceRibbon extends StatefulWidget {
  const BalanceRibbon({super.key, required this.trend, this.height = 84});

  final Trend trend;

  /// Of the lines alone, without the words around them.
  final double height;

  @override
  State<BalanceRibbon> createState() => _BalanceRibbonState();
}

class _BalanceRibbonState extends State<BalanceRibbon>
    with TickerProviderStateMixin {
  /// The day being read. Null shows today, and the whole period.
  int? _at;
  bool _ring = false;

  /// Where the dot stands, as a part of the width.
  late final _place = AnimationController(vsync: this, value: 1);

  /// How much of the line can be seen. It is drawn from the left.
  late final _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  late final _held = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );
  late ChartScale _scale;
  late _Curve _curve;
  bool _started = false;

  List<DayBalance> get _points => widget.trend.points;
  int get _last => _points.length - 1;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  void _measure() {
    _scale = ChartScale.around(_points.map((point) => point.balance));
    _curve = _Curve([for (final point in _points) _scale.part(point.balance)]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _draw();
  }

  @override
  void didUpdateWidget(BalanceRibbon old) {
    super.didUpdateWidget(old);
    if (identical(old.trend, widget.trend)) return;
    _measure();
    if (old.trend.points.length == _points.length &&
        old.trend.points.first.day == _points.first.day) {
      return;
    }
    _at = null;
    _place
      ..stop()
      ..value = 1;
    _draw();
  }

  void _draw() {
    if (isStill(context)) {
      _open.value = 1;
    } else {
      unawaited(_open.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _place.dispose();
    _open.dispose();
    _held.dispose();
    super.dispose();
  }

  void _read(int? index) {
    if (index == _at) return;
    // Over a whole year every move would be a new day, and never stop ticking.
    if (index != null && _points.length < 40) HapticFeedback.selectionClick();
    setState(() => _at = index);
    final place = (index ?? _last) / _last;
    if (isStill(context)) {
      _place.value = place;
      return;
    }
    // The further it has to go, the longer it takes.
    final way = (80 + (place - _place.value).abs() * 350).clamp(0, 260);
    unawaited(
      _place.animateTo(
        place,
        duration: Duration(milliseconds: way.round()),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _step(int by) => _read(((_at ?? _last) + by).clamp(0, _last));

  void _hold(bool held) {
    if (isStill(context)) return;
    unawaited(held ? _held.forward() : _held.reverse());
  }

  String _name(int index) {
    final day = _points[index].day;
    return index == _last
        ? 'Today'
        : DateFormat(day.year == _points.last.day.year ? 'd MMM' : 'd MMM y')
              .format(day);
  }

  static String _signed(BigInt amount) =>
      '${amount > BigInt.zero ? '+' : ''}${formatRupees(amount)}';

  /// The balance, its day, what changed, and when.
  (String, String, BigInt, String) get _reading {
    final at = _at;
    final amount = formatRupees(_points[at ?? _last].balance);
    if (at == null) {
      final trend = widget.trend;
      return (
        amount,
        'today',
        trend.change,
        trend.isWhole
            ? 'since ${DateFormat('d MMM').format(trend.began!)}'
            : 'in ${trend.days} days',
      );
    }
    final change = at == 0
        ? BigInt.zero
        : _points[at].balance - _points[at - 1].balance;
    return (
      amount,
      at == _last ? 'today' : 'on ${_name(at)}',
      change,
      'that day',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final (amount, day, change, period) = _reading;
    final changed = change == BigInt.zero
        ? 'No change $period'
        : '${_signed(change)} $period';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              Text('Balance', style: text.labelMedium),
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _Change(changed, sign: change.sign),
                  ),
                ),
              ),
            ],
          ),
        ),
        ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                RollingFigures(amount, style: text.headlineSmall),
                const SizedBox(width: 8),
                Text(day, style: text.bodySmall),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        FocusableActionDetector(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.arrowLeft): _StepIntent(-1),
            SingleActivator(LogicalKeyboardKey.arrowRight): _StepIntent(1),
          },
          actions: {
            _StepIntent: CallbackAction<_StepIntent>(
              onInvoke: (intent) {
                _step(intent.by);
                return null;
              },
            ),
          },
          onShowFocusHighlight: (shown) => setState(() => _ring = shown),
          onFocusChange: (focused) {
            if (!focused) _read(null);
          },
          child: Semantics(
            label: 'Balance over the last ${widget.trend.days} days',
            value: '$amount $day, $changed',
            increasedValue: 'next day',
            decreasedValue: 'day before',
            onIncrease: () => _step(1),
            onDecrease: () => _step(-1),
            child: ExcludeSemantics(child: _chart(context, colors, text)),
          ),
        ),
        if (widget.trend.later case final later?)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Not shown here: ${_signed(later)} dated after today.',
              style: text.bodySmall,
            ),
          ),
      ],
    );
  }

  Widget _chart(BuildContext context, PaisaColors colors, TextTheme text) {
    final lines = ChartLines(
      _scale,
      style: text.bodySmall!.copyWith(fontSize: 12, fontFeatures: figures),
      scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35),
    );
    final side = lines.side;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth - side;
        int nearest(Offset at) =>
            (at.dx / width * _last).round().clamp(0, _last);
        return MouseRegion(
          cursor: SystemMouseCursors.precise,
          onEnter: (_) => _hold(true),
          onHover: (event) => _read(nearest(event.localPosition)),
          onExit: (_) {
            _hold(false);
            _read(null);
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Touching the same day again shows the period. A mouse is already
            // reading that day before it clicks.
            onTapUp: (d) {
              final day = nearest(d.localPosition);
              final again = day == _at && d.kind != PointerDeviceKind.mouse;
              _read(again ? null : day);
            },
            onHorizontalDragStart: (d) {
              _hold(true);
              _read(nearest(d.localPosition));
            },
            onHorizontalDragUpdate: (d) => _read(nearest(d.localPosition)),
            onHorizontalDragEnd: (_) => _hold(false),
            onHorizontalDragCancel: () => _hold(false),
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size(
                  constraints.maxWidth,
                  widget.height + _RibbonPainter.above + _RibbonPainter.below,
                ),
                foregroundPainter: _ring ? _FocusRing(colors.brand) : null,
                painter: _RibbonPainter(
                  curve: _curve,
                  lines: lines,
                  side: side,
                  colors: colors,
                  ends: (_name(0), _name(_last ~/ 2), _name(_last)),
                  day: _name(_at ?? _last),
                  place: _place,
                  open: _open,
                  held: _held,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// What changed, with an arrow. The colour only repeats what sign and arrow say.
class _Change extends StatelessWidget {
  const _Change(this.words, {required this.sign});

  final String words;
  final int sign;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final ink = switch (sign) {
      > 0 => colors.income,
      < 0 => colors.expense,
      _ => colors.muted,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.sunken,
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(7, 3, 8, 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              switch (sign) {
                > 0 => Icons.trending_up,
                < 0 => Icons.trending_down,
                _ => Icons.trending_flat,
              },
              size: 15,
              color: ink,
            ),
            const SizedBox(width: 5),
            Text(
              words,
              style: Theme.of(context).textTheme.labelMedium!
                  .copyWith(color: ink, fontSize: 12.5, fontFeatures: figures),
            ),
          ],
        ),
      ),
    );
  }
}

/// A soft line through all [heights]. It never leaves the range between two
/// neighbours, so it shows no balance that never was.
class _Curve {
  _Curve(this.heights) {
    final last = heights.length - 1;
    double step(int i) => heights[i + 1] - heights[i];
    _slopes = [
      for (var i = 0; i <= last; i++)
        if (i == 0)
          step(0)
        else if (i == last)
          step(last - 1)
        else
          step(i - 1) * step(i) > 0
              ? 2 * step(i - 1) * step(i) / (step(i - 1) + step(i))
              : 0,
    ];
  }

  /// From 0 at the lowest line to 1 at the highest. At least two.
  final List<double> heights;

  /// How steep the line is at each of them.
  late final List<double> _slopes;

  Path path(Rect plot) {
    final step = plot.width / (heights.length - 1);
    double y(double height) => plot.bottom - height * plot.height;
    final path = Path()..moveTo(plot.left, y(heights.first));
    for (var i = 1; i < heights.length; i++) {
      path.cubicTo(
        plot.left + (i - 2 / 3) * step,
        y(heights[i - 1] + _slopes[i - 1] / 3),
        plot.left + (i - 1 / 3) * step,
        y(heights[i] - _slopes[i] / 3),
        plot.left + i * step,
        y(heights[i]),
      );
    }
    return path;
  }

  /// How high the line is at a [part] of the width.
  double at(double part) {
    final last = heights.length - 1;
    final i = min((part * last).floor(), last - 1);
    final t = part * last - i;
    final (a, b) = (heights[i], heights[i + 1]);
    return a +
        (b - a) * t * t * (3 - 2 * t) +
        t * (1 - t) * ((1 - t) * _slopes[i] - t * _slopes[i + 1]);
  }
}

class _StepIntent extends Intent {
  const _StepIntent(this.by);

  final int by;
}

class _FocusRing extends CustomPainter {
  const _FocusRing(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      (Offset.zero & size).inflate(4),
      const Radius.circular(8),
    ),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );

  @override
  bool shouldRepaint(_FocusRing old) => old.color != color;
}

class _RibbonPainter extends CustomPainter {
  _RibbonPainter({
    required this.curve,
    required this.lines,
    required this.side,
    required this.colors,
    required this.ends,
    required this.day,
    required this.place,
    required this.open,
    required this.held,
  }) : super(repaint: Listenable.merge([place, open, held]));

  final _Curve curve;
  final ChartLines lines;
  final double side;
  final PaisaColors colors;

  /// The names of the first, the middle and the last day.
  final (String, String, String) ends;

  /// The name of the day where the dot stands.
  final String day;
  final Animation<double> place;
  final Animation<double> open;
  final Animation<double> held;

  /// Room for half an amount, and for the days.
  static const above = 9.0;
  static const below = 31.0;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(
      0,
      above,
      size.width - side,
      size.height - below,
    );
    lines.paint(canvas, plot, colors);

    final zero = lines.y(BigInt.zero, plot);
    final x = plot.left + place.value * plot.width;
    final dot = Offset(x, plot.bottom - curve.at(place.value) * plot.height);
    final shown = Curves.easeInOutCubic.transform(open.value);
    final line = curve.path(plot);
    Rect until(double right) => Rect.fromLTRB(-8, 0, right, plot.bottom + 8);

    canvas
      ..save()
      ..clipRect(until(plot.left + shown * (plot.width + 8)))
      ..drawPath(line, _stroke(colors.ink.withValues(alpha: 0.32)))
      ..clipRect(until(x))
      ..drawPath(
        Path.from(line)
          ..lineTo(plot.right, zero)
          ..lineTo(plot.left, zero)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(
            plot.topLeft,
            plot.bottomLeft,
            [
              colors.brand.withValues(alpha: 0.42),
              colors.brand.withValues(alpha: 0.03),
              colors.brand.withValues(alpha: 0.42),
            ],
            [0, (zero - plot.top) / plot.height, 1],
          ),
      )
      ..drawPath(line, _stroke(colors.brand))
      ..restore();

    // The dot comes once the line has reached it.
    final there = ((shown - place.value * 0.9) * 10).clamp(0.0, 1.0);
    if (there > 0) {
      final hair = Rect.fromLTRB(x - 0.5, plot.top - 5, x + 0.5, plot.bottom);
      canvas.drawRect(
        hair,
        Paint()
          ..shader = ui.Gradient.linear(
            hair.topLeft,
            hair.bottomLeft,
            [
              colors.brand.withValues(alpha: 0),
              colors.brand.withValues(alpha: 0.64 * there),
              colors.brand.withValues(alpha: 0.64 * there),
              colors.brand.withValues(alpha: 0),
            ],
            const [0, 0.32, 0.68, 1],
          ),
      );
      final size = there * (5 + held.value);
      canvas
        ..drawCircle(
          dot,
          size + 6 * there,
          Paint()..color = colors.brand.withValues(alpha: 0.22),
        )
        ..drawCircle(dot, size + 2 * there, Paint()..color = colors.card)
        ..drawCircle(dot, size, Paint()..color = colors.brand);
    }
    _days(canvas, plot, x, size.width);
  }

  static Paint _stroke(Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.25
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// The days below the line. The one that is read stands on a label of its own, and
  /// the others make room for it.
  void _days(Canvas canvas, Rect plot, double x, double width) {
    TextPainter words(String day, Color ink, [FontWeight? weight]) =>
        TextPainter(
          text: TextSpan(
            text: day,
            style: lines.style.copyWith(color: ink, fontWeight: weight),
          ),
          textDirection: TextDirection.ltr,
          textScaler: lines.scaler,
        )..layout();

    final chosen = words(day, colors.onFill, FontWeight.w600);
    final half = max(chosen.width / 2 + 8, 24.0);
    final middle = x.clamp(half, width - half);
    final top = plot.bottom + 11;

    final (first, between, last) = ends;
    Rect box(String name, double part) {
      final plain = words(name, colors.muted);
      final left = plot.left + part * (plot.width - plain.width);
      final box = Offset(left, top) & plain.size;
      plain.dispose();
      return box;
    }

    final (start, centre, end) = (
      box(first, 0),
      box(between, 0.5),
      box(last, 1),
    );
    final fits = centre.left - start.right > 10 && end.left - centre.right > 10;
    for (final (name, box) in [
      (first, start),
      if (fits) (between, centre),
      (last, end),
    ]) {
      final gap = max(box.left - middle, middle - box.right) - half;
      final room = ((gap - 4) / 12).clamp(0.0, 1.0);
      if (room == 0) continue;
      words(name, colors.muted.withValues(alpha: room))
        ..paint(canvas, box.topLeft)
        ..dispose();
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(middle, top + chosen.height / 2),
          width: half * 2,
          height: chosen.height + 8,
        ),
        const Radius.circular(7),
      ),
      Paint()..color = colors.fill,
    );
    chosen
      ..paint(canvas, Offset(middle - chosen.width / 2, top))
      ..dispose();
  }

  @override
  bool shouldRepaint(_RibbonPainter old) =>
      old.curve != curve ||
      old.lines != lines ||
      old.day != day ||
      old.ends != ends ||
      old.colors != colors;
}
