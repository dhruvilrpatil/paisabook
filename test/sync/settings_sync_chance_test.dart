import 'dart:async';
import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/data/local/app_database.dart';
import 'package:paisabook/data/local/ledger_store.dart';
import 'package:paisabook/data/repositories/settings_repository.dart';
import 'package:paisabook/domain/book_settings.dart';
import 'package:paisabook/domain/category.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/sync/settings_sync.dart';

final book = 'a' * 32;

/// What the account has, for several devices whose lines are slow in their own way.
class _Server {
  _Server(this.chance);

  final Random chance;
  final history = <String>[''];
  final lines = <_Line>[];

  Future<void> pause() =>
      Future<void>.delayed(Duration(milliseconds: 1 + chance.nextInt(400)));

  bool once(int inHowMany) => chance.nextInt(inHowMany) == 0;
}

/// The line between one device and the server, which may be cut.
class _Line implements SettingsRepository {
  _Line(this.server) {
    server.lines.add(this);
  }

  final _Server server;
  final _answers = StreamController<String>.broadcast();
  bool _isCut = false;
  int _seen = 0;

  bool get isCut => _isCut;
  set isCut(bool value) {
    if (_isCut && !value) unawaited(tell());
    _isCut = value;
  }

  /// Never something older than before, but at times it leaves something out.
  Future<void> tell() async {
    await server.pause();
    if (isCut) return;
    final newest = server.history.length - 1;
    _seen = server.once(2) ? newest : min(_seen + 1, newest);
    _answers.add(server.history[_seen]);
    if (_seen < newest) unawaited(tell());
  }

  @override
  Stream<String> watch(String ledgerId) {
    final out = StreamController<String>();
    late final StreamSubscription<String> all;
    out
      ..onListen = () {
        all = _answers.stream.listen(out.add);
        unawaited(tell());
      }
      ..onCancel = () => all.cancel();
    return out.stream;
  }

  @override
  Future<void> save(
    String ledgerId,
    String text, {
    required String known,
  }) async {
    await server.pause();
    if (isCut) throw const RemoteFailure(RemoteProblem.offline);
    final there = server.history.last;
    if (there != text) {
      if (there != known) throw const RemoteFailure(RemoteProblem.conflict);
      server.history.add(text);
      for (final line in server.lines) {
        unawaited(line.tell());
      }
    }
    await server.pause();
    // It arrived, but the answer to it does not.
    if (isCut || server.once(6)) {
      throw const RemoteFailure(RemoteProblem.offline);
    }
  }
}

/// A device on which the app is closed at times, also in the middle of something.
class _Device {
  _Device(_Server server) : line = _Line(server);

  final _Line line;
  final db = AppDatabase(NativeDatabase.memory());
  late final store = LedgerStore(db);
  StreamSubscription<void>? _open;
  bool get isOpen => _open != null;

  Future<void> join() => db
      .into(db.books)
      .insert(
        BooksCompanion.insert(
          ledgerId: book,
          kind: 'group',
          name: 'Trip',
          ownerUid: 'alice',
          role: 'admin',
          active: true,
        ),
      );

  void open() => _open ??= SettingsSync(store, line).run(book).listen((_) {});

  Future<void> close() async {
    final open = _open;
    _open = null;
    await open?.cancel();
  }
}

/// Two devices of an account do all sorts of things. Says what went wrong, if anything did.
Future<String?> _walk(int seed) async {
  final chance = Random(seed);
  final server = _Server(chance);
  final devices = [_Device(server), _Device(server)];
  final wanted = <String, int>{};
  var order = const <String>[];
  for (final each in devices) {
    await each.join();
    each.open();
  }
  Future<String?> undone() async {
    for (final (i, each) in devices.indexed) {
      final shown = (await each.store.watchSettings(book).first).categories;
      for (final name in [for (var n = 0; n < 3; n++) '${'ab'[i]}$n']) {
        if (shown[name]?.limitMinor != wanted[name]) {
          return '$seed: $name is ${shown[name]?.limitMinor} on its own device,'
              ' not ${wanted[name]}';
        }
      }
    }
    return null;
  }

  for (var step = 0; step < 24; step++) {
    await server.pause();
    // Not even for a moment does a device take back what was changed on it.
    if (await undone() case final problem?) return '$problem at step $step';
    final which = chance.nextInt(2);
    final device = devices[which];
    // Each has its own names, and only the first one arranges. So it is clear what is right.
    final name = '${'ab'[which]}${chance.nextInt(3)}';
    switch (chance.nextInt(10)) {
      case 0:
        device.isOpen ? await device.close() : device.open();
      case 1:
        device.line.isCut = !device.line.isCut;
      case 2:
        order = ['a0', 'b0', 'a1']..shuffle(chance);
        await devices.first.store.saveCategoryOrder(book, order);
      case < 7:
        final limit = wanted[name] = 1 + chance.nextInt(99);
        await device.store.saveCategories(
          book,
          // All the same colour, which no two may keep.
          keep: [Category(name, tone: 40, limitMinor: limit)],
        );
      default:
        wanted.remove(name);
        await device.store.saveCategories(
          book,
          gone: [Category(name, tone: 40)],
        );
    }
  }
  for (final each in devices) {
    each
      ..line.isCut = false
      ..open();
  }
  // More than the longest that it waits before it tries again.
  await Future<void>.delayed(const Duration(minutes: 20));
  final ends = [
    for (final each in devices) await each.store.watchSettings(book).first,
  ];
  for (final each in devices) {
    await each.close();
    await each.db.close();
  }
  final saves = server.history.length;
  final text = server.history.last;
  final saved = text.isEmpty ? BookSettings.none : BookSettings.tryParse(text)!;
  for (final each in ends) {
    if (each != saved) return '$seed: a device differs\n$text\n${each.text}';
  }
  final categories = saved.categories.values;
  final limits = {for (final each in categories) each.name: each.limitMinor};
  if (limits.length != wanted.length ||
      limits.entries.any((each) => wanted[each.key] != each.value)) {
    return '$seed: something was lost\nis $limits\nnot $wanted';
  }
  if ('${saved.order}' != '$order') {
    return '$seed: the order was lost: ${saved.order}, not $order';
  }
  if ({for (final each in categories) each.tone}.length != limits.length) {
    return '$seed: a colour twice';
  }
  return saves > 80 ? '$seed: $saves saves for 24 changes' : null;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  const from = int.fromEnvironment('FROM');
  const count = int.fromEnvironment('COUNT', defaultValue: 200);

  // The clock of a widget test is a simulated one, so a seed always gives the same.
  testWidgets('whatever happens to the lines, nothing is lost', (tester) async {
    final wrong = <String>[];
    var done = 0;
    for (var seed = from; seed < from + count; seed++) {
      unawaited(
        _walk(seed).then((problem) {
          done++;
          if (problem != null) wrong.add(problem);
        }),
      );
      final before = done;
      for (var i = 0; i < 400 && done == before; i++) {
        await tester.pump(Duration(milliseconds: i < 100 ? 200 : 60000));
        // Ending a subscription needs a moment outside of the simulated time.
        await tester.runAsync(() async {});
      }
    }
    expect(done, count);
    expect(wrong.take(4).join('\n\n'), '', reason: '${wrong.length} of $count');
  });
}
