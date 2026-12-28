# 3. Entries, totals and sync

Status: accepted for Milestones 4 and 5, 22 December 2026.

## Money
- Amounts are whole paise from the moment they are typed. Sums use `BigInt` and are
  stored as text. No step uses a floating-point number.
- One reducer produces everything shown. It is plain Dart and knows nothing about
  widgets, Firebase or the clock.
- Totals change in the same database transaction as the entry that caused them.
  Tests compare them with a full recalculation after every step.

## Two levels of checks on text
Text typed here is limited before it is saved. Text the server has already accepted
is never called damaged, because the Rules allow a category of one space and may
count characters differently. Otherwise one odd entry from another app would hide
the totals from everyone in the book.

## Sending
- A change is on disk before the screen says so. The screen never waits for the
  network.
- One change per entry is in flight, and four entries at a time. A change waits
  until the version it builds on is confirmed.
- Every attempt uses the same ID. If the result is unclear, the app looks for that
  ID on the server. “Could not ask” is never treated as “not there”.
- A refusal is believed only after the sign-in token has been renewed once.
- Refused changes, and changes built on them, leave the totals at once. What the
  user typed is kept until they discard it.
- Waiting times grow to one minute, or to one hour once the daily limit is reached.
  A longer wait means the phone's clock was set back, and is ignored.
- Changes are sent only while the app is open.

## Receiving
- An open book has one listener for its whole history. “Synced” needs a live server
  copy that is stored here, nothing waiting or refused, and a membership confirmed
  in this session.
- The first copy must be complete, from the server, and free of unanswered writes.
- If a known event is missing or two do not fit together, totals are hidden until
  the server confirms a complete history. While one of our own writes has no answer
  yet, a gap proves nothing and is ignored.
- After an error the app listens again by itself. After a refusal it does so only
  when the app is opened again or the user asks.

## Losing access
Shared data is deleted from the device. The user's own unsent changes stay, are not
shown in the book and are not sent. If access returns, “Send again” sends all
changes of that entry in their original order.
