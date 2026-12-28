import 'dart:io';

import 'package:flutter/services.dart';

/// The letters people see. Without this, every letter in a test is as wide as it is high,
/// which is about twice as wide as in a real font.
Future<void> loadRealFont() async {
  final fonts =
      '${Platform.environment['FLUTTER_ROOT'] ?? 'C:/dev/flutter'}'
      '/bin/cache/artifacts/material_fonts';
  Future<ByteData> font(String name) async =>
      ByteData.sublistView(await File('$fonts/$name').readAsBytes());
  final roboto = FontLoader('Roboto');
  for (final weight in ['regular', 'medium', 'bold']) {
    roboto.addFont(font('roboto-$weight.ttf'));
  }
  await roboto.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(font('materialicons-regular.otf'))).load();
}
