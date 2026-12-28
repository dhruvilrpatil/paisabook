/// Lets a browser ask before a page is closed whose changes would be lost. Phones keep them.
library;

export 'leave_guard_native.dart'
    if (dart.library.js_interop) 'leave_guard_web.dart';
