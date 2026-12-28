import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:paisabook/data/photo/small_photo.dart';
import 'package:paisabook/domain/book_picture.dart';
import 'package:paisabook/domain/failures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Red on the left or at the top, green in the middle, blue at the end.
  img.Image stripes(int width, int height) {
    final image = img.Image(width: width, height: height);
    final long = max(width, height);
    for (final pixel in image) {
      final at = (width >= height ? pixel.x : pixel.y) * 3 ~/ long;
      pixel.setRgb(at == 0 ? 255 : 0, at == 1 ? 255 : 0, at == 2 ? 255 : 0);
    }
    return image;
  }

  test('any picture becomes a small square', () async {
    for (final file in [
      img.encodePng(stripes(900, 300)),
      img.encodeJpg(stripes(300, 900)),
      img.encodePng(stripes(40, 40)),
      img.encodeGif(stripes(500, 500)),
      img.encodeJpg(stripes(1600, 1200)),
    ]) {
      final small = await smallPhoto(file);
      expect(jpegSize(small), (width: 256, height: 256));
      expect(isSmallPhoto(small), isTrue);
    }
  });

  test('the middle is kept, and more of the top of a tall one', () async {
    img.Pixel at(Uint8List jpeg, int x, int y) =>
        img.decodeJpg(jpeg)!.getPixel(x, y);
    final wide = await smallPhoto(img.encodePng(stripes(900, 300)));
    for (final x in [6, 128, 250]) {
      expect(at(wide, x, 128).g, greaterThan(200), reason: 'green at $x');
    }
    // A square of 300 out of 900 begins at 210, where it is still red.
    final tall = await smallPhoto(img.encodePng(stripes(300, 900)));
    expect(at(tall, 128, 20).r, greaterThan(200));
    expect(at(tall, 128, 200).g, greaterThan(200));
  });

  test('see-through parts become white', () async {
    final clear = img.Image(width: 300, height: 300, numChannels: 4);
    final small = await smallPhoto(img.encodePng(clear));
    final pixel = img.decodeJpg(small)!.getPixel(128, 128);
    expect([pixel.r, pixel.g, pixel.b], everyElement(greaterThan(250)));
  });

  test(
    'even the worst picture fits, and nothing about the place stays',
    () async {
      final random = Random(4);
      final noise = img.Image(width: 700, height: 700);
      for (final pixel in noise) {
        pixel.setRgb(
          random.nextInt(256),
          random.nextInt(256),
          random.nextInt(256),
        );
      }
      noise.exif.gpsIfd['GPSLatitudeRef'] = 'N';
      noise.exif.imageIfd['Make'] = 'SecretCamera';
      final file = img.encodeJpg(noise);
      expect(latin1.decode(file), contains('SecretCamera'));
      final small = await smallPhoto(file);
      expect(small.length, lessThanOrEqualTo(maxPhotoBytes));
      expect(latin1.decode(small), isNot(contains('SecretCamera')));
      expect(latin1.decode(small), isNot(contains('Exif')));
    },
  );

  test('what is no picture is refused', () async {
    final whole = img.encodePng(stripes(60, 60));
    for (final file in [
      Uint8List(0),
      Uint8List.fromList(utf8.encode('%PDF-1.7 not a picture')),
      Uint8List.sublistView(whole, 0, 30),
    ]) {
      await expectLater(
        smallPhoto(file),
        throwsA(
          isA<PhotoFailure>().having(
            (failure) => failure.problem,
            'problem',
            PhotoProblem.unreadable,
          ),
        ),
      );
    }
  });
}
