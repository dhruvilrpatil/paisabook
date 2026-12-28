import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'aurora.dart';
import 'theme.dart';

/// The surface that lies on the aurora and holds what a page is about.
class Sheet extends StatelessWidget {
  const Sheet({super.key, required this.child, this.color});

  static const radius = Radius.circular(24);

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
    color: color ?? PaisaColors.of(context).page,
    borderRadius: const BorderRadius.vertical(top: radius),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

/// A page with a title on the aurora and its content on a sheet.
class SheetPage extends StatelessWidget {
  const SheetPage({
    super.key,
    required this.title,
    this.icon,
    required this.body,
    this.actions = const [],
    this.maxWidth = formWidth,
    this.floating,
  });

  /// The width of pages with a form or a short list.
  static const formWidth = 520.0;

  final String title;

  /// Stands before the title.
  final IconData? icon;
  final List<Widget> actions;

  /// How wide the content is. On a wide screen the title stands above it, and not
  /// in the far corner.
  final double maxWidth;
  final Widget body;

  /// Stays at the bottom, above the content.
  final Widget? floating;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: deviceBars(context),
    child: Scaffold(
      backgroundColor: HeadColors.night,
      body: Stack(
        children: [
          const Positioned.fill(child: Aurora()),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                OnHead(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: SizedBox(
                      height: kToolbarHeight + 8,
                      // The bar cannot grow, so title and actions share it.
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.3,
                        child: AppBar(
                          primary: false,
                          backgroundColor: Colors.transparent,
                          title: icon == null
                              ? Text(title)
                              // Smaller rather than cut off, beside its actions.
                              : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    children: [
                                      Icon(icon),
                                      const SizedBox(width: 10),
                                      Text(title),
                                    ],
                                  ),
                                ),
                          titleSpacing: ModalRoute.canPopOf(context) ?? false
                              ? 4
                              : 20,
                          actions: actions,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Sheet(
                    child: SizedBox(width: double.infinity, child: body),
                  ),
                ),
              ],
            ),
          ),
          if (floating case final floating?)
            Align(alignment: Alignment.bottomCenter, child: floating),
        ],
      ),
    ),
  );
}
