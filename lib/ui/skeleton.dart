import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'icon_rail.dart';
import 'motion.dart';
import 'theme.dart';

/// Stands where content will be, in its shape and size, so that nothing moves when it
/// arrives. Breathes slowly while it waits, and says [label] to a screen reader.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (isStill(context)) {
      _breath
        ..stop()
        ..value = 1;
    } else if (!_breath.isAnimating) {
      unawaited(_breath.repeat(reverse: true));
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    liveRegion: true,
    child: ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: FadeTransition(
            opacity: _breath.drive(
              Tween(
                begin: 0.45,
                end: 1.0,
              ).chain(CurveTween(curve: Curves.easeInOut)),
            ),
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}

/// One shape of a [Skeleton]. As high as a line of text when [lines] is given.
class Bone extends StatelessWidget {
  const Bone({super.key, this.width, this.height = 14, this.radius = 7})
    : isRound = false;

  const Bone.circle(double size, {super.key})
    : width = size,
      height = size,
      radius = 0,
      isRound = true;

  final double? width;
  final double height;
  final double radius;
  final bool isRound;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.muted.withValues(alpha: 0.16),
          colors.raised,
        ),
        shape: isRound ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isRound ? null : BorderRadius.circular(radius),
      ),
    );
  }
}

/// A line of text that is not there yet, exactly as high as one in [style].
class BoneLine extends StatelessWidget {
  const BoneLine(this.style, {super.key, required this.width});

  final TextStyle style;
  final double width;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.centerLeft,
    children: [
      Text(' ', style: style),
      Bone(
        width: width,
        height: MediaQuery.textScalerOf(context).scale(style.fontSize!) * 0.72,
      ),
    ],
  );
}

/// Rows with a round picture, two lines and maybe an amount, such as books and members.
class BoneRows extends StatelessWidget {
  const BoneRows({
    super.key,
    required this.count,
    this.picture = 46,
    this.hasAmount = true,
    this.space = 12,
    this.hasLines = true,
    this.color,
  });

  final int count;
  final double picture;
  final bool hasAmount;

  /// Above and below what is in a row.
  final double space;
  final bool hasLines;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0 && hasLines) const Divider(),
          ColoredBox(
            color: color ?? PaisaColors.of(context).card,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: space),
              child: Row(
                children: [
                  Bone.circle(picture),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BoneLine(text.titleLarge!, width: 92 + 24.0 * (i % 3)),
                        BoneLine(text.bodySmall!, width: 74),
                      ],
                    ),
                  ),
                  if (hasAmount) const Bone(width: 72, height: 16),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The ring of a month with its signs, as high as the head of a book.
class BoneHead extends StatelessWidget {
  const BoneHead({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 4, 16, 16),
    child: SizedBox(
      height: IconRail.slot * 5,
      child: Row(
        children: [
          Column(
            children: [
              for (var i = 0; i < 5; i++)
                const SizedBox(
                  width: IconRail.slot,
                  height: IconRail.slot,
                  child: Center(child: Bone(width: 22, height: 22)),
                ),
            ],
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              children: [
                SizedBox(height: 17),
                Bone(width: 118),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Bone.circle(140),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 18,
                        children: [
                          Bone(width: 64),
                          Bone(width: 52),
                          Bone(width: 60),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Lets what has just arrived fade in instead of popping up.
class Arrive extends StatelessWidget {
  const Arrive({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => isStill(context)
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          builder: (_, value, child) => Opacity(
            opacity: value,
            alwaysIncludeSemantics: true,
            child: child,
          ),
          child: child,
        );
}
