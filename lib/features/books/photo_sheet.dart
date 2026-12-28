import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/book.dart';
import '../../domain/book_picture.dart';
import '../../ui/engraving.dart';
import '../../ui/scene_art.dart';
import '../../ui/theme.dart';

/// What somebody wants to stand for a book. A photo of their own still has to be
/// chosen.
typedef PhotoChoice = ({bool isOwn, BookPicture? picture});

/// Null when nothing was chosen. [offersOwn] is false on devices that cannot show their
/// photos to this app yet.
Future<PhotoChoice?> askForPhoto(
  BuildContext context,
  Book book, {
  required bool offersOwn,
}) => showModalBottomSheet<PhotoChoice>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 520),
  builder: (_) => _PhotoSheet(book, offersOwn: offersOwn),
);

class _PhotoSheet extends StatelessWidget {
  const _PhotoSheet(this.book, {required this.offersOwn});

  final Book book;
  final bool offersOwn;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    void choose(PhotoChoice choice) {
      HapticFeedback.selectionClick();
      Navigator.pop(context, choice);
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Photo of this book', style: text.titleLarge),
            ),
            if (book.kind == BookKind.group)
              Text('Everyone in this book sees it.', style: text.bodySmall),
            const SizedBox(height: 16),
            if (offersOwn) ...[
              FilledButton.icon(
                onPressed: () => choose((isOwn: true, picture: null)),
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: const Text('Choose from your device'),
              ),
              const SizedBox(height: 20),
              Text('Or take one of these', style: text.titleSmall),
              const SizedBox(height: 10),
            ],
            LayoutBuilder(
              builder: (context, constraints) {
                const least = 76.0;
                final slot =
                    constraints.maxWidth / (constraints.maxWidth ~/ least);
                return Wrap(
                  runSpacing: 10,
                  children: [
                    for (final scene in Scene.values)
                      SizedBox(
                        width: slot,
                        child: _Tile(
                          scene,
                          isChosen: book.picture == ScenePicture(scene),
                          onTap: () => choose((
                            isOwn: false,
                            picture: ScenePicture(scene),
                          )),
                        ),
                      ),
                  ],
                );
              },
            ),
            if (book.picture != null) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => choose((isOwn: false, picture: null)),
                icon: Seal(book.id, size: 28),
                label: const Text('Back to the pattern'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.scene, {required this.isChosen, required this.onTap});

  final Scene scene;
  final bool isChosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return Semantics(
      button: true,
      selected: isChosen,
      label: scene.label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: controlRadius,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isChosen
                            ? colors.brand
                            : colors.brand.withValues(alpha: 0),
                        width: 2.5,
                      ),
                    ),
                    child: SceneArt(scene, size: 56),
                  ),
                  if (isChosen)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: colors.brand,
                        child: Icon(Icons.check, size: 14, color: colors.card),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    scene.label,
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      fontSize: 12,
                      color: isChosen ? colors.ink : null,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
