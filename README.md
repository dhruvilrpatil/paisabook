<div align="center">

# PaisaBook

PaisaBook is an income and expense ledger for keeping personal finances organized
and sharing a book with family or a group. It is built with Flutter for Android,
iOS, and the web.

> **Project status:** This repository contains an actively developed application.
> To explore it locally, use the Firebase emulator demo below. A real Firebase
> project is needed for connected use outside the demo.

</div>

## What you can do

- Keep multiple personal and group books, with income, expenses, notes, and
  categories.
- Invite people to a group book with a time-limited join code, then manage
  owner, editor, and viewer access.
- Record entries offline in a downloaded book and sync changes when connected.
- Review balances, filter entries, and inspect an entry's change history.
- Use the same Firebase-backed books from the mobile app and web app.

## Try the demo

The demo runs against local Firebase emulators. Its sample accounts and data are
for development only; emulator data is discarded when the emulators stop.

### Requirements

- Flutter and Dart versions specified in [`pubspec.yaml`](pubspec.yaml)
- Node.js and npm
- JDK 25 for the Firebase emulators

### Run the web demo

In the first terminal, install the JavaScript dependencies and start the
emulators with sample data:

```shell
npm ci
npm run emulators
```

In a second terminal, fetch Flutter dependencies and run the app:

```shell
flutter pub get --enforce-lockfile
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8090 --no-web-resources-cdn
```

Open the local address printed by Flutter. The emulator demo provides made-up
sign-in identities; use two browser origins, such as `localhost:8090` and
`127.0.0.1:8090`, to try a shared book as two people.

For emulator setup on a phone, rules tests, and more development commands, see
the [development guide](docs/DEVELOPMENT.md).

## Use with a real Firebase project

Production and staging Firebase settings are supplied at build time; credentials
are not included in this repository. Follow the [sharing and Firebase setup
guide](docs/SHARING.md) to configure a project, deploy Firestore rules, build for
a phone, or publish the web app. Never commit signing keys or private
configuration files.

## Technology

- Flutter and Dart
- Firebase Authentication and Cloud Firestore
- Drift with SQLite for local data
- Riverpod for application state
- Firebase Emulator Suite for local development and rules testing

## Repository map

| Path | Contents |
|---|---|
| [`lib/`](lib/) | Application, domain, data, and UI code |
| [`test/`](test/) | Unit and widget tests |
| [`integration_test/`](integration_test/) | Integration and live-check tests |
| [`rules_test/`](rules_test/) | Firestore security rules tests |
| [`docs/`](docs/) | Development, device, sharing, and third-party guides |
| [`drift_schemas/`](drift_schemas/) | Versioned local database schemas |
| [`firestore.rules`](firestore.rules) | Firestore authorization rules |

Useful project references:

- [Software requirements](SRS.md)
- [Development guide](docs/DEVELOPMENT.md)
- [Sharing a book and Firebase setup](docs/SHARING.md)
- [Device tests](docs/DEVICE_TESTS.md)
- [Architecture decisions](docs/adr/)
- [Third-party notices](docs/THIRD_PARTY.md)
- [License](LICENSE)
