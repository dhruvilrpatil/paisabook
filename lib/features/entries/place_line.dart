import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/action_state.dart';
import '../../app/failure_text.dart';
import '../../app/place_finder.dart';
import '../../app/providers.dart';
import '../../data/local/account_namespace.dart';
import '../../domain/book.dart';
import '../../domain/failures.dart';
import '../../domain/place.dart';
import '../../domain/reducer.dart';
import '../../ui/squish_switch.dart';
import '../../ui/theme.dart';
import '../../ui/toast.dart';
import 'entry_labels.dart';

/// Opens an address outside of the app. Returns whether that worked.
final linkOpenerProvider = Provider<Future<bool> Function(Uri link)>(
  (_) =>
      (link) => launchUrl(link, mode: LaunchMode.externalApplication),
);

/// Shows [place] in Google Maps, or says that this did not work.
Future<void> openInGoogleMaps(
  BuildContext context,
  WidgetRef ref,
  Place place,
) async {
  final open = ref.read(linkOpenerProvider);
  final opened = await open(place.inGoogleMaps).catchError((_) => false);
  if (!opened && context.mounted) {
    ToastHost.show(context, 'Google Maps could not be opened.');
  }
}

/// Says whether a new entry gets its place, and how exact that is. Leads to the choice.
class PlaceChip extends ConsumerWidget {
  const PlaceChip({
    super.key,
    required this.account,
    required this.book,
    required this.enabled,
    this.isShort = false,
  });

  final AccountNamespace account;
  final Book book;
  final bool enabled;
  final bool isShort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = PaisaColors.of(context);
    final found = ref.watch(placeFinderProvider);
    final (icon, words, ink) = switch ((found.place, found.problem)) {
      _ when !book.withPlace => (
        Icons.location_off_outlined,
        'No place',
        colors.muted,
      ),
      (final place?, _) => (
        Icons.location_on,
        '${isShort ? '' : 'Place '}±${metresText(place.accuracyM)}',
        colors.brand,
      ),
      (_, PlaceProblem.denied) => (
        Icons.location_disabled,
        'Place blocked',
        colors.attention,
      ),
      (_, PlaceProblem.off) => (
        Icons.location_disabled,
        'Location is off',
        colors.attention,
      ),
      (_, PlaceProblem.unavailable) => (
        Icons.location_searching,
        'No place found',
        colors.waiting,
      ),
      _ => (Icons.location_searching, 'Finding place…', colors.muted),
    };
    void choose() => unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => _PlaceDialog(account, book),
      ),
    );
    return Semantics(
      button: true,
      label: words.startsWith('±') ? 'Place $words' : words,
      hint: 'Shows what is saved',
      excludeSemantics: true,
      onTap: enabled ? choose : null,
      child: InkWell(
        key: const Key('place'),
        onTap: enabled ? choose : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: ink),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    words,
                    style: Theme.of(context).textTheme.bodyMedium!
                        .copyWith(color: ink, fontFeatures: figures),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceDialog extends ConsumerStatefulWidget {
  const _PlaceDialog(this.account, this.book);

  final AccountNamespace account;
  final Book book;

  @override
  ConsumerState<_PlaceDialog> createState() => _PlaceDialogState();
}

class _PlaceDialogState extends ConsumerState<_PlaceDialog> {
  late bool _isOn = widget.book.withPlace;

  Future<void> _set(bool value) async {
    setState(() => _isOn = value);
    final directory = await ref.read(
      bookDirectoryProvider(widget.account).future,
    );
    await directory.setWithPlace(widget.book.id, value: value);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final found = ref.watch(placeFinderProvider);
    return AlertDialog(
      title: const Text('Place of an entry'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(switch ((found.place, found.problem)) {
              _ when !_isOn =>
                'New entries that you make in this book get no place.',
              (final place?, _) =>
                'Found: ${place.coordinates}, within '
                    '${metresText(place.accuracyM)}.',
              (_, final problem?) => failureText(PlaceFailure(problem)),
              _ => 'Looking for the exact place…',
            }),
            const SizedBox(height: 12),
            SquishSwitch(
              label: 'Add the place where I am to new entries',
              value: _isOn,
              onChanged: _set,
            ),
            const SizedBox(height: 12),
            Text(
              '${book.kind == BookKind.group ? 'Everyone in this book can see it. ' : ''}'
              'A saved place stays in the history of its entry.',
              style: text.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }

  Book get book => widget.book;
}

/// Where an entry was made, with a button that shows it on a map.
class PlaceOfEntry extends ConsumerWidget {
  const PlaceOfEntry(this.place, {super.key});

  final Place place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Place', style: text.bodySmall),
                Text(place.coordinates, style: text.bodyLarge),
                Text(
                  'Within ${metresText(place.accuracyM)}',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => openInGoogleMaps(context, ref, place),
            icon: const Icon(Icons.map_outlined),
            label: const Text('Open in Google Maps'),
          ),
        ],
      ),
    );
  }
}

/// Stands where the place of an entry would be. Whoever made the entry can still add the
/// place where they are.
class NoPlaceOfEntry extends ConsumerWidget {
  const NoPlaceOfEntry(this.account, this.book, this.entry, {super.key});

  final AccountNamespace account;
  final Book book;
  final EntryState entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = PaisaColors.of(context);
    final text = Theme.of(context).textTheme;
    final found = ref.watch(placeFinderProvider);
    final canAdd =
        ref.watch(placeDeviceProvider) != null &&
        entry.createdBy == account.uid &&
        !entry.isDeleted &&
        !book.archived &&
        book.role != MemberRole.viewer;
    Future<void> add() async {
      if (!await confirm(
        context,
        title: 'Add the place where you are?',
        message:
            '${book.kind == BookKind.group ? 'Everyone in this book can see it. ' : ''}'
            'It stays in the history of the entry.',
        action: 'Add',
      )) {
        return;
      }
      ref
          .read(placeFinderProvider.notifier)
          .findFor(account, book.id, entry.entryId);
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Place', style: text.bodySmall),
                Text(
                  'Not saved',
                  style: text.bodyLarge!.copyWith(color: colors.muted),
                ),
              ],
            ),
          ),
          if (canAdd) ...[
            if (found.problem case final problem? when !found.isLooking) ...[
              const SizedBox(height: 4),
              Text(
                failureText(PlaceFailure(problem)),
                style: text.bodySmall!.copyWith(color: colors.attention),
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: found.isLooking ? null : add,
              icon: const Icon(Icons.add_location_alt_outlined),
              label: Text(
                found.isLooking ? 'Finding place…' : 'Add the place where I am',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
