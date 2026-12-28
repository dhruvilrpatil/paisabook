import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:paisabook/domain/book_picture.dart';

void main() {
  Uint8List jpeg(int width, int height) =>
      img.encodeJpg(img.Image(width: width, height: height), quality: 40);

  test('the size of a JPEG is read without opening it', () {
    expect(jpegSize(jpeg(256, 200)), (width: 256, height: 200));
    expect(jpegSize(jpeg(1, 1)), (width: 1, height: 1));
    expect(jpegSize(img.encodePng(img.Image(width: 9, height: 9))), isNull);
    expect(jpegSize(Uint8List(0)), isNull);
    expect(jpegSize(Uint8List.fromList([0xFF, 0xD8])), isNull);
  });

  test('a damaged file never throws and never passes for another size', () {
    final whole = jpeg(64, 48);
    for (var length = 0; length < whole.length; length++) {
      final size = jpegSize(Uint8List.sublistView(whole, 0, length));
      expect(size, anyOf(isNull, (width: 64, height: 48)));
    }
    for (var at = 0; at < whole.length; at++) {
      for (final value in [0x00, 0x7F, 0xFF]) {
        jpegSize(Uint8List.fromList(whole)..[at] = value);
      }
    }
  });

  test('only what this app knows becomes a picture', () {
    expect(pictureFrom('beach'), const ScenePicture(Scene.beach));
    expect(pictureFrom('from a newer app'), isNull);
    expect(pictureFrom(null), isNull);
    expect(pictureFrom(7), isNull);
    final photo = jpeg(256, 256);
    expect(pictureFrom(photo), PhotoPicture(Uint8List.fromList(photo)));
    // Tiny files that claim to be huge.
    expect(pictureFrom(jpeg(1025, 8)), isNull);
    expect(pictureFrom(img.encodePng(img.Image(width: 9, height: 9))), isNull);
    final padded = Uint8List(maxPhotoBytes + 1)..setAll(0, photo);
    expect(pictureFrom(padded), isNull);
    expect(
      pictureFrom(Uint8List.sublistView(padded, 0, maxPhotoBytes)),
      isA<PhotoPicture>(),
    );
  });

  test('photos are the same when their bytes are', () {
    final (a, b) = (PhotoPicture(jpeg(8, 8)), PhotoPicture(jpeg(8, 8)));
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a == PhotoPicture(jpeg(16, 8)), isFalse);
    expect(a == PhotoPicture(Uint8List.fromList(a.jpeg)..[30] ^= 1), isFalse);
  });

  test('the names on the server never change', () {
    // Books keep these names. Add new ones, but never rename or remove one.
    expect(Scene.values.map((scene) => scene.name), [
      'beach',
      'hills',
      'house',
      'city',
      'shop',
      'thali',
      'car',
      'savings',
      'lamps',
      'balloons',
      'books',
      'fields',
    ]);
    // What the Rules accept.
    for (final scene in Scene.values) {
      expect(scene.name, matches(RegExp(r'^[a-z]{1,20}$')));
    }
  });
}
