import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'live_checks.dart';

/// The live checks on a phone, with its own key storage, disk and network
/// library. Needs a device and both local emulators. See docs/DEVICE_TESTS.md.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('several people use shared books at the same time', (
    tester,
  ) async {
    final failed = await tester.runAsync(() => runLiveChecks(debugPrint));
    expect(failed, 0, reason: 'see the lines that start with FAIL');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
