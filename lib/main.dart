import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'bootstrap/app_environment.dart';
import 'bootstrap/firebase_bootstrap.dart';
import 'bootstrap/safe_log.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const SafeLog().installErrorHandlers();
  runApp(const StartupGate(start: startPaisaBook));
}

Future<AppConfig> startPaisaBook() async {
  final config = AppConfig.fromBuild();
  await startFirebase(config);
  return config;
}
