import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

/// Keys for amounts, which also work things out: the last key opens a row with
/// plus, minus, times and divided by.
///
/// They type into [controller] at its cursor, like any other keyboard would.
class Keypad extends StatefulWidget {
  const Keypad({super.key, required this.controller, this.enabled = true});

  final TextEditingController controller;
  final bool enabled;

  @override
  State<Keypad> createState() => _KeypadState();
}

class _KeypadState extends State<Keypad> {
  static const _operators = {
    '+': 'plus',
    '−': 'minus',
    '×': 'times',
    '÷': 'divided by',
  };

  /// Open from the start when there is something to work out already.
  late bool _calculates = widget.controller.text.contains(RegExp('[+−×÷]'));

  void _type(String text) {
    final value = widget.controller.value;
    // Without a cursor, at the end.
    final at = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    widget.controller.value = TextEditingValue(
      text: value.text.replaceRange(at.start, at.end, text),
      selection: TextSelection.collapsed(offset: at.start + text.length),
    );
  }

  void _erase() {
    final value = widget.controller.value;
    final at = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    final from = at.isCollapsed ? at.start - 1 : at.start;
    if (from < 0) return;
    widget.controller.value = TextEditingValue(
      text: value.text.replaceRange(from, at.end, ''),
      selection: TextSelection.collapsed(offset: from),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final operators = _row([
      for (final MapEntry(:key, :value) in _operators.entries)
        _key(key, value, () => _type(key), strong: true),
    ]);
    return DecoratedBox(
      decoration: BoxDecoration(color: colors.card),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isStill(context))
            if (_calculates) operators else const SizedBox.shrink()
          else
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.bottomCenter,
              child: _calculates
                  ? operators
                  : const SizedBox(width: double.infinity),
            ),
          _row([
            for (final digit in ['1', '2', '3']) _digit(digit),
            _sign(Icons.backspace_outlined, 'Delete the last one', _erase),
            _sign(
              _calculates ? Icons.calculate : Icons.calculate_outlined,
              _calculates ? 'Hide the calculator' : 'Calculator',
              () => setState(() => _calculates = !_calculates),
            ),
          ]),
          _row([
            for (final digit in ['4', '5', '6']) _digit(digit),
            _key('.', 'point', () => _type('.')),
            _key('C', 'Clear the amount', widget.controller.clear),
          ]),
          _row([
            for (final digit in ['7', '8', '9', '0']) _digit(digit),
            _key('00', 'double zero', () => _type('00')),
          ], last: true),
        ],
      ),
    );
  }

  Widget _row(List<Widget> keys, {bool last = false}) {
    final line = BorderSide(color: PaisaColors.of(context).line);
    return DecoratedBox(
      decoration: BoxDecoration(border: last ? null : Border(bottom: line)),
      child: Row(
        children: [
          for (final (i, key) in keys.indexed)
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: i == 0 ? null : Border(left: line),
                ),
                child: key,
              ),
            ),
        ],
      ),
    );
  }

  Widget _digit(String digit) => _key(digit, digit, () => _type(digit));

  Widget _key(
    String text,
    String name,
    VoidCallback onPressed, {
    bool strong = false,
  }) {
    final colors = PaisaColors.of(context);
    return _button(
      name,
      onPressed,
      Text(
        text,
        style: TextStyle(
          fontSize: 25,
          fontWeight: FontWeight.w300,
          height: 1.1,
          color: strong ? colors.brand : colors.ink,
        ),
      ),
    );
  }

  Widget _sign(IconData icon, String name, VoidCallback onPressed) =>
      _button(name, onPressed, Icon(icon, size: 26));

  Widget _button(String name, VoidCallback onPressed, Widget face) => Semantics(
    button: true,
    enabled: widget.enabled,
    label: name,
    excludeSemantics: true,
    onTap: widget.enabled ? onPressed : null,
    child: InkWell(
      // The cursor stays in the amount.
      canRequestFocus: false,
      onTap: !widget.enabled
          ? null
          : () {
              HapticFeedback.lightImpact();
              onPressed();
            },
      child: SizedBox(
        height: 52,
        child: Center(
          child: Opacity(opacity: widget.enabled ? 1 : 0.4, child: face),
        ),
      ),
    ),
  );
}
