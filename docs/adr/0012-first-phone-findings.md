# 12. What the first phone showed

Status: accepted, 26 December 2026. Asked for by the owner after trying the release APK.

## Google on Android
- `signInWithProvider` opened a page in the browser. After the account was chosen, that page
  said “missing initial state” and never came back to the app. Our activity has an empty
  `taskAffinity`, which others have reported as a cause; it stays, because it protects against
  other apps putting themselves in front.
- Android now shows its own list of accounts through Credential Manager. The app is never left.
  Packages: `google_sign_in_android` and `google_sign_in_platform_interface`, used directly, so
  that the website does not load a script of Google at its start.
- It needs `PAISABOOK_GOOGLE_CLIENT_ID`, which `tool/phone_build.ps1` reads from
  `google-services.json`, and the SHA-1 of the signing key in the project. Without the ID the
  old way is used. iOS and the website did not change.

## The email to verify an address
- The app ignored it when that email could not be sent, and still said that it was. Now it says
  which of the two happened, names the address, and checks by itself when somebody comes back.
- Whether the email arrives is up to the sender, `noreply@<project>.firebaseapp.com`.
  [SHARING.md](../SHARING.md) says what to do.

## The cover
- Letters without a style are drawn in red with yellow lines, and the cover had none. It is now
  the same picture as the start screen: the logo, on the night.
- The logo is the owner's picture. `tool/make_icons.py` makes every icon from it: Android (also
  the themed one), iPhone, the website and `assets/brand/logo.png` in the app.
- It only appears when somebody is signed in. It also comes for a question of the phone, such as
  the one for the location: an app that is out of sight cannot draw it any more.

## Entries, categories, calendar
- Holding never deletes. “Delete entry” and the swipe both ask first.
- Holding a category moves it up or down, with all inside it. The menu is behind ⋮. The order
  is kept for each book in `books.category_order` on this device (version 4 of the database).
  Since decision 14 it is the same on all devices of the account. A category that is added later
  comes last.
- A day in the calendar keeps the calendar open, also above the accounts.

## The page of an account
- Cash, UPI and so on open a page of their own: entries from old to new, the total, and keys.
- “Transfer” from the picture is missing on purpose. Entries are income or expense. Two of them
  would make a transfer count as income and as expense. A real one needs a new kind of entry in
  the Rules and on the server, which the owner has to decide.
