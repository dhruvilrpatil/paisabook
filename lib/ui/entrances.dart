import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Lets a row spring into view the first time it appears. After React Bits'
/// Animated List.
class SpringIn extends StatelessWidget {
  const SpringIn({super.key, required this.child, required this.order});

  final Widget child;

  /// Rows that arrive together follow each other in this order. Null for a row
  /// that was there before.
  final int? order;

  @override
  Widget build(BuildContext context) => SpringValue(
    from: order == null ? 1 : 0,
    target: 1,
    delay: Duration(milliseconds: 35 * min(order ?? 0, 8)),
    builder: (context, value) {
      if (value == 1) return child;
      return Opacity(
        opacity: value.clamp(0, 1),
        alwaysIncludeSemantics: true,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - value)),
          child: Transform.scale(scale: 0.97 + 0.03 * value, child: child),
        ),
      );
    },
  );
}

/// Remembers which rows have been shown, so that each springs in only once and
/// scrolling never brings the movement back.
class Arrivals {
  final Set<String> _seen = {};
  Map<String, int> _now = const {};

  /// Tell this about all rows, in order, before building any of them.
  void record(Iterable<String> ids) {
    final fresh = [
      for (final id in ids)
        if (_seen.add(id)) id,
    ];
    if (fresh.isEmpty) return;
    _now = {for (final (i, id) in fresh.take(8).indexed) id: i};
    WidgetsBinding.instance.addPostFrameCallback((_) => _now = const {});
  }

  int? orderOf(String id) => _now[id];
}

/// A sentence whose words come into focus one after another. After React Bits'
/// Blur Text.
class BlurText extends StatelessWidget {
  const BlurText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (isStill(context)) return Text(text, style: style);
    final words = text.split(' ');
    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Wrap(
          children: [
            for (final (i, word) in words.indexed)
              SpringValue(
                from: 0,
                target: 1,
                spring: PaisaSprings.trailing,
                delay: Duration(milliseconds: 60 * i),
                builder: (context, value) {
                  final shown = Text(
                    i == words.length - 1 ? word : '$word ',
                    style: style,
                  );
                  final blur = 7 * (1 - value).clamp(0.0, 1.0);
                  return Opacity(
                    opacity: value.clamp(0, 1),
                    child: Transform.translate(
                      offset: Offset(0, 10 * (1 - value)),
                      child: blur < 0.1
                          ? shown
                          : ImageFiltered(
                              imageFilter: ImageFilter.blur(
                                sigmaX: blur,
                                sigmaY: blur,
                              ),
                              child: shown,
                            ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Text with a light passing over it, while something is being waited for. After
/// React Bits' Shiny Text.
class ShinyText extends StatefulWidget {
  const ShinyText(
    this.text, {
    super.key,
    this.style,
    this.align,
    this.shining = true,
  });

  final String text;
  final TextStyle? style;
  final TextAlign? align;
  final bool shining;

  @override
  State<ShinyText> createState() => _ShinyTextState();
}

class _ShinyTextState extends State<ShinyText>
    with SingleTickerProviderStateMixin {
  late final _pass = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(ShinyText old) {
    super.didUpdateWidget(old);
    _update();
  }

  void _update() {
    if (widget.shining && !isStill(context)) {
      if (!_pass.isAnimating) _pass.repeat();
    } else {
      _pass.stop();
    }
  }

  @override
  void dispose() {
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Text(
      widget.text,
      style: widget.style,
      textAlign: widget.align,
    );
    if (!widget.shining || isStill(context)) return text;
    return AnimatedBuilder(
      animation: _pass,
      child: text,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (area) {
          final at = -0.4 + 1.8 * _pass.value;
          double stop(double x) => x.clamp(0.0, 1.0);
          return LinearGradient(
            colors: const [
              Color(0xB8000000),
              Color(0xFF000000),
              Color(0xB8000000),
            ],
            stops: [stop(at - 0.25), stop(at), stop(at + 0.25)],
          ).createShader(area);
        },
        child: child,
      ),
    );
  }
}
