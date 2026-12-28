import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'app_environment.dart';

/// Browsers cannot open a TCP connection, so make one request. `no-cors` hides
/// the answer but still fails when nothing is listening.
Future<void> probeEmulator(EmulatorEndpoint endpoint) async {
  try {
    await web.window
        .fetch(
          'http://${endpoint.host}:${endpoint.port}/'.toJS,
          web.RequestInit(mode: 'no-cors', cache: 'no-store'),
        )
        .toDart
        .timeout(const Duration(seconds: 3));
  } on Object {
    throw const EmulatorUnavailableException();
  }
}

/// Reads one of an emulator's own pages.
Future<String> readFromEmulator(EmulatorEndpoint endpoint, String path) async {
  final response = await web.window
      .fetch('http://${endpoint.host}:${endpoint.port}$path'.toJS)
      .toDart;
  return (await response.text().toDart).toDart;
}
