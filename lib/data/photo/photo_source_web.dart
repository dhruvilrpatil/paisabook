import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../../domain/failures.dart';

bool get canChoosePhoto => true;

/// Shows the pictures of this device. Null when nobody chose one.
Future<Uint8List?> choosePhoto() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/*';
  input.style.display = 'none';
  // Some browsers only open the choice for a field that is on the page.
  web.document.body!.append(input);
  final closed = Completer<web.File?>();
  void close(web.Event _) {
    if (!closed.isCompleted) closed.complete(input.files?.item(0));
  }

  input
    ..addEventListener('change', close.toJS)
    ..addEventListener('cancel', close.toJS)
    ..click();
  try {
    final file = await closed.future;
    if (file == null) return null;
    return (await file.arrayBuffer().toDart).toDart.asUint8List();
  } on Object {
    throw const PhotoFailure(PhotoProblem.unreadable);
  } finally {
    input.remove();
  }
}
