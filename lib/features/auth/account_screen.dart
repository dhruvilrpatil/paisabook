import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account_shell.dart';
import '../../app/action_state.dart';
import '../../app/failure_text.dart';
import '../../app/place_finder.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../data/local/account_namespace.dart';
import '../../data/place/place_device.dart';
import '../../domain/book.dart';
import '../../domain/failures.dart';
import '../../domain/person.dart';
import '../../ui/head.dart';
import '../../ui/theme.dart';
import '../../ui/toast.dart';
import '../members/person_picture.dart';
import 'profile_sheet.dart';
import 'sign_out.dart';

/// Who is signed in, and what belongs to this person rather than to a book.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      AccountGate(builder: (_, account) => _Account(account));
}

class _Account extends ConsumerWidget {
  const _Account(this.account);

  final AccountNamespace account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final profile = ref.watch(profileProvider);
    final books = ref.watch(booksProvider(account)).value ?? const <Book>[];
    final unsent =
        (ref.watch(pendingProvider(account)).value ?? const []).length;
    final known = ref.watch(meProvider(account));
    // Without an answer of the server it is not known whether they chose another one. They can
    // still change it.
    final me =
        known ??
        defaultPerson(profile) ??
        Person(name: 'Member ${shortMemberId(account.uid)}');
    final own = books.where((book) => book.isOwner).length;
    return SheetPage(
      title: 'Your account',
      body: FormPage(
        children: [
          Row(
            children: [
              _Picture(
                account.uid,
                me.avatar,
                onTap: () => _change(context, me),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (me.name != profile?.email)
                      Text(me.name, style: text.titleLarge),
                    if (profile?.email case final email?)
                      Text(
                        email,
                        style: me.name == email
                            ? text.titleMedium
                            : text.bodyMedium,
                      ),
                    const SizedBox(height: 2),
                    Text(
                      profile?.usesGoogle ?? false
                          ? 'Signed in with Google'
                          : 'Signed in with email and password',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => _change(context, me),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Change username and picture'),
          ),
          const SizedBox(height: 24),
          PaisaCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                _line(
                  Icons.library_books_outlined,
                  'Books',
                  '${books.length} on this device, $own of them yours',
                  () => context.go(Routes.books),
                ),
                _line(
                  Icons.schedule,
                  'Unsent changes',
                  unsent == 0 ? 'Everything is sent' : '$unsent waiting',
                  () => context.push(Routes.unsent),
                ),
                if (ref.watch(placeDeviceProvider) case final device?)
                  _PlaceLine(device),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('In shared books'),
                  subtitle: Text(
                    known == null
                        ? 'Connect to see your username.'
                        : 'Others see you as “${me.name}”.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => askToSignOut(context, ref, account),
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: PaisaColors.of(context).attention,
            ),
            onPressed: () => context.push(Routes.erase),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Delete account and erase data'),
          ),
        ],
      ),
    );
  }

  Future<void> _change(BuildContext context, Person me) async {
    if (await showProfileSheet(context, account, me) && context.mounted) {
      ToastHost.show(context, 'Saved. Your shared books show it too.');
    }
  }

  static Widget _line(
    IconData icon,
    String title,
    String value,
    VoidCallback onTap,
  ) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(value),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

/// The own picture, which can be pressed to change it. The button below says so in words.
class _Picture extends StatelessWidget {
  const _Picture(this.uid, this.avatar, {required this.onTap});

  final String uid;
  final Avatar? avatar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return GestureDetector(
      excludeFromSemantics: true,
      onTap: onTap,
      child: Stack(
        children: [
          PersonPicture(uid, avatar, size: 76),
          Positioned(
            right: 0,
            bottom: 0,
            child: CircleAvatar(
              radius: 13,
              backgroundColor: colors.brand,
              child: Icon(Icons.edit, size: 15, color: colors.card),
            ),
          ),
        ],
      ),
    );
  }
}

/// Whether new entries can get their place on this device.
class _PlaceLine extends StatefulWidget {
  const _PlaceLine(this.device);

  final PlaceDevice device;

  @override
  State<_PlaceLine> createState() => _PlaceLineState();
}

class _PlaceLineState extends State<_PlaceLine> with WidgetsBindingObserver {
  PlacePermission? _permission;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_look());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Somebody may come back from the settings of the device.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_look());
  }

  Future<void> _look([Future<PlacePermission> Function()? ask]) async {
    try {
      final permission = await (ask ?? widget.device.permission)();
      if (mounted) setState(() => _permission = permission);
    } on Object {
      return;
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    leading: const Icon(Icons.location_on_outlined),
    title: const Text('Location'),
    subtitle: Text(switch (_permission) {
      null => 'Looking…',
      PlacePermission.granted => 'Allowed. New entries get their place',
      PlacePermission.notAsked => 'Not allowed yet',
      PlacePermission.denied => failureText(
        const PlaceFailure(PlaceProblem.denied),
      ),
    }),
    trailing: _permission == PlacePermission.notAsked
        ? TextButton(
            onPressed: () => _look(widget.device.ask),
            child: const Text('Allow'),
          )
        : null,
  );
}
