# 14. Deleting an account, and the same data everywhere

Status: accepted, 26 December 2026. Asked for by the owner: a button that deletes an account with
all its data, for which a word has to be typed, and which also takes the books of that person away
from everybody they were shared with, “all from the database”. And the same data of an account in
the app and on the website.

## What is deleted
| | |
|---|---|
| Every book the person created | with its entries, names, codes and memberships, for all its members |
| Books of others | the membership and the name of the person. **Their entries stay**, because the sums there would be wrong without them |
| Profile, own categories, limits, the last code that was tried | yes |
| The account itself | yes, after the data |
| This device | the key of the database first, then its file, then the cache of the Firebase library |
| Other devices of the person | the books go at once. The app looks whether the account is still there when it is opened, and when the last book is gone, and signs out |

One thing stays: whoever was *suspended* in a book of somebody else remains in the list of its
owner, without a name. The Rules want that. With the membership gone, a code would let them back
in.

## Before anything is deleted
The page lists what goes and what stays. The button works once “confirm” was typed. Then the
person has to show who they are again, with Google or their password. Firebase asks for that
anyway before it deletes an account, and a phone that lies around is not enough.

## From the app, because there is no server
Firebase advises to delete collections from a server. That needs Cloud Functions and so the
Blaze plan, which the owner has not decided on. So the app does it, and the Rules make it safe:

- Nothing in a book that is in use can be deleted for good, not even by its owner. History stays
  history.
- The owner first marks the whole book with `erasing`. That cannot be taken back. It closes the
  book, and only then may what is in it be deleted. No app shows such a book any more.
- The others lose their membership first, so nobody ever sees a part of a book.
- The book, the membership of its owner and the pointer to the code go last, together.
- Each transaction deletes 20 documents, because the Rules may look at 20 others for each.

It is not one single change. When the connection breaks, the page says that not everything is
deleted yet, and pressing again goes on. The free plan allows 20000 deletions a day; more than that
go on the next day.

The last code that was tried is what slows down guessing codes. It can only be deleted when it is a
minute old, when another one could be tried anyway.

## Own categories belong to the account
Until now own categories, their colours and signs, monthly limits and the order stayed on one
device (ADR 0006 and 0010). A website forgot them with every visit. Now `profiles/{uid}/books/{l}`
keeps them for each book, as one text. Only that person can read it.

Two devices may both change something without a connection. Each remembers what the server had when
they last compared (`books.settings_base`, version 5 of the database). What was changed on a
device since then counts, and for everything else what the server says. If two new categories have
the same colour, one gets another, which does not count as a change. A text of a newer app is left
alone.

The first version lost changes in 36 of 120 random runs with slow lines. It took an answer from
before a save for news, and it did not know that a save had arrived when the answer to it got lost.
Now each save has a name, the text lists the last 20 of them, and a device keeps what it sent until
it finds the name in what the server says. `test/sync/settings_sync_chance_test.dart` cuts lines,
drops answers, skips news and closes the app at random.

Whether new entries get their place stays a choice of each device.

## How it was checked
- Rules: 135 and 414 checks. Six Rules were broken on purpose. Five were noticed. The sixth is a
  second lock on a door that another Rule closes as well.
- Live checks delete an account while another person uses the app, and then search the whole
  database of the emulator for the ID of the account and of its books. All 68 passed in a build
  that behaves like a release.
- Not checked: the list of Google accounts on a phone when it confirms a person, and the cache of
  the library, which only a phone has.
