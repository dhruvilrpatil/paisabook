import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

/// A field for a short code, with one slot for each character. Characters spring
/// into place, and a pasted code fills all slots. After React Bits' Code Slots.
///
/// There is one real text field behind the slots, so the keyboard, pasting and
/// screen readers work as they do everywhere else.
class CodeSlots extends StatefulWidget {
  const CodeSlots({
    super.key,
    required this.controller,
    required this.length,
    required this.alphabet,
    required this.label,
    required this.wrongCharacter,
    this.enabled = true,
    this.validator,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final int length;

  /// Every character a code may contain.
  final String alphabet;
  final String label;

  /// Shown as soon as a character is typed that no code contains.
  final String wrongCharacter;
  final bool enabled;
  final FormFieldValidator<String>? validator;
  final VoidCallback? onSubmitted;

  @override
  State<CodeSlots> createState() => _CodeSlotsState();
}

class _CodeSlotsState extends State<CodeSlots> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_redraw);
    widget.controller.addListener(_redraw);
  }

  void _redraw() => setState(() {});

  @override
  void dispose() {
    widget.controller.removeListener(_redraw);
    _focus.dispose();
    super.dispose();
  }

  /// Spaces, dashes and other signs, and what consists of two halves, such as an emoji.
  /// Each half in a slot of its own could not be drawn.
  static final _noise = RegExp(
    r'[^\p{L}\p{N}]|[\u{10000}-\u{10FFFF}]',
    unicode: true,
  );

  TextEditingValue _clean(TextEditingValue _, TextEditingValue typed) {
    final text = typed.text.toUpperCase().replaceAll(_noise, '');
    final kept = text.substring(0, min(text.length, widget.length));
    return TextEditingValue(
      text: kept,
      selection: TextSelection.collapsed(offset: kept.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final text = widget.controller.text;
    final hasWrong = text.split('').any((c) => !widget.alphabet.contains(c));
    return FormField<String>(
      initialValue: text,
      validator: (_) => widget.validator?.call(widget.controller.text),
      builder: (field) {
        final error = hasWrong ? widget.wrongCharacter : field.errorText;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                ExcludeSemantics(child: _slots(colors, text, error != null)),
                Positioned.fill(
                  child: MergeSemantics(
                    child: Semantics(
                      label: widget.label,
                      child: TextField(
                        controller: widget.controller,
                        focusNode: _focus,
                        enabled: widget.enabled,
                        onChanged: field.didChange,
                        onSubmitted: (_) => widget.onSubmitted?.call(),
                        inputFormatters: [
                          TextInputFormatter.withFunction(_clean),
                        ],
                        autocorrect: false,
                        enableSuggestions: false,
                        textCapitalization: TextCapitalization.characters,
                        expands: true,
                        maxLines: null,
                        minLines: null,
                        keyboardType: TextInputType.visiblePassword,
                        textInputAction: TextInputAction.go,
                        showCursor: false,
                        // The slots show what was typed.
                        style: const TextStyle(color: Colors.transparent),
                        selectionControls: null,
                        decoration: const InputDecoration(
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: Theme.of(context).textTheme.bodySmall!
                        .copyWith(color: colors.attention),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _slots(PaisaColors colors, String text, bool wrong) => Row(
    children: [
      for (var i = 0; i < widget.length; i++) ...[
        // A wider gap in the middle makes the code easier to compare.
        if (i > 0) SizedBox(width: i == widget.length ~/ 2 ? 14 : 5),
        Expanded(
          child: AspectRatio(
            aspectRatio: 0.72,
            child: _Slot(
              character: i < text.length ? text[i] : null,
              next: _focus.hasFocus && i == min(text.length, widget.length - 1),
              wrong:
                  wrong &&
                  i < text.length &&
                  !widget.alphabet.contains(text[i]),
              colors: colors,
            ),
          ),
        ),
      ],
    ],
  );
}

class _Slot extends StatelessWidget {
  const _Slot({
    required this.character,
    required this.next,
    required this.wrong,
    required this.colors,
  });

  final String? character;
  final bool next;
  final bool wrong;
  final PaisaColors colors;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: isStill(context)
        ? Duration.zero
        : const Duration(milliseconds: 140),
    decoration: BoxDecoration(
      color: character == null ? colors.sunken : colors.card,
      borderRadius: const BorderRadius.all(Radius.circular(10)),
      border: Border.all(
        color: wrong
            ? colors.attention
            : next
            ? colors.brand
            : colors.outline,
        width: wrong || next ? 2 : 1,
      ),
    ),
    padding: const EdgeInsets.all(4),
    child: FittedBox(
      child: switch (character) {
        null => Text('–', style: TextStyle(color: colors.outline)),
        final shown => SpringValue(
          key: ValueKey(shown),
          from: 0,
          target: 1,
          builder: (context, value) => Transform.translate(
            offset: Offset(0, 8 * (1 - value)),
            child: Transform.scale(
              scale: 0.5 + 0.5 * value,
              child: Text(
                shown,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: wrong ? colors.attention : colors.ink,
                ),
              ),
            ),
          ),
        ),
      },
    ),
  );
}
