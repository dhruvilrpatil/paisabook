import 'dart:js_interop';

import 'package:web/web.dart' as web;

JSFunction? _question;

/// The words of the question are those of the browser.
void askBeforeLeaving({required bool when}) {
  if (when == (_question != null)) return;
  if (when) {
    final question = _question = ((web.Event event) {
      event.preventDefault();
    }).toJS;
    web.window.addEventListener('beforeunload', question);
  } else {
    web.window.removeEventListener('beforeunload', _question);
    _question = null;
  }
}
