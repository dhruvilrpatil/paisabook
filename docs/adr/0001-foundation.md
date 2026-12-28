# 1. Foundation decisions

Status: accepted for Milestone 1, 22 December 2026.

## Encryption
SQLite3MultipleCiphers (ChaCha20-Poly1305), bundled by the `sqlite3` package. The
older SQLCipher Flutter package has reached end of life. Startup checks that the
cipher exists, because plain SQLite silently ignores a key.

## Keys
One random 256-bit key per account, kept in Android Keystore-backed storage or
the iOS Keychain (this device only). If a database exists and its key does not,
opening fails; the app never makes a new key or deletes the file. The storage
plugin's erase-on-error default is off for the same reason.

## Account isolation
Each account has its own folder and key. The name is a hash of project, database
and user ID. Databases open only for a signed-in user with a verified email, and
close when that changes.

## Durability
Write-ahead logging with `synchronous = FULL`. Upgrades run in one transaction,
so a failed one leaves the old tables, including unsent changes.

## Environments
See [DEVELOPMENT.md](../DEVELOPMENT.md). Emulators must answer before Firebase
starts. Release builds refuse the emulator environment in Dart at startup and in
Gradle at build time, and allow no unencrypted traffic.

## Logging
Logs hold a fixed event name, an error class and numbers. There is no way to log
free text. Default Flutter error printing is replaced, since it prints messages.

## Web preview
Added at the owner's request for trying the app without a phone. The plan covers
Android and iOS only. Browsers have no secure key storage, so the web version
keeps ledger data in memory, turns off the Firestore disk cache and accepts only
the local emulators. It says nothing about encryption or offline behaviour on phones.

## Two Java versions
Firebase CLI 16 needs Java 25. Android builds use Java 21.

## Assumptions to confirm
- App IDs are placeholders: `app.paisabook.paisabook`.
- Minimum versions follow the pinned tools: Android 7.0 (API 24) and iOS 15.
- English only for now.
