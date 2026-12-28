import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/failure_text.dart';
import '../../app/place_finder.dart';
import '../../data/place/place_device.dart';
import '../../domain/failures.dart';
import '../../ui/theme.dart';
import '../../ui/toast.dart';

/// Whether somebody was already asked since the app started.
final _welcomeProvider = NotifierProvider<_Welcome, bool>(_Welcome.new);

class _Welcome extends Notifier<bool> {
  @override
  bool build() => false;

  /// Returns true the first time only.
  bool begin() {
    if (state) return false;
    return state = true;
  }
}

/// Asks for the location at the first start of the app, above whatever page opens first.
/// It says what for, because a device asks without a reason and mostly only once.
class PlaceWelcome extends ConsumerStatefulWidget {
  const PlaceWelcome({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PlaceWelcome> createState() => _PlaceWelcomeState();
}

class _PlaceWelcomeState extends ConsumerState<PlaceWelcome> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_welcome()));
  }

  Future<void> _welcome() async {
    if (!mounted) return;
    final device = ref.read(placeDeviceProvider);
    if (device == null || !ref.read(_welcomeProvider.notifier).begin()) return;
    final PlacePermission permission;
    try {
      if (await device.wasExplained()) return;
      permission = await device.permission();
      await device.rememberExplained();
    } on Object {
      // Recording the first entry asks as well.
      return;
    }
    if (permission == PlacePermission.granted || !mounted) return;
    if (permission == PlacePermission.denied) {
      return showDialog<void>(
        context: context,
        builder: (_) => const _Blocked(),
      );
    }
    final wants =
        await showDialog<bool>(
          context: context,
          builder: (_) => const _Question(),
        ) ??
        false;
    if (!wants || !mounted) return;
    final answer = await device.ask();
    if (!mounted) return;
    switch (answer) {
      case PlacePermission.granted:
        ToastHost.show(context, 'New entries now get their place.');
      case PlacePermission.denied:
        await showDialog<void>(
          context: context,
          builder: (_) => const _Blocked(),
        );
      // Closed without an answer. The first entry asks again.
      case PlacePermission.notAsked:
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Question extends StatelessWidget {
  const _Question();

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: Icon(
      Icons.location_on_outlined,
      size: 34,
      color: PaisaColors.of(context).brand,
    ),
    title: const Text(
      'Save where entries are made?',
      textAlign: TextAlign.center,
    ),
    content: const SingleChildScrollView(
      child: Text(
        'PaisaBook adds the exact place to every new entry, so that you can open '
        'it in Google Maps later. In a shared book everyone sees it.\n\n'
        'It only looks while you record an entry, and each book has a switch to '
        'leave the place out.',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Not now'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Allow location'),
      ),
    ],
  );
}

class _Blocked extends StatelessWidget {
  const _Blocked();

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: Icon(
      Icons.location_disabled,
      size: 34,
      color: PaisaColors.of(context).attention,
    ),
    title: const Text('Your location is blocked', textAlign: TextAlign.center),
    content: SingleChildScrollView(
      child: Text(failureText(const PlaceFailure(PlaceProblem.denied))),
    ),
    actions: [
      FilledButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('OK'),
      ),
    ],
  );
}
