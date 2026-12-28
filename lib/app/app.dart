import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bootstrap/app_environment.dart';
import '../bootstrap/safe_log.dart';
import '../ui/app_cover.dart';
import '../ui/status_mark.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import 'account_shell.dart';
import 'message_screen.dart';
import 'providers.dart';
import 'router.dart';

final _light = paisaTheme(Brightness.light);
final _dark = paisaTheme(Brightness.dark);

/// Starts the app and shows nothing else until startup has succeeded.
class StartupGate extends StatefulWidget {
  const StartupGate({
    super.key,
    required this.start,
    this.log = const SafeLog(),
    this.child = const PaisaBookApp(),
  });

  final Future<AppConfig> Function() start;
  final SafeLog log;
  final Widget child;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  late Future<AppConfig> _startup = _run();

  Future<AppConfig> _run() async {
    try {
      final config = await widget.start();
      widget.log.record(LogEvent.startupReady);
      return config;
    } on Object catch (error) {
      widget.log.record(LogEvent.startupFailed, error: error);
      rethrow;
    }
  }

  void _retry() => setState(() {
    _startup = _run();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _startup,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return _shell(const AppCover(message: 'Starting…'));
      }
      if (snapshot.hasError) return _shell(_failure(snapshot.error!));
      return ProviderScope(
        // Failures are shown with a “Try again” button, not repeated silently.
        retry: (_, _) => null,
        overrides: [
          appConfigProvider.overrideWithValue(snapshot.requireData),
          safeLogProvider.overrideWithValue(widget.log),
        ],
        child: widget.child,
      );
    },
  );

  Widget _shell(Widget home) => MaterialApp(
    title: 'PaisaBook',
    debugShowCheckedModeBanner: false,
    theme: _light,
    darkTheme: _dark,
    home: home,
  );

  Widget _failure(Object error) => switch (error) {
    // Trying again cannot fix how the app was built.
    ConfigurationException() => const MessageScreen(
      mark: Mark.attention,
      title: 'This build is not set up correctly',
      message:
          'PaisaBook did not connect to anything. Install a correct build.',
    ),
    EmulatorUnavailableException() => MessageScreen(
      mark: Mark.offline,
      title: 'Local test services are not running',
      message:
          'Start the Auth and Firestore emulators, then try again. '
          'PaisaBook did not connect to any live service.',
      actionLabel: 'Try again',
      onAction: _retry,
    ),
    _ => MessageScreen(
      mark: Mark.attention,
      title: 'PaisaBook could not start',
      message: 'Anything saved on this device is kept.',
      actionLabel: 'Try again',
      onAction: _retry,
    ),
  };
}

class PaisaBookApp extends ConsumerWidget {
  const PaisaBookApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'PaisaBook',
    debugShowCheckedModeBanner: false,
    theme: _light,
    darkTheme: _dark,
    routerConfig: ref.watch(routerProvider),
    builder: (_, child) =>
        PrivacyCover(child: ToastHost(child: child ?? const SizedBox())),
  );
}
