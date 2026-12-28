# Tests that need a phone

Milestone 5 cannot pass without these. Tests on a computer or in a browser do not
use a phone's key storage, its disk, or its way of stopping apps. None of them
has been run yet.

## Automatic

Start the Firebase emulators first, as described in
[DEVELOPMENT.md](DEVELOPMENT.md).

| Test | Shows |
|---|---|
| `integration_test/app_smoke_test.dart` | The app starts, refuses signed-out access, and opens its encrypted store with a key from the phone's own key storage |
| `integration_test/live_checks_test.dart` | Two writers and a viewer, offline and back, in both orders |

Android phone emulator:

```powershell
flutter test integration_test/app_smoke_test.dart
flutter test integration_test/live_checks_test.dart
```

Android phone on a USB cable:

```powershell
adb reverse tcp:9099 tcp:9099
adb reverse tcp:8484 tcp:8484
flutter test integration_test/app_smoke_test.dart --dart-define=PAISABOOK_EMULATOR_HOST=127.0.0.1
flutter test integration_test/live_checks_test.dart --dart-define=PAISABOOK_EMULATOR_HOST=127.0.0.1
```

iPhone simulator, on a Mac with Xcode:

```bash
npm ci
flutter pub get --enforce-lockfile
open -a Simulator
npx firebase emulators:exec --only auth,firestore --project demo-paisabook \
  "flutter test integration_test/app_smoke_test.dart && flutter test integration_test/live_checks_test.dart"
```

If sign-in fails there, iOS may be blocking plain HTTP to the Auth emulator. Add
an exception to debug builds only.

`.github/workflows/device-tests.yml` runs both platforms on GitHub when started by
hand.

## By hand: closing the app at a bad moment

Do this on Android and on iPhone, with a real app start each time.

1. Open a downloaded book and turn on airplane mode.
2. Add an entry, edit it twice, then delete it. The balance must not change.
3. Force-close the app. On Android: `adb shell am force-stop app.paisabook.paisabook`
4. Open it again, still in airplane mode. All four changes must be listed as
   waiting, and the balance must be the same.
5. Turn airplane mode off. The book must say “Synced”, and the server must have
   exactly four new events.
6. Repeat, force-closing right after the connection returns.
7. While the phone is offline, change its role to viewer from another account.
   Reconnect. The change must be refused, kept, and left out of the balance.

Also check: the clock set a day back and forward, a phone left offline overnight,
and a full disk.

## By hand: the edges of the screen

1. Open every page on an Android phone, once with gestures and once with three buttons
   (Settings, System, Navigation), in the light and the dark theme. The time and the buttons of
   the phone have to be readable, and nothing of the app may lie under them.
2. Turn the phone on its side and add an entry. Date, account, category and note stand beside
   the keys.

## By hand: photo of a book, and the Aurora

1. On Android, open “Manage book”, then “Change photo” and “Choose from your device”.
   The phone shows its own choice of pictures, without asking for a permission.
2. Take a tall photo from the camera, a HEIC file if the phone makes them, and close the
   choice once without taking anything. Photos must stand upright.
3. Look at the book on a second phone that is signed in to another account.
4. On a cheap phone, leave the book open for ten minutes and look at the battery page of
   Android. Slide over the graph. Nothing may stutter.

## By hand: the place of an entry

1. Install the app afresh and open it. It explains what the location is for, and after
   “Allow location” Android asks. Allow the exact one, “while using the app”. At the next
   start nobody asks again.
2. Outdoors, wait until the panel shows ±20 m or less, save, open the entry and press “Open
   in Google Maps”. The pin has to be where you stand. Repeat at two other places, also
   indoors, and write down what the panel said and how far the pin was off.
3. Type an amount and save within two seconds. The entry is there at once, and “You added the
   place” follows in its history.
4. Save an entry at a bus stop and drive off. The pin stays at the stop.
5. Allow only the rough location, then none, then switch off the location of the phone. The
   panel says each time what is wrong, and the entry is saved without a place.
6. After saving, the sign for the location at the top of the phone goes away within 20
   seconds.

## By hand: signing in with Google

Needs a live Firebase project, see
[decision 9](adr/0009-google-account-and-first-start.md). Sign in with Google, sign out, sign
in with another account, close the page of Google without choosing, and try it offline.

## Timings

The targets are 95% of saves visible within 150 ms and 95% of books open within
500 ms, with 2,000 confirmed and 100 unsent events, on named phones and at least
30 repeats in profile mode. Nothing measures this on a phone yet.
