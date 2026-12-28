import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/failures.dart';

const _device = MethodChannel('paisabook/photo');

/// `MainActivity.kt` answers on Android. The same part for iPhones is still missing,
/// so there only the pictures that come with the app are offered.
bool get canChoosePhoto => defaultTargetPlatform == TargetPlatform.android;

/// Shows the pictures of this device. Null when nobody chose one.
Future<Uint8List?> choosePhoto() async {
  try {
    return await _device.invokeMethod<Uint8List>('choose');
  } on PlatformException catch (error) {
    throw PhotoFailure(
      error.code == 'unavailable'
          ? PhotoProblem.unavailable
          : PhotoProblem.unreadable,
    );
  }
}
