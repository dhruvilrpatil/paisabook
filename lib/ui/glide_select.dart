import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

/// A field that opens a short menu, whose highlight glides between the rows.
/// After React Bits' Glide Select.
class GlideSelect<T> extends StatefulWidget {
  const GlideSelect({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final T value;
  final Map<T, String> options;

  /// Null switches it off.
  final ValueChanged<T>? onChanged;

  /// With this it is a plain line inside a panel, and says what the choice is for.
  final String? hint;

  @override
  State<GlideSelect<T>> createState() => _GlideSelectState<T>();
}

class _GlideSelectState<T> extends State<GlideSelect<T>> {
  bool _open = false;

  Future<void> _choose() async {
    final field = context.findRenderObject()! as RenderBox;
    final navigator = Navigator.of(context);
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    setState(() => _open = true);
    final chosen = await navigator.push(
      _GlideRoute<T>(
        field: field.localToGlobal(Offset.zero, ancestor: overlay) & field.size,
        value: widget.value,
        options: widget.options,
        colors: InheritedTheme.capture(from: context, to: navigator.context),
        still: isStill(context),
      ),
    );
    if (!mounted) return;
    setState(() => _open = false);
    if (chosen != null) widget.onChanged?.call(chosen.$1);
  }

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final enabled = widget.onChanged != null;
    return Semantics(
      button: true,
      enabled: enabled,
      expanded: _open,
      label: widget.label,
      value: widget.options[widget.value],
      onTap: enabled ? _choose : null,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: controlRadius,
        onTap: enabled ? _choose : null,
        child: widget.hint == null ? _field(colors) : _line(colors),
      ),
    );
  }

  Widget _line(PaisaColors colors) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      child: Row(
        children: [
          Expanded(
            // Below each other when the words are too long for one line.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Text(
                  widget.options[widget.value] ?? '',
                  style: text.bodyLarge!.copyWith(
                    color: colors.brand,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  widget.hint!,
                  style: text.bodyMedium!.copyWith(
                    color: colors.muted,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.expand_more, size: 20, color: colors.muted),
        ],
      ),
    );
  }

  Widget _field(PaisaColors colors) => InputDecorator(
    isFocused: _open,
    decoration: InputDecoration(
      labelText: widget.label,
      enabled: widget.onChanged != null,
      suffixIcon: AnimatedRotation(
        turns: _open ? 0.5 : 0,
        duration: isStill(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        child: Icon(Icons.expand_more, color: colors.muted),
      ),
    ),
    child: Text(
      widget.options[widget.value] ?? '',
      style: Theme.of(context).textTheme.bodyLarge,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

/// Returns the choice in a record, so that choosing null differs from closing.
class _GlideRoute<T> extends PopupRoute<(T,)> {
  _GlideRoute({
    required this.field,
    required this.value,
    required this.options,
    required this.colors,
    required this.still,
  });

  final Rect field;
  final T value;
  final Map<T, String> options;
  final CapturedThemes colors;
  final bool still;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Close the menu';

  @override
  Duration get transitionDuration =>
      still ? Duration.zero : const Duration(milliseconds: 170);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final media = MediaQuery.of(context);
    final below = media.size.height - media.padding.bottom - field.bottom - 12;
    final above = field.top - media.padding.top - 12;
    final opensDown =
        below >= min(280, options.length * 48.0) || below >= above;
    return colors.wrap(
      CustomSingleChildLayout(
        delegate: _MenuPlace(
          field,
          opensDown: opensDown,
          room: opensDown ? below : above,
        ),
        child: FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween(begin: 0.94, end: 1.0).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
            alignment: opensDown ? Alignment.topCenter : Alignment.bottomCenter,
            child: _Menu(value: value, options: options),
          ),
        ),
      ),
    );
  }
}

class _MenuPlace extends SingleChildLayoutDelegate {
  _MenuPlace(this.field, {required this.opensDown, required this.room});

  final Rect field;
  final bool opensDown;
  final double room;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: field.width,
        maxWidth: field.width,
        maxHeight: max(min(room, 420), 96),
      );

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
    field.left,
    opensDown ? field.bottom + 6 : field.top - child.height - 6,
  );

  @override
  bool shouldRelayout(_MenuPlace old) =>
      old.field != field || old.opensDown != opensDown || old.room != room;
}

class _Menu<T> extends StatefulWidget {
  const _Menu({required this.value, required this.options});

  final T value;
  final Map<T, String> options;

  @override
  State<_Menu<T>> createState() => _MenuState<T>();
}

class _MenuState<T> extends State<_Menu<T>> {
  late int _lit = max(widget.options.keys.toList().indexOf(widget.value), 0);

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final style = Theme.of(context).textTheme.bodyLarge!;
    final row = max(
      48.0,
      MediaQuery.textScalerOf(context).scale(style.fontSize!) * 1.45 + 20,
    );
    return Shortcuts(
      // A browser would scroll with these keys instead.
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.arrowDown): NextFocusIntent(),
        SingleActivator(LogicalKeyboardKey.arrowUp): PreviousFocusIntent(),
      },
      child: Material(
        color: colors.raised,
        elevation: 10,
        shadowColor: Colors.black54,
        shape: RoundedRectangleBorder(
          borderRadius: controlRadius,
          side: BorderSide(color: colors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: isStill(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                left: 6,
                right: 6,
                top: _lit * row,
                height: row,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.brandSoft,
                    borderRadius: const BorderRadius.all(Radius.circular(10)),
                  ),
                ),
              ),
              Column(
                children: [
                  for (final (i, option) in widget.options.entries.indexed)
                    Semantics(
                      selected: option.key == widget.value,
                      child: InkWell(
                        autofocus: i == _lit,
                        focusColor: Colors.transparent,
                        hoverColor: Colors.transparent,
                        onHover: (over) {
                          if (over) setState(() => _lit = i);
                        },
                        onFocusChange: (focused) {
                          if (focused) setState(() => _lit = i);
                        },
                        onTap: () => Navigator.pop(context, (option.key,)),
                        child: SizedBox(
                          height: row,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    option.value,
                                    style: style.copyWith(
                                      color: i == _lit
                                          ? colors.onBrandSoft
                                          : colors.ink,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (option.key == widget.value)
                                  Icon(
                                    Icons.check,
                                    size: 20,
                                    color: i == _lit
                                        ? colors.onBrandSoft
                                        : colors.brand,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
