import 'dart:typed_data';

import 'package:meta/meta.dart';

/// Stands for a book beside its name. Without one a book has the rosette that is made
/// from its ID.
@immutable
sealed class BookPicture {
  const BookPicture();
}

/// One that comes with the app.
class ScenePicture extends BookPicture {
  const ScenePicture(this.scene);

  final Scene scene;

  @override
  bool operator ==(Object other) =>
      other is ScenePicture && other.scene == scene;

  @override
  int get hashCode => scene.hashCode;
}

/// A photo of the owner, made small.
class PhotoPicture extends BookPicture {
  const PhotoPicture(this.jpeg);

  final Uint8List jpeg;

  @override
  bool operator ==(Object other) =>
      identical(other, this) ||
      other is PhotoPicture &&
          other.jpeg.length == jpeg.length &&
          Iterable<int>.generate(jpeg.length)
              .every((i) => other.jpeg[i] == jpeg[i]);

  @override
  int get hashCode => Object.hash(jpeg.length, jpeg[jpeg.length ~/ 2]);
}

/// The names are kept on the server, so they must never change. An app that does not
/// know one yet shows the rosette.
enum Scene {
  beach('Beach'),
  hills('Mountains'),
  house('House'),
  city('City'),
  shop('Shop'),
  thali('Meal'),
  car('Car'),
  savings('Piggy bank'),
  lamps('Oil lamp'),
  balloons('Balloons'),
  books('Books'),
  fields('Fields');

  const Scene(this.label);

  final String label;
}

/// The Rules refuse more than this. A photo travels with its book to every member.
const maxPhotoBytes = 32 * 1024;

/// Reads the size of a JPEG without opening it. Null for anything else, or when it is
/// damaged. What comes from a server has to pass this before a decoder sees it, since a
/// small file can claim to be a huge picture.
({int width, int height})? jpegSize(Uint8List bytes) {
  int? word(int at) =>
      at + 1 < bytes.length ? bytes[at] << 8 | bytes[at + 1] : null;
  if (word(0) != 0xFFD8) return null;
  var at = 2;
  while (true) {
    final marker = word(at);
    final length = word(at + 2);
    if (marker == null || length == null) return null;
    if (marker < 0xFFC0 || marker > 0xFFFE || length < 2) return null;
    // The start of a frame. The three left out look like one, but are not.
    final isFrame =
        marker <= 0xFFCF && !const [0xFFC4, 0xFFC8, 0xFFCC].contains(marker);
    if (isFrame) {
      final (height, width) = (word(at + 5), word(at + 7));
      return height == null || width == null || height == 0 || width == 0
          ? null
          : (width: width, height: height);
    }
    // The picture itself begins before its size was named.
    if (marker == 0xFFDA) return null;
    at += 2 + length;
  }
}

/// What the server keeps for a book, checked. Null when it is nothing this app knows.
BookPicture? pictureFrom(Object? value) => switch (value) {
  final String name => switch (Scene.values.asNameMap()[name]) {
    final scene? => ScenePicture(scene),
    null => null,
  },
  final Uint8List bytes when isSmallPhoto(bytes) => PhotoPicture(bytes),
  _ => null,
};

bool isSmallPhoto(Uint8List bytes) =>
    bytes.length <= maxPhotoBytes &&
    switch (jpegSize(bytes)) {
      (:final width, :final height) => width <= 1024 && height <= 1024,
      null => false,
    };
