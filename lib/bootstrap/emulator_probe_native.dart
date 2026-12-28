import 'dart:convert';
import 'dart:io';

import 'app_environment.dart';

/// Opens and closes one TCP connection.
Future<void> probeEmulator(EmulatorEndpoint endpoint) async {
  try {
    final socket = await Socket.connect(
      endpoint.host,
      endpoint.port,
      timeout: const Duration(seconds: 3),
    );
    socket.destroy();
  } on SocketException {
    throw const EmulatorUnavailableException();
  }
}

/// Reads one of an emulator's own pages.
Future<String> readFromEmulator(EmulatorEndpoint endpoint, String path) async {
  final client = HttpClient();
  try {
    final request = await client.get(endpoint.host, endpoint.port, path);
    return await utf8.decodeStream(await request.close());
  } finally {
    client.close();
  }
}
