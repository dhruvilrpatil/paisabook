# 9. Google, your own account, and the first start

Status: accepted, 25 December 2026. Asked for by the owner: Google as the first way to sign
in, a button “Your account” on the page of all books, the question for the location at the
first launch, and the place with its button on the page of an entry.

## Signing in with Google
- “Continue with Google” comes first. “Use email and password” leads to the form there was
  before. **Both stay.** The specification asks for accounts with a verified email and
  password, and existing accounts use them. This goes beyond it, as decided by the owner.
- The Rules did not change. They ask for a verified email, and Google has verified it. So
  the page that asks to verify an email never appears.
- It uses `signInWithPopup` in a browser and `signInWithProvider` on phones, both part of
  `firebase_auth`. No package was added. PaisaBook never sees a password of Google.
- Closing the page of Google is no mistake and shows no message.
- If somebody has an account with the same email, Firebase decides: it joins a verified one,
  and otherwise asks for the way it was made with.
- A browser opens the page of Google only when the settings name the address of the sign-in
  page (`authDomain`). Phones do not need it.
- The local test version has no connection to Google. It offers four made-up people instead
  (`lib/bootstrap/test_people.dart`), one of them the account with the example books. The
  page of the Auth emulator needs a second window, which the browser in the Claude app does
  not give. Like the button “Verify now”, this exists only in builds that use the emulators.

### Needed before a real version
No live Firebase project exists. [SHARING.md](../SHARING.md) says how to set one up. Google
has to be switched on under Authentication, and the fingerprint of the Android signing key
added. Apple asks apps with a sign-in like this for “Sign in with Apple” as well.

## Your account
The page shows who is signed in and how, the books and unsent changes, whether the location
is allowed, and the short ID that others see in shared books. Name and email come from the
sign-in and stay on that page: books still store neither.

## The first start
- The first start explains what the location is for and then lets the device ask, on
  whatever page opens first. A device mostly asks only once, and most people refuse a
  question without a reason. “Not now” leaves it to the first entry.
- Where it is blocked from the beginning, the first start says how to change that, once.
- That it was explained is kept in the settings of the app on Android and in the storage of
  the browser. It says nothing about the person.

## The place on the page of an entry
It is always there: coordinates, accuracy and “Open in Google Maps”, or “Not saved”. Whoever
made the entry can then add the place where they are, after a question that says who sees it.
Nobody else can, because they were not there.

## The bars of a phone
- Android 15 and later always draws an app under its own bars. So every page keeps words and
  buttons clear of them. What scrolls may pass below the bar to go home, but its end comes out
  above it, and nothing ever passes under the time. `test/app/edges_test.dart` measures this
  on every page and four kinds of phones.
- `deviceBars` in `lib/ui/theme.dart` tells the phone the colour of its signs: white at the
  top, where the page is always dark, and dark or white at the bottom, as the page is there.
- A phone lying on its side shows the panel for an entry in two halves, because above the keys
  there is no room left.

## Saying what comes next when sharing
Somebody who joins can only look, and both sides are now told so: the message after joining,
and three steps on the page with the code, with a button to the members. The menu of a personal
book has “Invite someone” as well. It explains that such a book is never shared, and leads to a
new group book. What a role may do did not change.
