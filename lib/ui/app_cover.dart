import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'entrances.dart';
import 'theme.dart';

/// The logo of PaisaBook. The icon and the start screen of the phone are made from the same
/// picture, by `tool/make_icons.py`.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 88});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/brand/logo.png',
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}

/// What stands on the screen while the app starts, and in the list of recent apps. Both
/// look the same, and like the screen that the phone itself shows first, so nothing jumps.
class AppCover extends StatelessWidget {
  const AppCover({super.key, this.message});

  /// What the app is doing. Without it, nothing moves.
  final String? message;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: deviceBars(context, isNight: true),
    // Stands above every page, so it has to bring the look of letters along.
    child: Material(
      color: HeadColors.night,
      child: OnHead(
        child: Builder(
          builder: (context) {
            final text = Theme.of(context).textTheme;
            final message = this.message;
            return Stack(
              fit: StackFit.expand,
              children: [
                // Exactly in the middle, where the phone draws it too.
                const Center(child: AppMark()),
                Align(
                  alignment: const Alignment(0, 0.72),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.6,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('PaisaBook', style: text.headlineSmall),
                          const SizedBox(height: 6),
                          // As high with words as without.
                          if (message == null)
                            Text('', style: text.bodyMedium)
                          else
                            ShinyText(
                              message,
                              shining: true,
                              align: TextAlign.center,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
