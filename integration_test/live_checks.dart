import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/app/place_finder.dart' show placeOf;
import 'package:paisabook/bootstrap/app_environment.dart';
import 'package:paisabook/bootstrap/firebase_bootstrap.dart';
import 'package:paisabook/bootstrap/test_people.dart';
import 'package:paisabook/data/local/account_namespace.dart';
import 'package:paisabook/data/local/app_database.dart';
import 'package:paisabook/data/local/ledger_store.dart';
import 'package:paisabook/data/local/platform_opener.dart';
import 'package:paisabook/data/photo/small_photo.dart';
import 'package:paisabook/data/repositories/book_directory.dart';
import 'package:paisabook/data/repositories/erasure_repository.dart';
import 'package:paisabook/data/repositories/invite_repository.dart';
import 'package:paisabook/data/repositories/ledger_repository.dart';
import 'package:paisabook/data/repositories/people_repository.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/data/repositories/settings_repository.dart';
import 'package:paisabook/domain/book.dart';
import 'package:paisabook/domain/book_picture.dart';
import 'package:paisabook/domain/book_settings.dart';
import 'package:paisabook/domain/category.dart';
import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/domain/invite.dart';
import 'package:paisabook/domain/money.dart';
import 'package:paisabook/domain/pending_change.dart';
import 'package:paisabook/domain/person.dart';
import 'package:paisabook/domain/place.dart';
import 'package:paisabook/domain/sync_status.dart';
import 'package:paisabook/sync/book_feed.dart';
import 'package:paisabook/sync/event_source.dart';
import 'package:paisabook/sync/outbox_worker.dart';
import 'package:paisabook/sync/settings_sync.dart';

/// Runs the app's real repositories, as several users at once, against the
/// local emulators. Run with `flutter run -t integration_test/live_checks.dart`.
/// Results are shown on screen and printed.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final log = ValueNotifier<List<String>>([]);
  runApp(
    MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder(
          valueListenable: log,
          builder: (_, lines, _) => ListView(
            padding: const EdgeInsets.all(12),
            children: [for (final line in lines.reversed) Text(line)],
          ),
        ),
      ),
    ),
  );
  unawaited(
    runLiveChecks((line) {
      debugPrint(line);
      log.value = [...log.value, line];
    }),
  );
}

/// Returns how many checks failed. Each result is passed to [print] as well.
Future<int> runLiveChecks(void Function(String line) print) =>
    _Checks(print).run();

class _User {
  _User(this.name, this.app, this.auth, this.db)
    : sessions = FirebaseSessionRepository(auth);

  final String name;
  final FirebaseApp app;
  final FirebaseAuth auth;
  final FirebaseFirestore db;
  final FirebaseSessionRepository sessions;

  String get uid => auth.currentUser!.uid;
  bool _online = true;

  /// Turns this user's connection off or on. Only a real change is passed on:
  /// turning the library's network on twice leaves a connection open each time,
  /// and a browser allows only six.
  Future<void> connect({required bool on}) async {
    if (on == _online) return;
    _online = on;
    await (on ? db.enableNetwork() : db.disableNetwork());
  }

  LedgerRepository get ledgers => FirestoreLedgerRepository(db, uid);
  InviteRepository get invites => FirestoreInviteRepository(db, uid);
  PeopleRepository get people => FirestorePeopleRepository(db, uid);
  SettingsRepository get settings => FirestoreSettingsRepository(db, uid);
  BookSource get source => FirestoreBookSource(db, uid);
}

class _Checks {
  _Checks(this._print);

  final void Function(String) _print;
  final AppConfig _config = AppConfig.fromBuild();
  final String _run = '${DateTime.now().millisecondsSinceEpoch}';
  // Local, throwaway accounts only.
  final String _password = newRandomId();
  int _passed = 0;
  int _failed = 0;
  List<_Phone> _phones = const [];

  Future<void> check(
    String name,
    Future<void> Function() action, {
    Duration limit = const Duration(seconds: 40),
  }) async {
    try {
      await action().timeout(limit);
      _passed++;
      _print('ok   $name');
    } on Object catch (error) {
      _failed++;
      _print('FAIL $name: $error');
      for (final phone in _phones) {
        _print('state ${await phone.describe()}');
      }
    }
  }

  void expect(Object? actual, Object? expected) {
    if (actual != expected) throw StateError('got $actual, not $expected');
  }

  Future<void> fails(Future<Object?> Function() action, Object problem) async {
    try {
      await action();
    } on RemoteFailure catch (failure) {
      return expect(failure.problem, problem);
    } on AuthFailure catch (failure) {
      return expect(failure.problem, problem);
    }
    throw StateError('should have failed with $problem');
  }

  Future<_User> _connect(String name, {int? firestorePort}) async {
    final app = await Firebase.initializeApp(
      name: '$name$_run',
      options: _config.firebaseOptions,
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    final db = FirebaseFirestore.instanceFor(app: app)
      ..settings = const Settings(persistenceEnabled: false);
    final a = _config.authEmulator!;
    final f = _config.firestoreEmulator!;
    // A browser opens at most six connections per host name, and every user
    // here needs two of their own. Names under .localhost never leave this
    // computer.
    final host = kIsWeb ? '${name.toLowerCase()}.localhost' : f.host;
    await auth.useAuthEmulator(a.host, a.port, automaticHostMapping: false);
    db.useFirestoreEmulator(
      host,
      firestorePort ?? f.port,
      automaticHostMapping: false,
    );
    return _User(name, app, auth, db);
  }

  String _email(String name) => '$name-$_run@example.test';

  Future<void> _openEmailLink(String name, String type) async {
    final a = _config.authEmulator!;
    final base = 'http://${a.host}:${a.port}/emulator/v1/projects/';
    final response = await http.get(
      Uri.parse('$base$emulatorProjectId/oobCodes'),
    );
    final codes =
        ((jsonDecode(response.body) as Map<String, dynamic>)['oobCodes']
                as List<dynamic>)
            .cast<Map<String, dynamic>>();
    final code = codes.lastWhere(
      (c) => c['email'] == _email(name) && c['requestType'] == type,
    )['oobCode'];
    final other = await _connect('mail$type$name');
    if (type == 'PASSWORD_RESET') {
      await other.auth.confirmPasswordReset(
        code: code as String,
        newPassword: '${_password}2',
      );
    } else {
      await other.auth.applyActionCode(code as String);
    }
  }

  Future<_User> _verified(String name) async {
    final user = await _connect(name);
    await user.sessions.register(_email(name), _password);
    await _openEmailLink(name, 'VERIFY_EMAIL');
    await user.sessions.refreshVerification();
    return user;
  }

  /// Moves a user's last attempt into the past with the emulator's own admin
  /// access, instead of waiting a minute.
  Future<void> _skipCooldown(_User user) async {
    final f = _config.firestoreEmulator!;
    final snapshot = await user.db.doc('inviteAttempts/${user.uid}').get();
    final response = await http.patch(
      Uri.parse(
        'http://${f.host}:${f.port}/v1/projects/$emulatorProjectId/databases/'
        '(default)/documents/inviteAttempts/${user.uid}',
      ),
      headers: {
        'Authorization': 'Bearer owner',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'fields': {
          'code': {'stringValue': snapshot.data()!['code']},
          'at': {
            'timestampValue': DateTime.now()
                .toUtc()
                .subtract(const Duration(seconds: 61))
                .toIso8601String(),
          },
        },
      }),
    );
    expect(response.statusCode, 200);
  }

  Future<int> run() async {
    if (_config.environment != AppEnvironment.emulator) {
      _print('FAIL these checks run against emulators only');
      return 1;
    }
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    try {
      await probeEmulator(_config.authEmulator!);
      await probeEmulator(_config.firestoreEmulator!);
      // Exactly as the app does. In a release build of the website this once left Firestore
      // unusable, which a debug build did not show. So run these checks in both.
      await startFirebase(_config);
      await check('the app starts, and can then read', () async {
        await signInAsTestPerson(
          FirebaseAuth.instance,
          TestPerson('Starter', _email('starter')),
        );
        final uid = FirebaseAuth.instance.currentUser!.uid;
        final books = await FirestoreBookSource(
          FirebaseFirestore.instance,
          uid,
        ).memberships().first.timeout(const Duration(seconds: 10));
        expect(books.length, 0);
        await FirebaseAuth.instance.signOut();
      });
      await _all();
    } on Object catch (error) {
      _failed++;
      _print('FAIL stopped: $error');
    }
    _print('LIVE CHECKS DONE passed=$_passed failed=$_failed');
    return _failed;
  }

  Future<void> _all() async {
    final group = newRandomId();
    final personal = newRandomId();

    // --- Accounts
    final owner = await _connect('owner');
    final seen = <Session>[];
    final watching = owner.sessions.watch().listen(seen.add);
    await check('register: signed in, email sent, not verified', () async {
      expect(await owner.sessions.register(_email('owner'), _password), true);
      expect(owner.auth.currentUser!.emailVerified, false);
    });
    await check('registering the same email again is refused', () async {
      final again = await _connect('again');
      await fails(
        () => again.sessions.register(_email('owner'), _password),
        AuthProblem.cannotRegister,
      );
    });
    await check('unverified: cannot create a book', () async {
      expect(await owner.sessions.refreshVerification(), false);
      await fails(
        () => owner.ledgers.create(
          BookDraft(id: group, name: 'Trip', kind: BookKind.group),
        ),
        RemoteProblem.denied,
      );
    });
    await check('unverified: cannot list books', () async {
      await fails(() => owner.source.memberships().first, RemoteProblem.denied);
    });
    await check('verified: the session changes and access opens', () async {
      await _openEmailLink('owner', 'VERIFY_EMAIL');
      expect(await owner.sessions.refreshVerification(), true);
      await pumpEvents();
      expect(seen.last, VerifiedSession(owner.uid));
      expect((await owner.source.memberships().first).length, 0);
    });
    await check('Google: verified at once, and may create a book', () async {
      final someone = await _connect('google');
      final asha = TestPerson('Asha Patil', _email('google'));
      await signInAsTestPerson(someone.auth, asha);
      expect(
        await someone.sessions.watch().first,
        VerifiedSession(someone.uid),
      );
      final profile = someone.sessions.profile!;
      expect(
        '${profile.usesGoogle} ${profile.email}',
        'true ${_email('google')}',
      );
      final book = newRandomId();
      await someone.ledgers.create(
        BookDraft(id: book, name: 'Mine', kind: BookKind.personal),
      );
      expect((await someone.source.ledger(book).first).name, 'Mine');
      expect(owner.sessions.profile!.usesGoogle, false);
      // The same person is the same account, on another device as well.
      final elsewhere = await _connect('google2');
      await signInAsTestPerson(elsewhere.auth, asha);
      expect(elsewhere.uid, someone.uid);
      final hers = await elsewhere.source.memberships().first;
      expect(hers.map((each) => each.ledgerId).join(), book);
      // Somebody who has a password for this email keeps the account and its books.
      final other = await _connect('google3');
      await signInAsTestPerson(
        other.auth,
        TestPerson('Owner', _email('owner')),
      );
      expect(other.uid, owner.uid);
    });
    await check('wrong password and unknown email look the same', () async {
      final x = await _connect('x');
      await fails(
        () => x.sessions.signIn(_email('owner'), 'wrong password'),
        AuthProblem.invalidCredentials,
      );
      await fails(
        () => x.sessions.signIn(_email('nobody'), 'wrong password'),
        AuthProblem.invalidCredentials,
      );
    });
    await check(
      'password reset: neutral for unknown, works for known',
      () async {
        final guest = await _connect('reset');
        await guest.sessions.register(_email('reset'), _password);
        await guest.sessions.signOut();
        await guest.sessions.sendPasswordReset(_email('nobody'));
        await guest.sessions.sendPasswordReset(_email('reset'));
        await _openEmailLink('reset', 'PASSWORD_RESET');
        await fails(
          () => guest.sessions.signIn(_email('reset'), _password),
          AuthProblem.invalidCredentials,
        );
        await guest.sessions.signIn(_email('reset'), '${_password}2');
      },
    );

    // --- Books
    final draft = BookDraft(id: group, name: ' Trip ', kind: BookKind.group);
    await check('create a group and a personal book', () async {
      await owner.ledgers.create(draft);
      await owner.ledgers.create(
        BookDraft(id: personal, name: 'Mine', kind: BookKind.personal),
      );
      expect((await owner.source.memberships().first).length, 2);
    });
    await check('creating again with a lost answer succeeds once', () async {
      await owner.ledgers.create(draft);
      expect((await owner.source.memberships().first).length, 2);
    });
    final stranger = await _verified('stranger');
    await check('another owner cannot take an ID or see the book', () async {
      await fails(() => stranger.ledgers.create(draft), RemoteProblem.denied);
      for (final id in [group, personal]) {
        await fails(
          () => stranger.source.ledger(id).first,
          RemoteProblem.denied,
        );
        await fails(
          () => stranger.ledgers.watchMembers(id).first,
          RemoteProblem.denied,
        );
        await fails(
          () => stranger.ledgers.rename(id, 'Taken'),
          RemoteProblem.denied,
        );
      }
      expect((await stranger.source.memberships().first).length, 0);
    });
    await check('rename and archive', () async {
      await owner.ledgers.rename(group, 'Goa');
      final ledger = await owner.source.ledger(group).first;
      expect('${ledger.name} ${ledger.archived}', 'Goa false');
      await owner.ledgers.setArchived(personal, archived: true);
      expect((await owner.source.ledger(personal).first).archived, true);
    });

    // --- Invitations
    final guest = await _verified('guest');
    late String first;
    await check('issue: a new code, live for 7 days', () async {
      const none = InviteStatus.none();
      expect((await owner.invites.watch(group).first).exists, false);
      await owner.invites.issue(group, hours: 168, current: none);
      final status = await owner.invites.watch(group).first;
      first = status.code;
      expect(normalizeInviteCode(first), first);
      final left = status.expiresAt!.difference(DateTime.now()).inMinutes;
      expect(left >= 10078 && left <= 10081, true);
    });
    await check('issue: a personal book is refused', () async {
      await _skipCooldown(owner);
      await fails(
        () => owner.invites.issue(
          personal,
          hours: 168,
          current: const InviteStatus.none(),
        ),
        RemoteProblem.denied,
      );
    });
    await check('issue: a second code must wait', () async {
      try {
        await owner.invites.issue(
          group,
          hours: 720,
          current: InviteStatus(code: first),
        );
      } on RemoteFailure catch (failure) {
        expect(failure.problem, RemoteProblem.coolingDown);
        final wait = failure.retryAfter!.inSeconds;
        return expect(wait >= 1 && wait <= 60, true);
      }
      throw StateError('should wait');
    });
    await check('only the owner sees the code', () async {
      await fails(() => guest.invites.watch(group).first, RemoteProblem.denied);
    });
    await check('join: a wrong code is refused and starts the wait', () async {
      await fails(
        () => guest.invites.join('ZZZZ9999'),
        RemoteProblem.invalidCode,
      );
      await fails(() => guest.invites.join(first), RemoteProblem.coolingDown);
    });
    await check('join: a typing mistake never reaches the server', () async {
      await fails(() => guest.invites.join('ABC'), RemoteProblem.invalidCode);
    });

    // The guest's books, kept in sync while the owner changes things.
    final store = await platformDatabaseOpener().open(
      AccountNamespace(projectId: _config.projectId, uid: guest.uid),
    );
    final directory = BookDirectory(store, guest.source);
    final syncErrors = <Object>[];
    final sync = directory.sync().listen((_) {}, onError: syncErrors.add);
    Future<void> guestSees(bool Function(List<Book>) test) =>
        directory.watchBooks().firstWhere(test);

    await check('join: lowercase with spaces works, as a viewer', () async {
      await _skipCooldown(guest);
      final result = await guest.invites.join('  ${first.toLowerCase()} ');
      expect('${result.ledgerId} ${result.alreadyMember}', '$group false');
      await guestSees(
        (b) =>
            b.length == 1 &&
            b.single.name == 'Goa' &&
            b.single.role == MemberRole.viewer,
      );
    });
    await check('join again: opens the same book', () async {
      final result = await guest.invites.join(first);
      expect(result.alreadyMember, true);
    });
    await check('names: members see each other, and changes at once', () async {
      const asha = Person(name: 'asha@example.test');
      const ravi = Person(name: 'रवि 🎉', avatar: Avatar.glasses);
      expect(await guest.people.watchMine().first, null);
      await guest.people.saveMine(ravi);
      expect(await guest.people.watchMine().first, ravi);
      await owner.people.introduce(group, asha);
      final seen = owner.people
          .watchBook(group)
          .firstWhere((book) => book.people[guest.uid] == ravi);
      await guest.people.introduce(group, ravi);
      expect((await seen).people[owner.uid], asha);
      final hers = await guest.people
          .watchBook(group)
          .firstWhere((book) => book.isConfirmed);
      expect(hers.people.length, 2);
      final roster = await guest.ledgers.watchMembers(group).first;
      expect(roster.map((m) => m.role.name).join(','), 'admin,viewer');
      await fails(
        () => stranger.people.watchBook(group).first,
        RemoteProblem.denied,
      );
      await fails(
        () => stranger.people.introduce(group, asha),
        RemoteProblem.denied,
      );
    });
    await check('a viewer cannot rename or promote', () async {
      await fails(
        () => guest.ledgers.rename(group, 'Mine'),
        RemoteProblem.denied,
      );
      await fails(
        () => guest.ledgers.updateMember(
          group,
          owner.uid,
          role: MemberRole.viewer,
          active: false,
        ),
        RemoteProblem.denied,
      );
    });
    await check('promotion and rename reach the member live', () async {
      final members = await owner.ledgers.watchMembers(group).first;
      expect(members.map((m) => m.role.name).join(','), 'admin,viewer');
      await owner.ledgers.updateMember(
        group,
        guest.uid,
        role: MemberRole.editor,
        active: true,
      );
      await owner.ledgers.rename(group, 'Goa 2026');
      await guestSees(
        (b) =>
            b.length == 1 &&
            b.single.role == MemberRole.editor &&
            b.single.name == 'Goa 2026',
      );
    });
    await check('the photo of a book reaches the member live', () async {
      await owner.ledgers.setPicture(group, const ScenePicture(Scene.beach));
      await guestSees(
        (b) => b.single.picture == const ScenePicture(Scene.beach),
      );
      // Made small by the browser itself.
      final file = img.Image(width: 900, height: 600);
      for (final pixel in file) {
        pixel.setRgb(pixel.x % 256, pixel.y % 256, (pixel.x * pixel.y) % 256);
      }
      final photo = PhotoPicture(await smallPhoto(img.encodePng(file)));
      expect(jpegSize(photo.jpeg) == (width: 256, height: 256), true);
      expect(photo.jpeg.length <= maxPhotoBytes, true);
      await owner.ledgers.setPicture(group, photo);
      await guestSees(
        (b) => b.single.picture == photo && b.single.name == 'Goa 2026',
      );
    });
    await check(
      'only the owner changes the photo, and takes it away',
      () async {
        await fails(
          () => guest.ledgers.setPicture(group, const ScenePicture(Scene.city)),
          RemoteProblem.denied,
        );
        await fails(
          () => owner.ledgers.setPicture(
            group,
            PhotoPicture(Uint8List(maxPhotoBytes + 1)),
          ),
          RemoteProblem.denied,
        );
        await owner.ledgers.setPicture(group, null);
        await guestSees((b) => b.single.picture == null);
      },
    );
    await check(
      'suspension hides the book live and blocks rejoining',
      () async {
        await owner.ledgers.updateMember(
          group,
          guest.uid,
          role: MemberRole.editor,
          active: false,
        );
        await guestSees((b) => b.isEmpty);
        await fails(
          () => guest.source.ledger(group).first,
          RemoteProblem.denied,
        );
        await _skipCooldown(guest);
        await fails(() => guest.invites.join(first), RemoteProblem.suspended);
      },
    );
    await check('restoring brings the book back as a viewer', () async {
      await owner.ledgers.updateMember(
        group,
        guest.uid,
        role: MemberRole.viewer,
        active: true,
      );
      await guestSees(
        (b) => b.length == 1 && b.single.role == MemberRole.viewer,
      );
    });
    await check('replacing: the old code stops, an old screen loses', () async {
      await _skipCooldown(owner);
      await owner.invites.issue(
        group,
        hours: 720,
        current: InviteStatus(code: first),
      );
      final second = (await owner.invites.watch(group).first).code;
      expect(second == first, false);
      await fails(
        () => stranger.invites.join(first),
        RemoteProblem.invalidCode,
      );
      await _skipCooldown(owner);
      await fails(
        () => owner.invites.issue(
          group,
          hours: 720,
          current: InviteStatus(code: first),
        ),
        RemoteProblem.conflict,
      );
      expect((await owner.invites.watch(group).first).code, second);
      expect((await guest.source.memberships().first).single.active, true);
    });
    await check('turning a code off, and archiving with one on', () async {
      final second = (await owner.invites.watch(group).first).code;
      await owner.invites.revoke(group);
      await _skipCooldown(stranger);
      await fails(
        () => stranger.invites.join(second),
        RemoteProblem.invalidCode,
      );
      await _skipCooldown(owner);
      await owner.invites.issue(
        group,
        hours: 168,
        current: const InviteStatus.none(),
      );
      final third = (await owner.invites.watch(group).first).code;
      await owner.ledgers.setArchived(group, archived: true);
      expect((await owner.invites.watch(group).first).exists, false);
      await guestSees((b) => b.single.archived);
      await owner.ledgers.setArchived(group, archived: false);
      await _skipCooldown(stranger);
      await fails(
        () => stranger.invites.join(third),
        RemoteProblem.invalidCode,
      );
    });
    await check('unreachable server: a change fails, never queues', () async {
      // Nothing listens on this port.
      final cutOff = await _connect('cutoff', firestorePort: 8485);
      await cutOff.sessions.signIn(_email('owner'), _password);
      await fails(
        () => cutOff.ledgers.rename(group, 'Queued'),
        RemoteProblem.offline,
      );
      expect((await owner.source.ledger(group).first).name, 'Goa 2026');
    });

    await check(
      'the sync never failed',
      () async => expect(syncErrors.length, 0),
    );
    await sync.cancel();
    await store.close();
    await _entries(owner);
    await _erasing();
    await check('signing out ends the session', () async {
      await owner.sessions.signOut();
      await pumpEvents();
      expect(seen.last, const SignedOut());
    });
    await watching.cancel();
  }

  /// Every document there is, with its path. Read with the emulator's own admin access.
  Stream<(String path, String text)> _everything([String parent = '']) async* {
    final f = _config.firestoreEmulator!;
    final root =
        'http://${f.host}:${f.port}/v1/projects/$emulatorProjectId/databases/'
        '(default)/documents';
    const admin = {
      'Authorization': 'Bearer owner',
      'Content-Type': 'application/json',
    };
    Future<Map<String, dynamic>> read(Future<http.Response> request) async {
      final answer = await request;
      expect(answer.statusCode, 200);
      return jsonDecode(answer.body) as Map<String, dynamic>;
    }

    final found = await read(
      http.post(
        Uri.parse('$root$parent:listCollectionIds'),
        headers: admin,
        body: '{}',
      ),
    );
    for (final id in found['collectionIds'] as List<dynamic>? ?? const []) {
      String? page;
      do {
        final some = await read(
          http.get(
            Uri.parse('$root$parent/$id').replace(
              queryParameters: {
                'pageSize': '300',
                // Also what lies below a document that is gone.
                'showMissing': 'true',
                'pageToken': ?page,
              },
            ),
            headers: admin,
          ),
        );
        for (final doc in some['documents'] as List<dynamic>? ?? const []) {
          final each = doc as Map<String, dynamic>;
          final path = (each['name'] as String).split('/documents').last;
          if (each['fields'] case final fields?) {
            yield (path.substring(1), jsonEncode(fields));
          }
          if (id == 'ledgers' || id == 'profiles') yield* _everything(path);
        }
        page = some['nextPageToken'] as String?;
      } while (page != null);
    }
  }

  /// Deletes an account with all that is its own. Then the whole database is searched for
  /// anything that is left of it.
  Future<void> _erasing() async {
    final leaver = await _verified('leaver');
    final friend = await _verified('friend');
    final shared = newRandomId();
    final alone = newRandomId();
    final theirs = newRandomId();
    final store = await platformDatabaseOpener().open(
      AccountNamespace(projectId: _config.projectId, uid: friend.uid),
    );
    final directory = BookDirectory(store, friend.source);
    final errors = <Object>[];
    final sync = directory.sync().listen((_) {}, onError: errors.add);
    Future<void> friendSees(bool Function(List<Book>) test) =>
        directory.watchBooks().firstWhere(test);
    const debit = Money(Direction.debit, 100);

    await check('erasing: books in both directions', () async {
      for (final (user, id, name, kind) in [
        (leaver, shared, 'Shared', BookKind.group),
        (leaver, alone, 'Alone', BookKind.personal),
        (friend, theirs, 'Theirs', BookKind.group),
      ]) {
        await user.ledgers.create(BookDraft(id: id, name: name, kind: kind));
      }
      const none = InviteStatus.none();
      await leaver.invites.issue(shared, hours: 168, current: none);
      final first = await leaver.invites.watch(shared).first;
      await _skipCooldown(leaver);
      await leaver.invites.issue(shared, hours: 720, current: first);
      final code = (await leaver.invites.watch(shared).first).code;
      await friend.invites.join(code);
      await _skipCooldown(friend);
      await friend.invites.issue(theirs, hours: 168, current: none);
      await _skipCooldown(leaver);
      await leaver.invites.join(
        (await friend.invites.watch(theirs).first).code,
      );
      for (final (by, id, uid) in [
        (leaver, shared, friend.uid),
        (friend, theirs, leaver.uid),
      ]) {
        await by.ledgers.updateMember(
          id,
          uid,
          role: MemberRole.editor,
          active: true,
        );
      }
      const me = Person(name: 'Leaver', avatar: Avatar.party);
      await leaver.people.saveMine(me);
      for (final id in [shared, theirs]) {
        await leaver.people.introduce(id, me);
        await friend.people.introduce(id, const Person(name: 'Friend'));
      }
      for (final id in [shared, alone, theirs]) {
        await leaver.settings.save(
          id,
          BookSettings(order: const ['food']).text,
          known: '',
        );
      }
      final mine = FirestoreEventSource(leaver.db);
      final others = FirestoreEventSource(friend.db);
      await Future.wait([
        // More than fit into one transaction.
        for (var i = 0; i < 45; i++)
          mine.send(shared, _create(leaver.uid, debit)),
        for (var i = 0; i < 5; i++)
          others.send(shared, _create(friend.uid, debit)),
        mine.send(alone, _create(leaver.uid, debit)),
        mine.send(theirs, _create(leaver.uid, debit)),
        others.send(theirs, _create(friend.uid, debit)),
      ]);
      await friendSees((books) => books.length == 2);
    });
    await check(
      'erasing: goes book by book, and the others lose them',
      () async {
        final waits = <Duration>[];
        final erasure = FirestoreErasureRepository(
          leaver.db,
          leaver.uid,
          // The code of the friend was entered less than a minute ago.
          wait: (time) async {
            waits.add(time);
            await _skipCooldown(leaver);
          },
        );
        final steps = await erasure.erase().toList();
        expect(steps.map((step) => step.done).join(','), '0,1,2,3');
        expect(steps.every((step) => step.total == 4), true);
        final names = [for (final step in steps) ?step.book]..sort();
        expect(names.join(','), 'Alone,Shared');
        expect(waits.length, 1);
        expect(
          waits.single.inSeconds >= 5 && waits.single.inSeconds <= 61,
          true,
        );
        await friendSees((books) => books.length == 1);
        expect((await directory.watchBooks().first).single.name, 'Theirs');
        expect(errors.length, 0);
        // The entry stays, so that the sum of the friend stays right.
        final left = await FirestoreEventSource(friend.db)
            .watch(theirs)
            .firstWhere((all) => all.isLive);
        expect(left.confirmed.length, 2);
        final people = await friend.people
            .watchBook(theirs)
            .firstWhere((book) => book.isConfirmed);
        expect(people.people.keys.single, friend.uid);
      },
    );
    await check('erasing: nothing else is left in the database', () async {
      var count = 0;
      final left = <String>[];
      await for (final (path, text) in _everything()) {
        count++;
        if ([
          leaver.uid,
          shared,
          alone,
        ].any((id) => path.contains(id) || text.contains(id))) {
          left.add(path);
        }
      }
      _print('note $count documents were searched');
      if (left.length != 1 ||
          !left.single.startsWith('ledgers/$theirs/events')) {
        throw StateError('left over: $left');
      }
    });
    await check('erasing: again finds nothing more to do', () async {
      final again = FirestoreErasureRepository(leaver.db, leaver.uid);
      expect((await again.erase().toList()).single.total, 1);
    });
    await check('erasing: the account goes after its password', () async {
      final tablet = await _connect('tablet');
      await tablet.sessions.signIn(_email('leaver'), _password);
      await fails(
        () => leaver.sessions.confirmIdentity(password: 'not this one'),
        AuthProblem.wrongPassword,
      );
      expect(await leaver.sessions.confirmIdentity(password: _password), true);
      await leaver.sessions.deleteAccount();
      expect(leaver.auth.currentUser, null);
      await fails(
        () => leaver.sessions.signIn(_email('leaver'), _password),
        AuthProblem.invalidCredentials,
      );
      // Another device of the same person finds out by itself.
      await tablet.sessions.checkAccount();
      expect(tablet.auth.currentUser, null);
    });
    await check(
      'erasing: an account of Google, which can start again',
      () async {
        final someone = await _connect('leaving');
        final ravi = TestPerson('Ravi Shah', _email('leaving'));
        await signInAsTestPerson(someone.auth, ravi);
        final before = someone.uid;
        await someone.sessions.checkAccount();
        expect(someone.uid, before);
        await confirmAsTestPerson(someone.auth);
        await someone.sessions.deleteAccount();
        expect(someone.auth.currentUser, null);
        await signInAsTestPerson(someone.auth, ravi);
        expect(someone.uid == before, false);
        expect((await someone.source.memberships().first).length, 0);
      },
    );
    await sync.cancel();
    await store.close();
  }

  /// The worked example from the plan, with real listeners, real offline
  /// queues and two independent writers.
  Future<void> _entries(_User owner) async {
    final editor = await _verified('editor');
    await _sameAccount('directly');
    if (await _hasSlowInternet) {
      await _sameAccount('over slow internet', port: 8787);
    } else {
      _print('note tool/slow_internet.cjs is not running, so that is left out');
    }
    final viewer = await _verified('viewer');
    for (final ownerFirst in [true, false]) {
      final order = ownerFirst ? 'owner first' : 'editor first';
      final book = newRandomId();
      await check('entries: set up a shared book ($order)', () async {
        await owner.ledgers.create(
          BookDraft(id: book, name: 'Shared', kind: BookKind.group),
        );
        if ((await owner.db.doc('inviteAttempts/${owner.uid}').get()).exists) {
          await _skipCooldown(owner);
        }
        await owner.invites.issue(
          book,
          hours: 720,
          current: const InviteStatus.none(),
        );
        final code = (await owner.invites.watch(book).first).code;
        for (final user in [editor, viewer]) {
          final attempt = user.db.doc('inviteAttempts/${user.uid}');
          if ((await attempt.get()).exists) await _skipCooldown(user);
          await user.invites.join(code);
        }
        await owner.ledgers.updateMember(
          book,
          editor.uid,
          role: MemberRole.editor,
          active: true,
        );
      });

      final a = await _Phone.open(owner, book, _config.projectId, 'admin');
      final b = await _Phone.open(editor, book, _config.projectId, 'editor');
      final c = await _Phone.open(viewer, book, _config.projectId, 'viewer');
      final all = _phones = [a, b, c];

      Future<void> everyoneSees(int paise, int events) async {
        for (final phone in all) {
          await phone.store
              .watchSums(book)
              .firstWhere(
                (s) =>
                    s != null &&
                    s.confirmed.balance == BigInt.from(paise) &&
                    s.provisional == s.confirmed,
              );
          expect((await phone.source.watch(book).first).present.length, events);
          expect(await phone.store.countUnsent(), 0);
        }
      }

      Future<void> round(
        List<EntryEvent> fromA,
        List<EntryEvent> fromB,
        List<_Phone> back,
      ) async {
        await a.user.connect(on: false);
        await b.user.connect(on: false);
        try {
          for (final event in fromA) {
            await a.save(event);
          }
          for (final event in fromB) {
            await b.save(event);
          }
          await pumpEvents();
          for (final phone in back) {
            await phone.user.connect(on: true);
            phone.worker.connectionReturned();
            await phone.sent();
          }
        } finally {
          // One failure must not leave the checks after it offline.
          await a.user.connect(on: true);
          await b.user.connect(on: true);
        }
      }

      final uids = (a.user.uid, b.user.uid);
      final credit = _create(uids.$1, const Money(Direction.credit, 100000));
      final debit = _create(uids.$1, const Money(Direction.debit, 20000));
      EntryEvent change(String actor, EntryPatch patch, EntryEvent base) =>
          EntryEvent(
            opId: newRandomId(),
            entryId: debit.opId,
            baseId: base.opId,
            kind: patch.isEmpty ? EventKind.delete : EventKind.edit,
            patch: patch,
            createdBy: uids.$1,
            updatedBy: actor,
          );
      EntryPatch amount(int paise) =>
          EntryPatch(money: Money(Direction.debit, paise));

      await check(
        'entries: opening balance ₹800 on three devices ($order)',
        () async {
          await a.save(credit);
          await a.save(debit);
          await everyoneSees(80000, 2);
        },
      );
      final to250 = change(uids.$1, amount(25000), debit);
      await check(
        'entries: offline round 1 gives ₹1,174.50 ($order)',
        () async {
          await round(
            [_create(uids.$1, const Money(Direction.debit, 7550)), to250],
            [
              _create(uids.$2, const Money(Direction.credit, 50000)),
              change(uids.$2, const EntryPatch(note: 'Lunch'), debit),
            ],
            ownerFirst ? [a, b] : [b, a],
          );
          await everyoneSees(117450, 6);
        },
      );
      final to300 = change(uids.$2, amount(30000), to250);
      await check(
        'entries: competing edits, last arrival wins ($order)',
        () async {
          await round([change(uids.$1, amount(26000), to250)], [to300], [a, b]);
          await everyoneSees(112450, 8);
        },
      );
      await check(
        'entries: delete beats an edit, either way ($order)',
        () async {
          await round(
            [change(uids.$1, EntryPatch.empty, to300)],
            [change(uids.$2, amount(40000), to300)],
            ownerFirst ? [a, b] : [b, a],
          );
          await everyoneSees(142450, 10);
          final history = (await c.store.watchEntry(book, debit.opId).first)!;
          expect(history.state.isDeleted, true);
          expect(history.history.length, 7);
        },
      );
      await check(
        'entries: a role lost while offline refuses the change ($order)',
        () async {
          await b.user.connect(on: false);
          final late = _create(uids.$2, const Money(Direction.credit, 999));
          await b.save(late);
          await owner.ledgers.updateMember(
            book,
            editor.uid,
            role: MemberRole.viewer,
            active: true,
          );
          await b.user.connect(on: true);
          await b.store.watchPending().firstWhere(
            (rows) =>
                rows.length == 1 && rows.single.state == OutboxState.rejected,
          );
          final sums = (await b.store.watchSums(book).first)!;
          expect('${sums.provisional.balance}', '142450');
          await b.store.discard(
            (await b.store.watchPending().first).single.sequence,
          );
          await everyoneSees(142450, 10);
        },
      );
      if (ownerFirst) {
        await check(
          'entries: 50 writes by two people reach a viewer',
          () async {
            await owner.ledgers.updateMember(
              book,
              editor.uid,
              role: MemberRole.editor,
              active: true,
            );
            final times = <int>[];
            Future<void> write(_Phone writer) async {
              for (var i = 0; i < 25; i++) {
                final event = _create(
                  writer.user.uid,
                  const Money(Direction.credit, 1),
                );
                final clock = Stopwatch()..start();
                final seen = c.store
                    .watchEntries(book)
                    .firstWhere(
                      (rows) => rows.any((e) => e.entryId == event.opId),
                    );
                await writer.save(event);
                await seen;
                times.add(clock.elapsedMilliseconds);
              }
            }

            await Future.wait([write(a), write(b)]);
            await everyoneSees(142500, 60);
            times.sort();
            _print(
              'note from saving to the viewer seeing it, 50 writes: '
              'half within ${times[24]} ms, 95% within ${times[47]} ms',
            );
            if (times[47] > 3000) throw StateError('slower than 3 s');
          },
          limit: const Duration(minutes: 3),
        );
        await check(
          'entries: 20 entries made offline are sent in one go',
          () async {
            await a.user.connect(on: false);
            for (var i = 0; i < 20; i++) {
              await a.save(_create(uids.$1, const Money(Direction.debit, 1)));
            }
            await pumpEvents();
            expect(await a.store.countUnsent(), 20);
            final clock = Stopwatch()..start();
            await a.user.connect(on: true);
            a.worker.connectionReturned();
            await a.sent();
            _print(
              'note a queue of 20 was sent in ${clock.elapsedMilliseconds} ms',
            );
            await everyoneSees(142480, 80);
          },
          limit: const Duration(minutes: 2),
        );
      }
      await check(
        'entries: everyone sees where one was made, also when that was found '
        'later ($order)',
        () async {
          // The step before made the editor a viewer in one of the two orders.
          await owner.ledgers.updateMember(
            book,
            editor.uid,
            role: MemberRole.editor,
            active: true,
          );
          // Made offline by the editor, with a rough place at first.
          final rough = Place.measured(15.2993264, 74.1239961, 400)!;
          final exact = Place.measured(15.2995001, 74.1240987, 8.2)!;
          final made = _create(
            uids.$2,
            const Money(Direction.debit, 700),
            place: rough,
          );
          await b.user.connect(on: false);
          await b.save(made);
          final entry = (await b.store.watchEntry(book, made.opId).first)!;
          await b.save(placeOf(entry.state, exact, by: uids.$2));
          await pumpEvents();
          await b.user.connect(on: true);
          b.worker.connectionReturned();
          await b.sent();
          for (final phone in all) {
            final seen = await phone.store
                .watchEntry(book, made.opId)
                .firstWhere((e) => e?.state.values.place == exact);
            expect(
              seen!.state.values.place!.coordinates,
              '15.299500, 74.124099',
            );
            expect(seen.history.length, 2);
            final row = (await phone.store.watchEntries(book).first).firstWhere(
              (item) => item.entryId == made.opId,
            );
            expect(row.values.place == exact, true);
            // The others have none.
            final other = await phone.store.watchEntry(book, credit.opId).first;
            expect(other!.state.values.place == null, true);
          }
        },
      );
      await check(
        'entries: every device ends live, with no errors ($order)',
        () async {
          for (final phone in all) {
            for (var i = 0; i < 40 && phone.feed.last != FeedState.live; i++) {
              await pumpEvents();
            }
            expect(phone.feed.last, FeedState.live);
            expect('${phone.errors}', '[]');
            expect(await phone.store.matchesReplay(book), true);
          }
        },
      );
      _phones = const [];
      for (final phone in all) {
        await phone.close();
      }
    }
  }

  static final _line = Uri.parse('http://127.0.0.1:8788/');

  /// Whether `tool/slow_internet.cjs` runs.
  static Future<bool> get _hasSlowInternet async {
    try {
      await http.get(_line).timeout(const Duration(seconds: 2));
      return true;
    } on Object {
      return false;
    }
  }

  /// One person with two devices, such as a phone and the website. What is done on one has
  /// to appear on the other by itself.
  Future<void> _sameAccount(String how, {int? port}) async {
    final slow = port != null;
    final id = slow ? 'slow' : 'fast';
    final person = TestPerson('Asha', _email('same$id'));
    final book = newRandomId();
    late _Phone phone;
    late _Phone website;
    await check('same account $how: the book is on both devices', () async {
      final one = await _connect('phone$id', firestorePort: port);
      final other = await _connect('website$id', firestorePort: port);
      await signInAsTestPerson(one.auth, person);
      await signInAsTestPerson(other.auth, person);
      expect(one.uid, other.uid);
      final listed = other.source.memberships().firstWhere(
        (all) => all.any((each) => each.ledgerId == book),
      );
      await one.ledgers.create(
        BookDraft(id: book, name: 'Home', kind: BookKind.personal),
      );
      await listed;
      phone = await _Phone.open(one, book, _config.projectId, 'admin');
      website = await _Phone.open(other, book, _config.projectId, 'admin');
      _phones = [phone, website];
      for (final device in _phones) {
        await device.store
            .watchReplica(book)
            .firstWhere((replica) => replica.downloaded);
      }
    });

    Future<void> shows(_Phone device, bool Function(List<EntryItem>) what) =>
        device.store.watchEntries(book).firstWhere(what);
    String middle(List<int> times) =>
        'usually ${(times..sort())[times.length ~/ 2]} ms, at most '
        '${times.last} ms';

    final own = <int>[];
    final others = <int>[];
    EntryEvent? last;
    await check('same account $how: entries appear on the other one', () async {
      for (var i = 0; i < 20; i++) {
        final (from, to) = i.isEven ? (phone, website) : (website, phone);
        final made = last = _create(
          from.user.uid,
          const Money(Direction.debit, 100),
        );
        bool has(List<EntryItem> rows) =>
            rows.any((row) => row.entryId == made.opId);
        final clock = Stopwatch()..start();
        final there = shows(to, has).then((_) => clock.elapsedMilliseconds);
        final here = shows(from, has).then((_) => clock.elapsedMilliseconds);
        await from.save(made);
        own.add(await here);
        others.add(await there);
      }
      _print('note same account $how, own screen: ${middle(own)}');
      _print('note same account $how, other device: ${middle(others)}');
      for (final device in _phones) {
        await device.store
            .watchSums(book)
            .firstWhere((s) => s!.confirmed.balance == BigInt.from(-2000));
      }
      if (others.last > 3000) throw StateError('slower than 3 s');
    });
    await check('same account $how: a change and a deletion too', () async {
      final made = last!;
      Future<void> then(EventKind kind, EntryPatch patch, String base) async {
        final event = EntryEvent(
          opId: newRandomId(),
          entryId: made.opId,
          baseId: base,
          kind: kind,
          patch: patch,
          createdBy: made.createdBy,
          updatedBy: phone.user.uid,
        );
        await phone.save(event);
        await shows(
          website,
          (rows) => rows.any(
            (row) =>
                row.entryId == made.opId &&
                (kind == EventKind.delete
                    ? row.deleted
                    : row.values.note == patch.note),
          ),
        );
        if (kind == EventKind.edit) {
          await then(EventKind.delete, EntryPatch.empty, event.opId);
        }
      }

      await then(EventKind.edit, const EntryPatch(note: 'Milk'), made.opId);
      final sums = await website.store
          .watchSums(book)
          .firstWhere((s) => s!.confirmed.balance == BigInt.from(-1900));
      expect(sums!.provisional == sums.confirmed, true);
    });
    await check(
      'same account $how: own categories reach the other one',
      () async {
        final running = [
          for (final device in _phones)
            SettingsSync(
              device.store,
              device.user.settings,
            ).run(book).listen((_) {}, onError: device.errors.add),
        ];
        // Both at the same moment, and by chance with the same colour.
        const petrol = Category('Petrol', tone: 40, limitMinor: 500000);
        const tea = Category('Tea', tone: 40);
        await Future.wait([
          phone.store.saveCategories(book, keep: [petrol]),
          website.store.saveCategories(book, keep: [tea]),
        ]);
        await phone.store.saveCategoryOrder(book, ['tea', 'petrol']);
        final both = [
          for (final device in _phones)
            await device.store
                .watchSettings(book)
                .firstWhere(
                  (s) => s.categories.length == 2 && s.order.length == 2,
                ),
        ];
        expect(both.first, both.last);
        final tones = {
          for (final each in both.first.categories.values) each.tone,
        };
        expect(tones.length, 2);
        expect(both.first.categories['petrol']!.limitMinor, 500000);
        await website.store.saveCategories(book, gone: [tea]);
        await phone.store
            .watchSettings(book)
            .firstWhere((s) => !s.categories.containsKey('tea'));
        for (final each in running) {
          await each.cancel();
        }
      },
    );
    await check('same account $how: a closed book reads only news', () async {
      final newest = (await website.store.newestTime(book))!;
      final news = StreamIterator(website.source.watchSince(book, newest));
      await news.moveNext();
      expect(news.current.length, 1);
      final made = _create(phone.user.uid, const Money(Direction.credit, 100));
      await phone.save(made);
      while (!news.current.any((event) => event.opId == made.opId)) {
        await news.moveNext();
      }
      expect(news.current.length, 2);
      await news.cancel();
      // Takes the entry back, so that the sums below stay as they were.
      await phone.store
          .watchSums(book)
          .firstWhere((s) => s!.confirmed.balance == BigInt.from(-1800));
      await phone.save(
        _create(phone.user.uid, const Money(Direction.debit, 100)),
      );
      await website.store
          .watchSums(book)
          .firstWhere((s) => s!.confirmed.balance == BigInt.from(-1900));
    });
    if (slow) {
      await check(
        'same account $how: nothing is lost when the line is cut',
        () async {
          await http.get(_line.replace(path: 'cut', query: 'ms=6000'));
          final clock = Stopwatch()..start();
          final made = [
            for (final device in [phone, phone, website, phone])
              (
                device,
                _create(device.user.uid, const Money(Direction.debit, 50)),
              ),
          ];
          for (final (device, event) in made) {
            await device.save(event);
          }
          // On its own screen everything is there although the line is dead.
          expect(
            '${(await phone.store.watchSums(book).first)!.provisional.balance}',
            '-2050',
          );
          expect(clock.elapsedMilliseconds < 5000, true);
          for (final device in _phones) {
            await device.store
                .watchSums(book)
                .firstWhere(
                  (s) =>
                      s!.confirmed.balance == BigInt.from(-2100) &&
                      s.provisional == s.confirmed,
                );
          }
          _print(
            'note line cut for 6 s: all 4 entries on both devices '
            '${clock.elapsedMilliseconds - 6000} ms after it came back',
          );
        },
        limit: const Duration(seconds: 90),
      );
    }
    for (final device in _phones) {
      await device.close();
    }
    _phones = const [];
  }

  static EntryEvent _create(String uid, Money money, {Place? place}) =>
      EntryEvent.create(
        opId: newRandomId(),
        actor: uid,
        patch: EntryPatch(
          place: place,
          money: money,
          category: 'Food',
          paymentMode: PaymentMode.upi,
          note: '',
          occurredAtMicros: DateTime.now().microsecondsSinceEpoch,
        ),
      );

  Future<void> pumpEvents() =>
      Future<void>.delayed(const Duration(milliseconds: 500));
}

/// One device: its own store, live feed and worker, as the app wires them.
class _Phone {
  _Phone._(this.user, this.book, this._db, this.source)
    : store = LedgerStore(_db);

  static Future<_Phone> open(
    _User user,
    String book,
    String projectId,
    String role,
  ) async {
    final db = await platformDatabaseOpener().open(
      AccountNamespace(projectId: projectId, uid: user.uid),
    );
    await db
        .into(db.books)
        .insert(
          BooksCompanion.insert(
            ledgerId: book,
            kind: 'group',
            name: 'Shared',
            ownerUid: 'owner',
            role: role,
            active: true,
          ),
        );
    final phone = _Phone._(user, book, db, FirestoreEventSource(user.db));
    phone._listening = BookFeed(
      phone.store,
      phone.source,
    ).run(book).listen(phone.feed.add, onError: phone.errors.add);
    phone.worker.start();
    return phone;
  }

  final _User user;
  final String book;
  final AppDatabase _db;
  final EventSource source;
  final LedgerStore store;
  final feed = <FeedState>[];
  final errors = <Object>[];
  late final StreamSubscription<FeedState> _listening;
  late final worker = OutboxWorker(
    store,
    source,
    renewToken: user.sessions.renewToken,
    onError: errors.add,
  );

  Future<void> save(EntryEvent event) async {
    await store.watchReplica(book).firstWhere((replica) => replica.downloaded);
    await store.save(book, event);
    worker.kick();
  }

  Future<String> describe() async {
    final replica = await store.watchReplica(book).first;
    final sums = await store.watchSums(book).first;
    return '${user.name}: feed=${feed.map((f) => f.name).toList()} '
        'errors=$errors downloaded=${replica.downloaded} '
        'repair=${replica.needsRepair} '
        'balance=${sums?.confirmed.balance}/${sums?.provisional.balance} '
        'outbox=${[for (final c in await store.watchPending().first) '${c.event.kind.name}:${c.state.name}:${c.reason?.name}:${c.attempts}']}';
  }

  Future<void> sent() => store.watchPending().firstWhere((r) => r.isEmpty);

  Future<void> close() async {
    worker.stop();
    await _listening.cancel();
    await _db.close();
  }
}
