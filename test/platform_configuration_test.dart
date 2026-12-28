import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();

/// Checks on files that no Dart code reads, so a mistake would go unnoticed.
void main() {
  test('only debug and profile Android builds allow local plain traffic', () {
    final main = read('android/app/src/main/AndroidManifest.xml');
    expect(main, contains('android:usesCleartextTraffic="false"'));
    expect(main, isNot(contains('networkSecurityConfig')));
    expect(Directory('android/app/src/release').existsSync(), isFalse);
    for (final variant in ['debug', 'profile']) {
      expect(
        read('android/app/src/$variant/res/xml/local_emulator_network.xml'),
        contains('<base-config cleartextTrafficPermitted="false"/>'),
      );
    }
  });

  test('Android backup and device transfer are off', () {
    expect(
      read('android/app/src/main/AndroidManifest.xml'),
      allOf(
        contains('android:allowBackup="false"'),
        contains('@xml/backup_rules'),
        contains('@xml/data_extraction_rules'),
      ),
    );
  });

  test('the location is only used while the app is', () {
    for (final variant in ['main', 'debug', 'profile']) {
      final manifest = read('android/app/src/$variant/AndroidManifest.xml');
      expect(manifest, isNot(contains('BACKGROUND_LOCATION')));
      expect(manifest, isNot(contains('FOREGROUND_SERVICE')));
    }
  });

  test('release builds are guarded and not signed with the debug key', () {
    final gradle = read('android/app/build.gradle.kts');
    expect(gradle, contains('dependsOn(checkReleaseEnvironment)'));
    expect(gradle, isNot(contains('getByName("debug")')));
  });

  test('emulators stay on this computer', () {
    final ports = <String, Set<Object?>>{};
    for (final file in ['firebase.json', 'firebase.test.json']) {
      final config = jsonDecode(read(file)) as Map<String, dynamic>;
      final emulators = config['emulators'] as Map<String, dynamic>;
      for (final MapEntry(:key, :value) in emulators.entries) {
        if (key == 'ui') continue;
        final emulator = value as Map<String, dynamic>;
        expect(emulator['host'], '127.0.0.1', reason: '$file $key');
        ports.putIfAbsent(file, () => {}).add(emulator['port']);
      }
      expect(config['firestore'], {
        'rules': 'firestore.rules',
        'indexes': 'firestore.indexes.json',
      });
    }
    // The rules tests erase their database, so it must never be the one the
    // app is using.
    expect(
      ports['firebase.json']!.intersection(ports['firebase.test.json']!),
      isEmpty,
    );
  });

  test('the installed rules are the plan and what was decided since', () {
    String lines(String text) => text.replaceAll('\r\n', '\n').trim();
    final plan = lines(read('Plan.md'));
    final start = plan.indexOf('```rules\n') + '```rules\n'.length;
    var policy = plan.substring(start, plan.indexOf('\n```', start));
    // The owner decided on 25 December 2026 that all members see the photo of a book
    // and the place where an entry was made. Everything else stays as in the plan. See
    // docs/adr/0007 and 0008. On 26 December 2026 the owner asked that members see each
    // other with a name and a picture, and for codes of 30 and 60 days. See 0013. The same
    // day they asked for a button that deletes an account with everything in its books, also
    // for their other members, and for the same data on the phone and the website. See 0014.
    for (final (planned, decided) in [
      (
        r"""
    function validBook(d) {
      return exact(d, ['owner_uid','kind','name','currency','archived',
                       'created_at','updated_at','updated_by'])
""",
        r"""
    // The name of a picture that comes with the app, or a small photo.
    function validPhoto(p) {
      return (p is string && p.matches('^[a-z]{1,20}$'))
        || (p is bytes && p.size() >= 1 && p.size() <= 32768);
    }
    function validBook(d) {
      let fields = ['owner_uid','kind','name','currency','archived',
                    'created_at','updated_at','updated_by'];
      return d.keys().hasAll(fields) && d.keys().hasOnly(fields.concat(['photo']))
        && (!('photo' in d) || validPhoto(d.photo))
""",
      ),
      (
        ".hasOnly(['name','archived','updated_at','updated_by'])",
        ".hasOnly(['name','photo','archived','updated_at','updated_by'])",
      ),
      (
        r"""
    function validPatch(p, full) {
      let fields = ['money','category','payment_mode','note','occurred_at'];
      return p is map && p.keys().hasOnly(fields) && p.keys().size() > 0
        && (!full || p.keys().hasAll(fields))
""",
        r"""
    // Where an entry was made, in millionths of a degree, and within how many metres.
    function validPlace(p) {
      return p is map && exact(p, ['lat_e6','lng_e6','accuracy_m'])
        && p.lat_e6 is int && p.lat_e6 >= -90000000 && p.lat_e6 <= 90000000
        && p.lng_e6 is int && p.lng_e6 >= -180000000 && p.lng_e6 <= 180000000
        && p.accuracy_m is int && p.accuracy_m >= 0 && p.accuracy_m <= 100000;
    }
    function validPatch(p, full) {
      let fields = ['money','category','payment_mode','note','occurred_at'];
      return p is map && p.keys().hasOnly(fields.concat(['place'])) && p.keys().size() > 0
        && (!full || p.keys().hasAll(fields))
        && (!('place' in p) || validPlace(p.place))
""",
      ),
      (
        r"""
    match /inviteHeads/{l} {
""",
        r"""
    // 1 and 24 are from apps before 0.1.2, and still work.
    function lifetime(h) { return h is int && h in [1,24,168,720,1440]; }
    match /inviteHeads/{l} {
""",
      ),
      (
        r"""
        && d.ttl_hours is int
        && ((d.code == '' && d.ttl_hours == 0)
          || (code(d.code) && d.ttl_hours in [1,24,168] && ticket(d.code)
""",
        r"""
        && ((d.code == '' && d.ttl_hours == 0)
          || (code(d.code) && lifetime(d.ttl_hours) && ticket(d.code)
""",
      ),
      (
        r"""
        && d.ttl_hours is int && d.ttl_hours in [1,24,168]
""",
        r"""
        && lifetime(d.ttl_hours)
""",
      ),
      (
        r"""
      allow get, list: if verified() && (resource.data.uid == uid()
        || owner(resource.data.ledger_id));
""",
        r"""
      allow get, list: if verified() && (resource.data.uid == uid()
        || owner(resource.data.ledger_id)
        || canRead(resource.data.ledger_id));
""",
      ),
      (
        r"""
    function validMoney(m) {
""",
        r"""
    // How somebody appears to others: a name, and one of the pictures that come with the app.
    function validPerson(d) {
      return exact(d, ['name','avatar','updated_at','updated_by']) && audit(d)
        && d.name is string && d.name.size() >= 1 && d.name.size() <= 80
        && d.avatar is string && d.avatar.matches('^[a-z]{0,20}$');
    }
    // Private. Only copies of it, in the books somebody is in, are seen by others.
    match /profiles/{u} {
      allow get: if verified() && uid() == u;
      allow create, update: if verified() && uid() == u
        && validPerson(request.resource.data);
    }
    match /ledgers/{l}/people/{u} {
      allow get, list: if verified() && canRead(l);
      allow create, update: if verified() && uid() == u && canRead(l)
        && validPerson(request.resource.data);
    }

    function validMoney(m) {
""",
      ),
      (
        r"""
    // The name of a picture that comes with the app, or a small photo.
""",
        r"""
    // A book of an account that is being deleted. Nobody gets it back, so what is deleted in it
    // never changes the history of a book that somebody still uses.
    function erasing(l) {
      let b = get(book(l)).data;
      return b.owner_uid == uid() && 'erasing' in b;
    }
    // The name of a picture that comes with the app, or a small photo.
""",
      ),
      (
        r"""
d.keys().hasOnly(fields.concat(['photo']))
        && (!('photo' in d) || validPhoto(d.photo))
""",
        r"""
d.keys().hasOnly(fields.concat(['photo','erasing']))
        && (!('photo' in d) || validPhoto(d.photo))
        && (!('erasing' in d) || (d.erasing == true && d.archived == true))
""",
      ),
      (
        r"""
      allow update: if verified() && resource.data.owner_uid == uid()
        && validBook(request.resource.data)
        && request.resource.data.diff(resource.data).affectedKeys()
             .hasOnly(['name','photo','archived','updated_at','updated_by'])
        && (!request.resource.data.archived || !existsAfter(head(l))
            || getAfter(head(l)).data.code == '');
""",
        r"""
      allow update: if verified() && resource.data.owner_uid == uid()
        && !('erasing' in resource.data) && validBook(request.resource.data)
        && request.resource.data.diff(resource.data).affectedKeys()
             .hasOnly(['name','photo','archived','erasing','updated_at','updated_by'])
        && (!request.resource.data.archived || !existsAfter(head(l))
            || getAfter(head(l)).data.code == '');
      // Last of all, together with the own membership and the pointer to the code.
      allow delete: if verified() && resource.data.owner_uid == uid()
        && 'erasing' in resource.data
        && !existsAfter(member(l, uid())) && !existsAfter(head(l));
""",
      ),
      (
        r"""
      allow update: if validAttempt(u, request.resource.data)
        && request.time >= resource.data.at + duration.value(60, 's');
""",
        r"""
      allow update: if validAttempt(u, request.resource.data)
        && request.time >= resource.data.at + duration.value(60, 's');
      // Not before another one would be allowed, so that it never makes guessing faster.
      allow delete: if verified() && uid() == u
        && request.time >= resource.data.at + duration.value(60, 's');
""",
      ),
      (
        r"""
      allow create, update: if verified() && owner(l) && openGroup(l)
        && validHead(l, request.resource.data);
""",
        r"""
      allow create, update: if verified() && owner(l) && openGroup(l)
        && validHead(l, request.resource.data);
      allow delete: if verified() && erasing(l);
""",
      ),
      (
        r"""
        && validInvite(c, request.resource.data);
""",
        r"""
        && validInvite(c, request.resource.data);
      allow list, delete: if verified() && erasing(resource.data.ledger_id);
""",
      ),
      (
        r"""
        && request.resource.data.active is bool && audit(request.resource.data);
""",
        r"""
        && request.resource.data.active is bool && audit(request.resource.data);
      // Anybody may leave. Whoever is suspended may not, because a code would let them back
      // in. When a book is erased all memberships go, and that of its owner with the book.
      allow delete: if verified()
        && ((resource.data.uid == uid() && resource.data.role != 'admin'
             && resource.data.active == true)
          || (erasing(resource.data.ledger_id) && (resource.data.uid != uid()
             || !existsAfter(book(resource.data.ledger_id)))));
""",
      ),
      (
        r"""
      allow create, update: if verified() && uid() == u
        && validPerson(request.resource.data);
    }
""",
        r"""
      allow create, update: if verified() && uid() == u
        && validPerson(request.resource.data);
      allow delete: if verified() && uid() == u;
    }
    // What somebody arranged for themselves in a book: own categories, limits and the order.
    // Private as well, for all devices of the same account.
    match /profiles/{u}/books/{l} {
      allow get, list, delete: if verified() && uid() == u;
      allow create, update: if verified() && uid() == u && canRead(l)
        && exact(request.resource.data, ['settings','updated_at','updated_by'])
        && audit(request.resource.data) && request.resource.data.settings is string
        && request.resource.data.settings.size() <= 100000;
    }
""",
      ),
      (
        r"""
      allow create, update: if verified() && uid() == u && canRead(l)
        && validPerson(request.resource.data);
""",
        r"""
      allow create, update: if verified() && uid() == u && canRead(l)
        && validPerson(request.resource.data);
      allow delete: if verified() && (uid() == u || erasing(l));
""",
      ),
      (
        r"""
      allow create: if verified() && canWrite(l) && validEvent(l, e, request.resource.data);
    }
    // No other access is granted. In particular, no client hard deletes.
""",
        r"""
      allow create: if verified() && canWrite(l) && validEvent(l, e, request.resource.data);
      allow delete: if verified() && erasing(l);
    }
    // No other access is granted. In particular, nothing in a book that is in use can be
    // deleted for good.
""",
      ),
    ]) {
      final before = lines(planned);
      expect(before.allMatches(policy), hasLength(1));
      policy = policy.replaceFirst(before, lines(decided));
    }
    expect(lines(read('firestore.rules')), lines(policy));
  });

  test('the website is equally safe wherever it is hosted', () {
    Map<String, String> headers(Object? of) => {
      for (final each in (of! as Map<String, dynamic>)['headers'] as List)
        (each as Map<String, dynamic>)['key'] as String:
            each['value'] as String,
    };
    Object? json(String path) => jsonDecode(read(path));
    final hosting =
        (json('firebase.json')! as Map<String, dynamic>)['hosting']
            as Map<String, dynamic>;
    final vercel = json('web/vercel.json')! as Map<String, dynamic>;
    final everywhere = (vercel['headers'] as List).single as Map;
    expect(everywhere['source'], '/(.*)');
    // Only static files, so nothing may be guessed or built there.
    expect(
      vercel.containsKey('framework') && vercel['framework'] == null,
      isTrue,
    );
    final (one, other) = (
      headers((hosting['headers'] as List).single),
      headers(everywhere),
    );
    // Both let a browser ask each time, in the words of their host.
    expect(one.remove('Cache-Control'), 'no-cache');
    expect(other.remove('Cache-Control'), contains('must-revalidate'));
    expect(other, one);
    expect(other['X-Frame-Options'], 'DENY');
    // The window of Google has to be able to answer.
    expect(other.keys, isNot(contains('Cross-Origin-Opener-Policy')));
  });

  test('no live Firebase configuration is stored in the project', () {
    for (final path in [
      '.firebaserc',
      'lib/firebase_options.dart',
      'android/app/google-services.json',
      'ios/Runner/GoogleService-Info.plist',
    ]) {
      expect(File(path).existsSync(), isFalse, reason: path);
    }
  });

  test('the web SQLite file is the one released with the sqlite3 package', () {
    // When sqlite3 changes, replace web/sqlite3.wasm and this checksum together.
    expect(read('pubspec.yaml'), contains('  sqlite3: 3.9.3\n'));
    expect(
      sha256.convert(File('web/sqlite3.wasm').readAsBytesSync()).toString(),
      'e7451780e78c56ff864fe9317a0fbcd6aeb2e8de3beba7f5efd963202f7ec3d9',
    );
  });
}
