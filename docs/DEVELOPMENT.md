# Development

## Tools

Exact versions are in [PROGRESS.md](../PROGRESS.md). On the first development
computer they are in `C:\dev`.

| Tool | Used for |
|---|---|
| Flutter with its own Dart | app and tests |
| JDK 21 | Android builds |
| JDK 25 | Firebase emulators, which refuse older versions |
| Node | Firebase CLI and rules tests |

## Checks

```powershell
flutter pub get --enforce-lockfile
dart run build_runner build
dart format --output=none --set-exit-if-changed lib test integration_test tool
flutter analyze
flutter test
```

With `JAVA_HOME` set to JDK 25:

```powershell
npm ci
npm run test:rules
```

The rules tests erase their database, so they use their own (`firebase.test.json`).
They can run while you try the app.

`node tool/slow_internet.cjs` stands in for mobile internet. When it runs, the live checks below
also go through it.

With the emulators running, check the app's own code as several users at once.
Open http://localhost:8091 and look for `LIVE CHECKS DONE`:

```powershell
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8091 --no-web-resources-cdn -t integration_test/live_checks.dart
```

Before a release, do the same with a build that behaves like one. The Firebase library differs
between the two: a mistake in the order of its first calls once stopped every finished website from
loading any data, while debug builds worked.

```powershell
flutter build web --profile --no-web-resources-cdn --dart-define=PAISABOOK_ENV=emulator -t integration_test/live_checks.dart --output build/live
python -m http.server 8091 --bind 127.0.0.1 --directory build/live
```

An app that was built with `--profile` forgets after a reload that it belongs to the emulators.
Sign out before you reload it.

Do not run `flutter test` during an Android build. Both rewrite the generated
plugin list, and the build fails.

### See every screen without a device

This draws all screens into `build/screens/`: phones in dark, light, with double-size text
and lying on their side, and a wide window. The time and the bar to go home of the phone are
drawn over them. It checks nothing, it only draws.

```powershell
flutter test tool/screens_test.dart
```

`test/app/edges_test.dart` walks the same way and fails when words or buttons lie under the
bars of a phone.

### Let a robot use the app

It presses, writes and swipes at random, turns the phone and loses the connection. It prints
every error with the steps before it. The number of a walk repeats it exactly.

```powershell
flutter test tool/wander_test.dart --dart-define=FROM=1 --dart-define=TO=8
```

## Run the app

Start the emulators (JDK 25), then run a debug build. Debug builds use the local
emulators unless told otherwise.

```powershell
npx firebase emulators:start --only auth,firestore --project demo-paisabook
flutter run
```

Tests that need a phone are described in [DEVICE_TESTS.md](DEVICE_TESTS.md).

On a physical Android phone, forward the ports and use loopback:

```powershell
adb reverse tcp:9099 tcp:9099
adb reverse tcp:8484 tcp:8484
flutter run --dart-define=PAISABOOK_EMULATOR_HOST=127.0.0.1
```

### In a browser

With the Firebase emulators running:

```powershell
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8090 --no-web-resources-cdn
```

To just try the app, a finished build is much quicker to load, and several people
can use it at once:

```powershell
flutter build web --debug --no-web-resources-cdn
python -m http.server 8090 --bind 127.0.0.1 --directory build/web
```

Then open http://localhost:8090. It uses the emulators and keeps ledger data in memory only.
`tool/web_build.ps1` builds the website for a real project instead
([SHARING.md](SHARING.md)).

“Continue with Google” offers made-up people. To be two of them at once, use
http://localhost:8090 and http://127.0.0.1:8090. Do not use another name for this computer: the
Firebase library connects only these two to the test server again after a reload.

No email is ever sent locally. After creating an account, press “Verify now”.
Accounts and books disappear when the emulators stop.
The made-up people keep their identity, so a browser stays signed in to them after a restart.
Any other account has to be made again.

`npm run emulators` starts the emulators with an account that has three books and some
weeks of entries, so there is something to look at. `npm run demo` adds it to emulators
that are already running. Its email and password are at the top of `tool/demo.cjs`. It signs
in like anyone else, so the Rules check every write.

### Android builds

`JAVA_HOME` is JDK 21, `ANDROID_HOME` is `C:\dev\android-sdk`, and
`GRADLE_USER_HOME` is `C:\dev\gradle` to keep the large cache off drive E.

## Environments

Set with `--dart-define`. There is no fallback between them.

| `PAISABOOK_ENV` | Debug | Profile | Release |
|---|---|---|---|
| not set | emulator | refused | refused |
| `emulator` | yes | yes | refused |
| `staging` | yes | yes | yes |
| `release` | refused | refused | yes |

`tool/phone_build.ps1` builds a `staging` version for real phones from the
`google-services.json` of a Firebase project. [SHARING.md](SHARING.md) explains the setup.

`staging` and `release` also need `PAISABOOK_FIREBASE_PROJECT_ID`,
`PAISABOOK_FIREBASE_API_KEY`, `PAISABOOK_FIREBASE_APP_ID` and
`PAISABOOK_FIREBASE_SENDER_ID`. Neither project exists yet.

## App identity

The final IDs are not decided. Change them in one place each:

- Android: `paisabook.applicationId` in `android/gradle.properties`
- iOS: `ios/Flutter/AppIdentity.xcconfig`, plus the test target in the Xcode project

## Changing the local database

1. Raise `AppDatabase.currentSchemaVersion` and add a step for that version.
2. Never edit a released step.
3. Run `dart run build_runner build`, export the schema with `dart run drift_dev schema dump lib/data/local/app_database.dart drift_schemas/drift_schema_vN.json`, and
   test the upgrade from every released version with rows in the outbox.
