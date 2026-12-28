import 'package:material_ui/material_ui.dart';

import 'engraving.dart' show seedOf;
import 'motion.dart';
import 'theme.dart';

/// A code that stays hidden until it is asked for, so nobody can read it over a
/// shoulder. Its characters settle one after another. After React Bits' Key
/// Reveal.
class KeyReveal extends StatefulWidget {
  const KeyReveal({
    super.key,
    required this.value,
    required this.alphabet,
    required this.onCopy,
    this.name = 'code',
  });

  final String value;

  /// Characters to pass through while settling.
  final String alphabet;
  final VoidCallback onCopy;

  /// What this is, in the names of its buttons.
  final String name;

  @override
  State<KeyReveal> createState() => _KeyRevealState();
}

class _KeyRevealState extends State<KeyReveal>
    with SingleTickerProviderStateMixin {
  late final _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: 1,
  );
  bool _shown = false;

  @override
  void didUpdateWidget(KeyReveal old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && _shown) _play();
  }

  void _play() =>
      isStill(context) ? _settle.value = 1 : _settle.forward(from: 0);

  void _toggle() {
    setState(() => _shown = !_shown);
    if (_shown) _play();
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  /// What is visible at [progress]: settled characters, then ones still
  /// changing, then dots.
  String _at(double progress) {
    if (progress == 1) return widget.value;
    final front = progress * (widget.value.length + 3);
    return [
      for (var i = 0; i < widget.value.length; i++)
        if (i < front - 3)
          widget.value[i]
        else if (i < front)
          widget.alphabet[seedOf('$i ${(progress * 18).floor()}') %
              widget.alphabet.length]
        else
          '•',
    ].join();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.sunken,
        borderRadius: controlRadius,
        border: Border.all(color: colors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                label: _shown
                    ? 'The ${widget.name} is ${widget.value.split('').join(' ')}'
                    : 'The ${widget.name} is hidden',
                liveRegion: true,
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AnimatedBuilder(
                    animation: _settle,
                    builder: (context, _) => _cells(
                      _shown ? _at(_settle.value) : '•' * widget.value.length,
                      colors,
                      MediaQuery.textScalerOf(context).scale(26) / 26,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: _toggle,
              icon: Icon(
                _shown
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              tooltip: '${_shown ? 'Hide' : 'Show'} ${widget.name}',
            ),
            IconButton(
              onPressed: widget.onCopy,
              icon: const Icon(Icons.copy_outlined),
              tooltip: 'Copy ${widget.name}',
            ),
          ],
        ),
      ),
    );
  }

  /// Every character in a cell of the same width, so that nothing shifts, and
  /// in two groups, which are easier to read out.
  static Widget _cells(String text, PaisaColors colors, double scale) => Row(
    children: [
      for (var i = 0; i < text.length; i++)
        Container(
          width: 24 * scale,
          margin: EdgeInsets.only(left: i == text.length ~/ 2 ? 12 * scale : 0),
          alignment: Alignment.center,
          child: Text(
            text[i],
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w600,
              color: colors.ink,
            ),
          ),
        ),
    ],
  );
}
