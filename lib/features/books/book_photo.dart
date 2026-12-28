import 'package:material_ui/material_ui.dart';

import '../../domain/book.dart';
import '../../domain/book_picture.dart';
import '../../ui/engraving.dart';
import '../../ui/scene_art.dart';

/// Stands for a book: its photo, a picture that comes with the app, or the rosette made
/// from its ID. Silent for screen readers, because the name of the book is beside it.
class BookPhoto extends StatefulWidget {
  const BookPhoto(
    this.id, {
    super.key,
    required this.picture,
    required this.size,
    this.faded = false,
  });

  BookPhoto.of(Book book, {super.key, required this.size})
    : id = book.id,
      picture = book.picture,
      faded = book.archived;

  final String id;
  final BookPicture? picture;
  final double size;
  final bool faded;

  @override
  State<BookPhoto> createState() => _BookPhotoState();
}

class _BookPhotoState extends State<BookPhoto> {
  MemoryImage? _photo;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void didUpdateWidget(BookPhoto old) {
    super.didUpdateWidget(old);
    // The same photo is not opened again whenever something else changes.
    if (old.picture != widget.picture) _open();
  }

  void _open() => _photo = switch (widget.picture) {
    PhotoPicture(:final jpeg) => MemoryImage(jpeg),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final seal = Seal(widget.id, size: widget.size, faded: widget.faded);
    final picture = switch (widget.picture) {
      null => seal,
      ScenePicture(:final scene) => SceneArt(scene, size: widget.size),
      PhotoPicture() => ClipOval(
        child: Image(
          image: _photo!,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => seal,
        ),
      ),
    };
    if (!widget.faded || widget.picture == null) return picture;
    return Opacity(
      opacity: 0.6,
      child: ColorFiltered(colorFilter: _grey, child: picture),
    );
  }

  static const _grey = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);
}
