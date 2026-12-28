# Progress

| Milestone | Status |
|---|---|
| 1. Foundation | Passed 22 December 2026, on the web preview and Android builds |
| 2. Accounts and books | Passed 22 December 2026, on emulators and the web preview |
| 3. Invitations and roles | Passed 22 December 2026, on emulators and the web preview |
| 4. Entries and balances | Passed 22 December 2026. Speed on phones still to be measured |
| 5. Offline sync and recovery | **Blocked.** Built and tested here, but no evidence from phones |
| 6. Release | Not started. Not eligible until Milestone 5 passes |

**The owner tried the first APK on a phone on 26 December 2026.** What that showed is below.
The tests for phones have not run. iOS has not been built at all; it needs a Mac. Nothing has been
committed or pushed. Since 26 December 2026 a Firebase project exists with the Rules deployed.

## Deleting an account, own categories everywhere, and Vercel, 26 December 2026

[docs/adr/0014-deleting-an-account-and-the-same-data-everywhere.md](docs/adr/0014-deleting-an-account-and-the-same-data-everywhere.md).
Steps for Vercel: [docs/SHARING.md](docs/SHARING.md)

- The username and picture could not be changed while the server did not answer. The button works
  always now
- “Delete account and erase data”: all books of the person, for all members, their traces in the
  books of others, the account, and what the device keeps
- Own categories, limits and the order belong to the account now. Database version 5
- `release/web` is the finished website for the live project. Nothing was put online. A finished
  website never loaded any books before, see
  [docs/adr/0010-website-with-the-same-data.md](docs/adr/0010-website-with-the-same-data.md)
- Rules: 135 and 414 passed, then deployed on 26 December 2026, when the owner said so
- 409 tests passed. 1100 random runs with two devices and bad connections lost nothing
- Live checks in a build that behaves like a release, also over slow internet: 68 passed
- By hand in such a build: a new username and picture, and deleting an account while another
  person had the shared book open. Nothing of it was left in the database
- `release/PaisaBook-0.1.3.apk`: built and signed on 26 December 2026, when the owner asked for
  it. Not yet tried on a phone
- Open: Google asking again on a phone before a deletion, and signing in on the Vercel address

## Usernames, pictures and longer codes, 26 December 2026

[docs/adr/0013-names-pictures-and-longer-codes.md](docs/adr/0013-names-pictures-and-longer-codes.md)

- Rules: 135 and 257 passed. Live checks: 54 passed, without those over slow internet
- 375 tests passed. `release/PaisaBook-0.1.2.apk` built and signed, not yet tried on a phone
- The Rules were deployed on 26 December 2026, when the owner said so

## After the first try on a phone, 26 December 2026

[docs/adr/0012-first-phone-findings.md](docs/adr/0012-first-phone-findings.md): Google sign-in
without a browser, an honest message about the email, a new cover and start screen, categories
that can be moved, the calendar, and a page for each account.

- The owner's logo is now the icon, on the start screen and on the website
- 370 tests passed. By hand in the browser: the calendar above the accounts, the page of Cash
- `release/PaisaBook-0.1.1.apk`: built and signed on 26 December, for this project, when the owner
  asked for it. **Not yet tried on a phone**, so the new Google sign-in is unproven. A new APK is
  only built when the owner says so
- Open: “Transfer” between accounts needs a decision

## Hardening and first release build, 26 December 2026

A list from the owner. What was done, and what does not apply here:
[docs/adr/0011-hardening-and-release.md](docs/adr/0011-hardening-and-release.md)

- The Firebase project `paisabook-ubrivant` exists. The Rules are deployed, Google and email
  are switched on
- 365 tests passed. Live checks were not repeated, because nothing they use changed except
  the query for what to send, which has a test of its own
- `release/PaisaBook-0.1.0.apk`: signed with the owner's key, 43 MB, for this project
- The SHA-1 of the release key is in the project since 26 December 2026
- Open: automatic backups need the Blaze plan

## Website with the same data, 25 December 2026

Asked for by the owner: a check that new entries appear at once, a sign-in that is remembered,
and a website that shows what is on the phone after signing in with the same account.

- Decision: [docs/adr/0010-website-with-the-same-data.md](docs/adr/0010-website-with-the-same-data.md).
  Steps: [docs/SHARING.md](docs/SHARING.md)
- New: `tool/web_build.ps1`, `tool/slow_internet.cjs`, hosting in `firebase.json`,
  `lib/app/leave_guard.dart`
- The Rules, the database and the packages did not change. Nothing was published

### Evidence

| Check | Result |
|---|---|
| Unit, database, screen and component tests | 359 passed |
| Live checks with the real Firebase library, now with one account on two devices | 58 passed |
| A new entry on the device where it is made | usually 8 ms, at most 29 ms |
| The same entry on the other device, 20 times | usually 50 ms, at most 107 ms |
| The same through a line with 120 ms delay | usually 0.2 s, at most 0.5 s |
| Line cut for 6 s without the devices noticing, 4 entries meanwhile | all there 13 to 20 s after it came back, none lost or doubled |
| Sign-in after closing the page, and after a restart of the test server | still signed in |
| Website as a release with made-up settings | starts, security headers sent, no error |

### Problems found and fixed

- Balances on “Your books” stayed old until a book was opened. They are live now.
- The connection to a book ended only with the next change after leaving it.
- After a restart the test server knew nobody but “Demo”, so everybody had to sign in again.
- A browser said “Saved on this device”, which it never does, and closed without a question
  while something was unsent.

### Remaining risks

- No Firebase project exists yet, so nothing of this has run over the real internet, and the
  website has never signed anybody in with the real Google.
- Categories of one's own, their colours and monthly limits stay on the device where they were
  made. The owner has to decide whether the server may store them.

## Phone edges, sharing and Google, 25 December 2026

Asked for by the owner: Google first when signing in, “Your account” on the page of all books,
the question for the location at the first launch, the place on the page of an entry, no
conflict with the bars of a phone, the words “Your everyday Khata diary”, a check of the whole
app, and a check of sharing with a guide.

- Guide: [docs/SHARING.md](docs/SHARING.md). Decisions:
  [docs/adr/0009-google-account-and-first-start.md](docs/adr/0009-google-account-and-first-start.md)
- New: `lib/features/auth/account_screen.dart`, `lib/features/entries/place_welcome.dart`,
  `lib/ui/google_button.dart`, `lib/bootstrap/test_people.dart`, `tool/phone_build.ps1`,
  `tool/wander_test.dart`, `test/support/tour.dart`, `test/app/edges_test.dart`
- The Rules, the database and the packages did not change

### Evidence

| Check | Result |
|---|---|
| Unit, database, screen and component tests | 356 passed |
| Every page on four phones (gestures, three buttons with double-size text, iPhone with island, lying on its side): nothing to read or press under the bars | pass |
| A robot that presses, writes and swipes at random, 110 steps each | 38 walks. The four that found something pass now |
| Appendix A and added Rules cases | 134 and 191 passed |
| Several users at once with the real Firebase library in a browser | 49 passed |
| Sharing by hand with two people side by side: invite, join, make editor, entries both ways, suspend | worked, each change was there at the next look |
| By hand: first start, Google stand-in, your account, sign out, blocked place | worked |
| `tool/phone_build.ps1` with a made-up project: settings arrive, no test server inside, signature as in the guide | built, 63 MB |
| Format and analysis | clean |
| Android debug build of the finished code | built |

### Problems found and fixed

- “Continue with Google” failed for everybody in a browser: the address of the sign-in page was
  missing in the settings.
- The sign-in page scrolled under the time of the phone. The room below the lists did not grow
  with the buttons of the phone. In the light theme the phone was told to draw those buttons
  white, although the page below them is light.
- With large text ₹640.00 looked like ₹40.00 in the panel, and the letters of an invitation
  code ran into each other.
- On a phone lying on its side the panel hid date, account, category and note. A rejected
  amount pushed the lowest keys out, or lost the last line of its explanation.
- An emoji in the field for a code broke the page.
- Closing the question of a browser for the location counted as a refusal.
- The dialog for a range of dates cut off why a typed date was refused.
- “Switch book” was dark in the light theme. Message boxes were as wide as a big screen. An
  income was offered “Food” first.
- A person who joined, and the owner, did not learn what to do next. A personal book did not say
  why it cannot be shared.
- A check for places expected a viewer to write. The server was right to refuse it.

### Remaining risks

- **Sharing between real phones needs a Firebase project of the owner**, which does not exist.
  The setup in the guide follows Google's documentation but has not been tried, and signing in
  with the real Google has never run.
- The bars were simulated. On a real phone the colours of its signs are still to be looked at.

## Light Rays and places, 25 December 2026

Asked for by the owner: Light Rays behind the page of a book, green for three seconds after
an income and red after an expense, the Aurora in the menu, and the coordinates of every new
entry with a button for Google Maps.

- Decisions: [docs/adr/0008-light-rays-and-places.md](docs/adr/0008-light-rays-and-places.md)
- New: `lib/ui/light_rays.dart`, `ground_light.dart`, `lib/domain/place.dart`,
  `lib/data/place/`, `lib/app/place_finder.dart`, `lib/features/entries/place_line.dart`,
  `PlaceReader.kt`
- **The Rules changed, as decided by the owner of the project on 25 December 2026.** An entry
  has a new optional part `place` that all members of the book see. The Rules have to be
  deployed before the app
- Local database: three columns for the place and one for the choice, still version 3
- New package: `url_launcher` 6.3.2. New Android permission: location, only while the app is
  used

### Evidence

| Check | Result |
|---|---|
| Unit, database, screen and component tests | 332 passed |
| 2,000 random places from the measurement to the address of Google Maps | the same to 6 decimals, at most 6 cm off |
| Choice of the best measurement: rough, exact, jumping, moving, old, useless | as described |
| Saving before anything was found, a better place later, driving away, blocked, switched off, signing out | pass |
| Pixels of both lights on three sizes, at rest and in both colours | words at least 4.5 : 1, signs 3 : 1 |
| Colour after an entry, at 0.3, 2.8 and 4.3 seconds | there, there, gone |
| Appendix A and added Rules cases | 134 and 191 passed |
| Several users at once with the real Firebase library in a browser, places included | 49 passed |
| By hand in the browser, with a location made up for the test: panel, saving, entry page, address of the button, green and red light, blocked | worked |
| Format and analysis | clean |
| Android debug build of the finished code | built |

### Remaining risks

- **The accuracy of a real device has not been measured.** The browser here refuses the
  location, and there is no phone. [docs/DEVICE_TESTS.md](docs/DEVICE_TESTS.md) says how.
- iPhones only show places, they do not measure them yet.

## Graphs, Aurora and photos of books, 25 December 2026

Asked for by the owner: graphs that work, with React Bits as the model, its Aurora as the
background, and a photo for each book, from the device or ready-made. Entries and sync are
unchanged.

- Decisions: [docs/adr/0007-aurora-graphs-and-photos.md](docs/adr/0007-aurora-graphs-and-photos.md)
- New: `lib/domain/chart_scale.dart`, `lib/domain/book_picture.dart`, `lib/data/photo/`,
  `lib/ui/aurora.dart`, `chart_lines.dart`, `scene_art.dart`,
  `lib/features/books/book_photo.dart`, `photo_sheet.dart`, `MainActivity.kt`
- **The Rules changed, as decided by the owner of the project on 25 December 2026.** Books
  have a new optional field `photo` that only the owner of the book can set and all members
  see. It is the only difference from the policy in the plan, and a test allows no other.
  The Rules have to be deployed before the app
- New package: `image` 4.3.0, to write JPEG files

### Evidence

| Check | Result |
|---|---|
| Unit, database, screen and component tests | 300 passed |
| What the graphs draw against separate sums: 72 days on random lines, 12 sets of bars, 20 rings | within a tenth of a pixel |
| Scale beside the graphs, 3,000 random sets of amounts | encloses all, round steps, zero always on it |
| Words and category colours on every shade of the Aurora | at least 4.5 : 1 for words, 3 : 1 for signs |
| Photos: wide, tall, tiny, see-through, noise, damaged, not a picture | small square of at most 32 KB, or refused with a reason |
| A damaged JPEG from the server, cut at every length and changed at every byte | refused or read with its right size, never a crash |
| Upgrade of the local database from versions 1 and 2, with unsent entries | nothing lost |
| Appendix A and added Rules cases | 134 and 171 passed |
| Several users at once with the real Firebase library in a browser, photo included | 46 passed |
| By hand in the browser: all five graphs, sliding over the line, a photo from the computer, ready-made ones, back to the pattern, after a reload | worked |
| Format and analysis | clean |
| Android debug build of the finished code | built |

### Problems found and fixed

- **A month with a single category showed no ring at all**, on the home page and on
  “Category Distribution”. Found by measuring what is drawn. The test stays.
- “1 year” showed four weeks of entries in a corner of the graph.
- Only one amount was written beside the graphs, so nobody could read a height.

### Remaining risks

- Not seen on a phone: neither the choice of pictures on Android, nor what the moving
  background costs a cheap one. [docs/DEVICE_TESTS.md](docs/DEVICE_TESTS.md) says what to try.
- iPhones offer only the ready-made pictures until their part can be built on a Mac.

## Where the money went, 25 December 2026

Asked for by the owner with three pictures: the middle of the ring opens “Category
Distribution”, and a category there opens its history by date. Entries, sync, Rules and
storage are unchanged.

- Decisions: [docs/adr/0005-book-page-and-quick-entry.md](docs/adr/0005-book-page-and-quick-entry.md),
  last section
- New: `lib/features/books/distribution_screen.dart`,
  `lib/features/entries/history_screen.dart`, `lib/ui/labelled_ring.dart`, `sumByCategory`
  in `lib/domain/figures.dart`

### Evidence

| Check | Result |
|---|---|
| Unit, database, screen and component tests | 272 passed |
| Sums by category and what is inside them against plain sums, 60 random books | exact |
| Names around the ring, 400 random rings on widths from 260 to 760 | never overlap, never cross the ring |
| Both pages on a 320-pixel phone with double-size text, tap targets, contrast and names for screen readers | pass |
| Appendix A and added Rules cases | 134 and 145 passed |
| Several users at once with the real Firebase library in a browser | 44 passed |
| By hand in the browser: middle of the ring, periods, income and expense, a category, taking the filter away, an entry | worked |
| Format and analysis | clean |
| Android debug build of the finished code | built |

### Remaining risks

- Not seen on a phone.

## Categories and colours, 24 and 25 December 2026

Asked for by the owner: income green, expense red, a colour for each category, a way to add
categories, and categories inside others by holding one. Entries, sync, Rules and access are
unchanged.

- Decisions: [docs/adr/0006-categories.md](docs/adr/0006-categories.md)
- New: `lib/domain/category.dart`, `lib/features/categories/`, table `saved_categories`
  (local database version 3, with upgrades from versions 1 and 2)
- New to the user: 31 categories with pictures, own ones with an upper category and a
  monthly limit, a list to search in, and choosing the category last: pressing “Expense”
  with only an amount opens the list, and choosing saves. Holding a category adds one
  inside it or removes one
- Limitation: picture, colour, limit and what was removed stay on the device where they
  were set. Other members only see the name, with its place, such as “Food › Dinner”.

### Evidence

| Check | Result |
|---|---|
| Unit, database, screen and component tests | 260 passed |
| Upgrade of the local database from versions 1 and 2, with unsent entries | nothing lost |
| Difference of the category colours, light and dark | nearest pair 7.2 of 100 among the 31 built-in ones, 8.5 among the first ten own ones |
| Contrast of category colours on their badge and in the ring | at least 3 : 1 |
| Appendix A and added Rules cases | 134 and 145 passed |
| Several users at once with the real Firebase library in a browser | 44 passed |
| By hand in the browser: search, add with picture, upper category and limit, record with it, exceed and remove the limit, light and dark | worked |
| By hand in the browser: hold “Food” in the list and in the panel, add “Breakfast” inside it, remove it, open “Food” in the ring | worked |
| 2,000 confirmed and 100 unsent events on this computer, 95% | save to visible 27 to 29 ms, open 12 to 16 ms |
| Format and analysis | clean |
| Android debug build of the finished code | built |

### Problems found and fixed

- Taking away a limit or an upper category did nothing: the database library skips empty
  values unless told otherwise. Found by a test.
- “food” and “Food” would have been two parts of the ring with one colour.
- Someone who typed an amount and pressed “Expense” only got an error about the category.
  Now the list opens, as in the owner's pictures.
- A removed category that entries use would have come back by itself. It is hidden now.
- A long note in Hindi was refused with a message that did not help. The field counts
  letters as people see them, but one letter can be stored as two or three characters.
  The form now asks for a shorter note.

### Remaining risks

- The web preview forgets own pictures, colours, limits and what was removed when the page is
  reloaded, because it keeps its database in memory. The form says so.
- Other members see “Food › Dinner”, but not its picture, colour or limit.
- Not seen on a phone.

## New book page and quick entry, 24 December 2026

Asked for by the owner with four pictures of a budget app, to be mixed with the components
from React Bits. Nothing about money, sync, storage or access was changed.

- Decisions, and what was left out: [docs/adr/0005-book-page-and-quick-entry.md](docs/adr/0005-book-page-and-quick-entry.md)
- New to the user: a page for each book with five views at the top, a timeline with a bar
  for every month, accounts by way of payment, a panel with its own keypad and calculator,
  search in notes, categories and amounts, a menu, and a quick switch between books
- Main files: `lib/features/books/book_screen.dart`, `book_head.dart`,
  `lib/features/entries/timeline.dart`, `entry_form.dart`, `lib/domain/figures.dart`,
  `calculator.dart`

### Evidence

| Check | Result |
|---|---|
| Unit, database, screen and component tests | 260 passed, together with the section above |
| Sums by month, day, category and payment against plain sums over the same entries | exact |
| Calculator against exact fractions, rounded once at the end | exact |
| Appendix A and added Rules cases | 134 and 145 passed |
| Several users at once with the real Firebase library in a browser | 44 passed |
| All screens drawn on a phone in light and dark, with double-size text, and wide | nothing cut off |
| By hand in the browser on a phone-sized page: books, all five views, accounts, keypad and calculator, search, menu, switching books | worked |
| Android debug build with the new start screen | built |

### Problems found and fixed

- In light mode the menu had dark letters on dark blue, because a drawer brings the colours
  of the page along. A test now checks readability on five pages.
- On short screens an error message pushed the categories out of sight.
- For a screen reader, the signs beside the charts had their name and their state apart.

### Remaining risks

- As before: seen only in a browser on this computer, not on a phone.

## New look, 23 December 2026

Asked for by the owner, outside the milestones: components like those of React Bits.
Nothing about money, sync, storage or access was changed.

- React Bits works only in React, so its ideas were built again as Flutter widgets in
  `lib/ui`. Decisions: [docs/adr/0004-look-and-motion.md](docs/adr/0004-look-and-motion.md).
  Credit and licence limits: [docs/THIRD_PARTY.md](docs/THIRD_PARTY.md).
- New to the user: balances in the list of books, a chart of the balance, the share of
  income spent, edit and delete by swiping, hold to delete, a hidden invitation code, light
  and dark. Colours and the book page were replaced a day later, see above.
- Every screen has the new look. All movement stops with “reduce motion”.

### Evidence

| Check | Result |
|---|---|
| Unit, database, screen and component tests | 215 passed |
| Appendix A and added Rules cases | 134 and 145 passed |
| Several users at once with the real Firebase library in a browser | 44 passed |
| Balance of every day on the chart against a separate sum, 60 random books | exact |
| Contrast of all text in light and dark | at least 4.5 : 1 |
| Double-size text on a 320-pixel phone, all entry screens and all components | nothing cut off |
| Grouping and chart for 20,000 entries on this computer | about 80 ms |
| By hand in the browser, phone and wide, light and dark: sign up, book, entries, chart, swipe, hold, filter, code, join | worked |
| Format and analysis | clean |
| Android debug build of the finished code | built |

### Problems found and fixed

- On a phone with animations switched off, one ordinary tap on “Hold to delete” would have
  deleted the entry without asking. Flutter shortens animations there, and the holding
  time was measured with one. It now takes its real time everywhere.
- Holding the delete button removed it while the finger was still on it, which raised an
  error on letting go.
- The filter could not be drawn at all at first, because a dialog may not measure some
  widgets.
- The books list said “checking connection” for as long as the phone was offline. After ten
  seconds it now says that it is offline.
- “No entries yet” could flash while a book was being opened.

### Remaining risks

- Movement was only seen in a browser on this computer, not on a phone.
- There is no app icon and no page with the licences of the packages yet. Both belong to
  Milestone 6.

## Milestone 5: offline sync and recovery

Requirements: FR-2, FR-13 to FR-18, NFR-1 to NFR-4, NFR-7, NFR-10.

- Every change is saved on the device first and sent afterwards, one at a time per
  entry and always under the same ID
- An open book has one live listener. The app reconnects by itself after errors.
- Status in words: downloading, offline, saved here, syncing, needs attention, synced
- An “Unsent changes” page to review, send again, redo or discard refused changes
- Losing access deletes the shared data and keeps the user's own unsent changes
- Main files: `lib/sync`, `lib/data/local/ledger_store.dart`,
  `lib/features/sync_status`
- Decisions: [docs/adr/0003-entries-and-sync.md](docs/adr/0003-entries-and-sync.md)

### Why it is blocked

The gate asks for cold starts on real mobile installations of Android and iOS. The
tests are written but have never been run: see
[docs/DEVICE_TESTS.md](docs/DEVICE_TESTS.md). Android needs a phone on a cable or a
phone emulator. iPhone needs a Mac with Xcode.

### Evidence so far

| Check | Result |
|---|---|
| 100 simulated power losses, 25 at each of four moments around a send. The encrypted files are copied as they are on disk, then recovered from | nothing lost, nothing counted twice; passed in every run since the test itself was corrected |
| Same test with recovery removed on purpose, as a control | failed, as it should |
| Two writers and a viewer with the real Firebase library in a browser, both reconnection orders, compared with a separate calculation | 44 passed, three runs in a row |
| 50 writes by two people, from saving to the viewer seeing it, on this computer | 95% within 204 to 405 ms (target 3 s) |
| 20 entries made offline, sent after reconnecting | 2.3 s |
| “Synced” shown only when every condition holds | all 480 combinations checked |
| Role lost offline, daily limit, lost answers, expired token, full disk and clock set back, all simulated | passed |

### Problems found and fixed

- A category of one space, which the Rules accept, would have hidden the totals from
  everyone in the book.
- A retry timer could fire 20 times a second while offline.
- Setting the phone's clock back could leave a change waiting for as long as the jump.
- An open book never reconnected by itself after a daily-limit error.
- An edit by someone else, arriving before the reply to our own write, briefly hid
  the totals.
- Forms dropped fields that were scrolled out of view, so they were not checked.

## Milestone 4: entries and balances

Requirements: FR-9 to FR-12, FR-15, FR-18, NFR-1, NFR-4, NFR-9.

- Income and expense entries with amount, category, payment, note and time
- Edit, delete, copy a deleted entry, and use replaced values again
- History of every change with who, when and what still counts
- Exact totals, filters by date, category, type and payment, and a separate subtotal
- Database version 2 adds `books.needs_repair`. The upgrade from version 1 is tested
  with an unsent change in place.
- Main files: `lib/domain/money.dart`, `entry_event.dart`, `reducer.dart`,
  `lib/features/entries`

### Evidence

| Check | Result |
|---|---|
| Worked example from the plan | 80000, 117450, 112450 and 142450 paise, exact |
| Random histories in random order with repeats and equal times, against a separate calculation | 2,000 matched |
| Random sessions, stored totals against a full recalculation after every step | 300 sessions matched |
| Every amount from ₹0.01 to ₹1,200.00 shown and typed again | exact |
| Whole-day filter in New York, London, Lord Howe and India, including days of 23, 23.5, 24.5 and 25 hours | no day wrong in two years |
| Double-size text on a 320-pixel phone, all entry screens | nothing cut off |
| 2,000 confirmed and 100 unsent events on this computer, 95% | save to visible 42 to 53 ms, open 18 to 21 ms |

### Evidence for Milestones 4 and 5 together

| Check | Result |
|---|---|
| Unit, database and screen tests | 167 passed |
| Appendix A and added Rules cases, with the command CI uses | 134 and 145 passed |
| Format, analysis, generated code, saved schema | clean and up to date |
| Android debug build of the finished code | built |
| By hand in the browser: a wrong amount, income, offline expense, reconnect, edit, filter by date, delete, phone size | worked |

### Remaining risks

- Speed, key storage, backup exclusion and real app closing are unproven on phones.
- Changes are sent only while the app is open.
- The web preview keeps books and unsent changes in memory only. Reloading the page
  loses anything unsent.
- Opening a book downloads its whole history. See the read budget in Plan section 6.

### Local test version

- The local version never sends email. Its verification screen has a “Verify now”
  button, which exists only when the app uses the emulators. Release builds refuse
  emulators.
- `npm run test:rules` now uses its own database (`firebase.test.json`), because it
  erases everything in it.

## Milestone 3: invitations and roles

Requirements: FR-5 to FR-8, NFR-5, NFR-6.

- Codes: secure random generation, input checks, 1, 24 or 168 hour life, replace,
  turn off, expiry shown, visible to the owner only
- Joining: the candidate is committed first, then looked up; one candidate per 60
  seconds with a countdown; always joins as viewer
- Roles: promote, demote, suspend, restore as viewer
- App Check providers (Play Integrity, App Attest) start in staging and release only
- Main files: `lib/domain/invite.dart`, `lib/data/repositories/invite_repository.dart`,
  `lib/features/invites`, `lib/features/members`, `rules_test/sessions.cjs`

## Milestone 2: accounts and books

Requirements: FR-1 to FR-4, FR-8, NFR-5, NFR-7.

- The complete Rules from Plan 4.1, unchanged. A test compares the two files.
- Register, verify, sign in, reset password, restore session, sign out with a
  warning about unsent changes, and a cover over the app in the app switcher
- Books: create, list, rename, archive, reopen. A retry reuses the same ID.
- The book list is copied to the encrypted store, so it opens offline
- Main files: `lib/data/repositories`, `lib/data/remote`, `lib/features/auth`,
  `lib/features/books`, `lib/app`
- No database schema change

### Evidence for Milestones 2 and 3

| Check | Result |
|---|---|
| Appendix A (`rules_test/paisabook.cjs`) | 134 passed |
| Added Rules cases (`rules_test/sessions.cjs`): simultaneous reservations, two-device replacement, role change during join, expiry limit, batch bypass, replay after suspension, and 11 actions for 7 kinds of user | 145 passed |
| The app's own code as several users at once (`integration_test/live_checks.dart`), in a browser against both emulators | 28 passed |
| Unit and widget tests | 75 passed |
| Format and analysis | clean |
| Android debug build of the finished code | built |
| Real screens by hand in the browser: register, verify, create a group, issue a code, replace too soon | worked |

### Problems found and fixed

- A refused code lookup showed the wrong message, because an error thrown inside a
  transaction lost its type.
- The Firebase library wrote invitation codes to the browser console. Its logging
  is now off.
- Plain reads on a long-lived connection still showed a code after it expired in
  the emulator. The app now looks codes up in a transaction.

### Remaining risks

- A modified client could use such a plain read to see an expired code's group ID
  and issuer. It still cannot join: writes always check the current time. Whether
  the live service behaves like the emulator here is unknown.
- Android and iOS may log refused requests themselves. Check on a device.
- App Check is written but cannot be tested without a live project.
- Limits are per account, so many accounts can still try many codes.
- Locking with a fingerprint or PIN is not built. The plan lists app lock under
  Milestone 6.

## Milestone 1: foundation

Requirements: foundations of NFR-5, NFR-7, NFR-10.

- Environments with no fallback, encrypted store per account, upgrade scaffolding,
  sanitized logging, session routing, CI definition, web preview

### Evidence

| Check | Result |
|---|---|
| Both emulators; signed-out, unverified and verified users denied by the starting rules | 108 passed |
| Same test with rules opened, as a control | failed, as it should |
| Wrong key, missing key, nothing readable on disk, upgrade rollback | passed on Windows with the real cipher |
| Web app with emulators off | stopped, tried only the two local ports |
| Android debug build | built; backups off; encrypted SQLite included |
| Android release with no environment, or `emulator` | refused by Gradle |
| Android release with placeholder staging values | built, unsigned, no plain-traffic exception |

The starting deny-all rules and their test were replaced by the full policy in
Milestone 2.

## Not verified on any device

- `integration_test/app_smoke_test.dart`: Android Keystore and app start
- `integration_test/live_checks_test.dart`: shared books on a phone
- `.github/workflows/device-tests.yml`: both of these on GitHub, started by hand
- Backup exclusion and file protection in practice
- Everything on iOS, including plain HTTP to the Auth emulator
- The CI workflow, which needs a push. It works only when PaisaBook is the root of
  its own repository.

## Versions

| Tool | Version |
|---|---|
| Flutter / Dart | 3.50.4 / 3.14.4 |
| firebase_core / auth / firestore / app_check | 5.3.0 / 7.2.0 / 7.3.0 / 0.5.3 |
| drift / sqlite3 | 2.36.0 / 3.9.3 (SQLite3MultipleCiphers) |
| flutter_riverpod / go_router | 3.5.0 / 18.2.1 |
| flutter_secure_storage | 11.2.0 |
| Android SDK / build tools / NDK | 36 / 36.0.0 / 28.2.13676358 |
| Node / npm | 25.4.0 / 11.7.0 |
| Firebase CLI | 16.0.1 |
| firebase / rules-unit-testing | 13.5.1 / 6.0.0 |
| Java for emulators / Android | 25.0.5.1 / 21.0.13.1 |
| Android Gradle Plugin / Kotlin | 9.3.1 / 2.4.20  |

`pubspec.lock` and `package-lock.json` hold the complete set.

## Next

Milestone 5 again: run the phone tests in
[docs/DEVICE_TESTS.md](docs/DEVICE_TESTS.md) on Android and iPhone.
