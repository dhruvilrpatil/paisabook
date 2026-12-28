import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import '../../domain/book_picture.dart';
import '../../domain/failures.dart';

/// Large enough for the largest place it is shown in, on the sharpest screens.
const _side = 256;

/// Cuts a square out of any picture and makes a small JPEG of it. Nothing else that is
/// in the file is kept, such as where the photo was taken.
Future<Uint8List> smallPhoto(Uint8List file) async {
  final ui.Image square;
  try {
    square = await _square(file);
  } on Object {
    throw const PhotoFailure(PhotoProblem.unreadable);
  }
  final pixels = await square.toByteData();
  square.dispose();
  final image = img.Image.fromBytes(
    width: _side,
    height: _side,
    bytes: pixels!.buffer,
    numChannels: 4,
  );
  for (final quality in const [82, 70, 55, 40, 25]) {
    final jpeg = img.encodeJpg(
      image,
      quality: quality,
      chroma: img.JpegChroma.yuv420,
    );
    if (jpeg.length <= maxPhotoBytes) return jpeg;
  }
  return img.encodeJpg(image, quality: 10, chroma: img.JpegChroma.yuv420);
}

Future<ui.Image> _square(Uint8List file) async {
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(file),
    getTargetSize: (width, height) {
      // Larger than any camera. Opening it could take all the memory.
      if (width * height > 200000000) throw StateError('too large');
      // Twice the size that is needed, so that edges become smooth.
      final scale = 2 * _side / min(width, height);
      return scale >= 1
          ? const ui.TargetImageSize()
          : ui.TargetImageSize(
              width: (width * scale).ceil(),
              height: (height * scale).ceil(),
            );
    },
  );
  final picture = (await codec.getNextFrame()).image;
  codec.dispose();
  final (width, height) = (picture.width.toDouble(), picture.height.toDouble());
  final side = min(width, height);
  // Faces are mostly in the upper part of a tall photo.
  final cut = ui.Rect.fromLTWH(
    (width - side) / 2,
    (height - side) * 0.35,
    side,
    side,
  );
  final recorder = ui.PictureRecorder();
  final whole = ui.Rect.fromLTWH(0, 0, _side.toDouble(), _side.toDouble());
  ui.Canvas(recorder)
    // JPEG knows no transparency.
    ..drawRect(whole, ui.Paint()..color = const ui.Color(0xFFFFFFFF))
    ..drawImageRect(
      picture,
      cut,
      whole,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  final drawing = recorder.endRecording();
  final square = await drawing.toImage(_side, _side);
  drawing.dispose();
  picture.dispose();
  return square;
}
