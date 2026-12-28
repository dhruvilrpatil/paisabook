# 10. A website with the same data

Status: accepted, 25 December 2026. Asked for by the owner: whoever signs in to a website with
the same account sees what is on the phone. The plan only covers Android and iPhone, so this
goes beyond it.

## The data is in the cloud already
Every entry goes to Cloud Firestore, and the phone keeps an encrypted copy to work without a
connection. A website is one more device of the same account. It needs no other storage and no
change of the Rules, which ask who somebody is and not from where.

## What a browser keeps
Nothing of a book. It cannot encrypt as a phone does, so the books are only in the memory of
the page and are read again when it opens. Therefore
- closing the page with unsent changes makes the browser ask first,
- nothing says “Saved on this device” there,
- every visit reads the opened book again, which counts towards the quota,
- “Your books” shows a balance only once a book was opened during the visit.

The sign-in itself is remembered, until “Sign out”.

## Balances on “Your books” are live
The plan leaves a closed book as it was last seen. With a second device of the same person that
looked wrong, so while the list is on top it follows every book this device has a complete copy
of. It asks only for events that are newer than the copy, with a minute of overlap. That costs
one read for each book and one for each new event, not the whole history again. What does not
fit is left alone, and opening the book checks everything as before.

Leaving a page now ends its connection at once. Before, it ended with the next change.

## The same everywhere
Since [decision 14](0014-deleting-an-account-and-the-same-data-everywhere.md) own categories, their
colours and signs, monthly limits and the order belong to the account, and are the same on all its
devices. Only the choice to leave out the place is made on each device.

## A finished website has to be tried as one
Until 26 December 2026 a finished website signed people in and then showed no books. The Firebase
library wants its settings before anything else, and the app switched off its logging first. Debug
builds forgive that, so every check had passed. Now the settings come first, and the live checks
also run in a build that behaves like a release, and start the app as it really starts.

## Safety
- The same Rules check every request of the website.
- `firebase.json` forbids other pages to show it in a frame, and lets browsers ask for each new
  version.
- App Check needs a reCAPTCHA key for a website. Until there is one, it must not be enforced.
