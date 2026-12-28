# PaisaBook — Software Requirements Specification

**Version 1.0 · Android and iOS · Firebase Spark · 22 December 2026**

## 1. Introduction

### 1.1 Purpose and scope

PaisaBook records money received and spent in private and shared books. A user should be able to record an expense with no signal, close the app, reopen it, and see the same provisional balance. When the device reconnects, each authorized change should appear once on every device viewing that book.

This specification covers account access, ledgers, invitations, roles, entry history, reconciliation and release criteria. It is intended for mobile engineers, Firebase maintainers, product owners and QA. “Shall” denotes a release requirement. Performance figures are acceptance targets to measure. They are not observed production results.

Version 1 assumes INR, a single owner per ledger, verified email/password accounts and groups small enough to replicate a whole ledger. An account may own multiple ledgers and have different roles in other ledgers. Bank integrations, actual money transfers, currency conversion, owner transfer and hard deletion are outside v1.

### 1.2 Definitions

| Term | Meaning |
|---|---|
| Ledger or book | One accounting and access-control boundary. A shared group is one group ledger. |
| Credit / debit | Income / expense. Both are positive magnitudes in paise. |
| Entry | One logical transaction. Its ID is the ID of its creation event. |
| Event | One immutable create, edit or delete operation. Its ID stays fixed through retries. |
| Patch | The fields intentionally changed by one event. Amount and direction form one field named `money`. |
| Base | The create or edit event the author selected as the starting version. It records intent and never acts as a lock. |
| Tombstone | A delete event that permanently excludes the entry from live balances. |
| Confirmed / provisional | Server-accepted data / the same data with the current user's eligible local changes overlaid once. |
| Offline-ready | This account has a complete durable replica from a server-backed snapshot of this book. It may be stale. |
| Ticket | A verified user's most recently committed candidate code and its server timestamp. |
| Outbox | A durable per-account local record of operations awaiting reconciliation, including actionable failures. |

## 2. Overall description

### 2.1 Product perspective and operating environment

Use Flutter on Android and iOS, Firebase Authentication and one Cloud Firestore Standard edition database in Native mode. Native Firestore persistence supports local writes and listeners. An encrypted, account-scoped local database protects the durable replica and outbox from SDK cache eviction. Firestore remains authoritative for shared history and access.

First sign-in, email verification, initial download, ledger administration and invite operations require a working server connection. Previously initialized users may work offline in downloaded ledgers with their last known permissions. The server checks the current permissions on every submitted change. Offline devices cannot learn revocations until they reconnect.

### 2.2 Access matrix

| Capability | Admin | Editor | Viewer |
|---|:---:|:---:|:---:|
| Read ledger, totals, entries and history | Yes | Yes | Yes |
| Create, edit or logically delete any entry in an open ledger | Yes | Yes | No |
| Rename, archive or reopen ledger | Yes | No | No |
| Issue, rotate or revoke a group code | Yes | No | No |
| List group roster, promote, demote, suspend or restore members | Yes | No | No |
| Change the owner or erase committed events | No | No | No |

The owner is the sole admin. Personal ledgers have only that owner. Archived ledgers remain readable for active members. An inactive user can see their own membership status only. Authenticated nonmembers can make gated invite attempts. A join always starts at viewer.

### 2.3 Free-tier constraints

| Resource | Spark design envelope |
|---|---|
| Databases and storage | One free database per project, 1 GiB stored data including indexes |
| Daily Firestore operations | 50,000 document reads, 20,000 writes and 20,000 deletes per project. Daily quotas reset around midnight Pacific time. |
| Outbound transfer | 10 GiB per month |
| Operational dependencies | No deployed Cloud Functions, billing-dependent TTL deletion, managed backups, point-in-time recovery, phone sign-in or always-on worker |
| Availability | No app server or keep-alive job to wake after inactivity. The app must survive quota exhaustion, service disruption and suspended mobile processes. No uptime guarantee is assumed. |

Authentication has separate limits. Check verification and reset email quotas before rollout. A forgotten password must never weaken database access.

## 3. Functional requirements

| ID | Requirement | Acceptance criteria |
|---|---|---|
| FR-1 | The app shall support registration, verification, sign-in, password reset, session restoration and sign-out. | Unauthenticated and unverified clients fail protected reads and writes. After verification, reload the user and refresh the ID token. A returning user opens previously downloaded data offline. |
| FR-2 | The app shall isolate accounts and unfinished work. | Switching accounts reveals no other user's cached rows, totals, codes or queued drafts. Signing out with unsent work warns the user and retains a sealed, recoverable outbox for the original UID. |
| FR-3 | A verified user shall create multiple personal or group ledgers. | Creation commits the book and the creator's admin membership together. Either document alone fails. The list shows only the current user's active memberships, with archived books separated. |
| FR-4 | Only the owner shall rename, archive or reopen a book. | Archiving clears any invite pointer atomically or requires it already empty. Archived books reject events and new members. Reopening never restores a previous code. |
| FR-5 | The group admin shall generate an eight-character code with a lifetime of 1, 24 or 168 hours. | A secure random candidate is reserved globally. A collision cannot overwrite an existing reservation. Rotation immediately invalidates the prior code. Explicit expiry and natural expiry both prevent joins. Existing memberships survive rotation. |
| FR-6 | Verified users shall join by entering a code online. | Trim and uppercase input, validate the alphabet, commit a ticket, fetch the exact code and create only the caller's viewer membership. A stale, expired, rotated or mismatched code fails even if valid at lookup. Repeating a successful join opens the existing book without a second membership. |
| FR-7 | Rules shall throttle guesses by verified UID. | One new candidate per 60 seconds, including failed guesses and admin issuance. Only the current candidate may be checked for 120 seconds. Repeated checks of that candidate cannot test a different code. Separate accounts have independent limits. A combined ticket-and-join batch cannot spend the newly written ticket. |
| FR-8 | Only the owner shall manage non-owner roles and active status in open groups. | Test direct SDK calls for each matrix cell. A new viewer cannot elevate themselves. Suspension blocks new reads and writes, and the same UID cannot bypass it by rejoining. Only the owner can restore access. |
| FR-9 | Admins and editors shall add a credit or debit with amount, category, payment mode, note and occurrence time. | ₹12.30 is saved as 1,230 paise. Zero, negative values, extra decimals, exponents, malformed values and amounts above the bound fail. An omitted note becomes an empty string. |
| FR-10 | Members shall view entries, totals and per-entry audit history. | The default view shows live entries newest first by occurrence time, breaking ties by ID. Date, category, direction and payment filters run on local projected entries. A filtered subtotal is clearly distinguished from the whole-book balance. |
| FR-11 | Writers shall edit only changed fields and delete through tombstones. | Changing a note leaves the amount unchanged. A debit converted to a credit leaves the expense sum and enters income once. A deleted entry disappears from live totals and remains accessible in history. |
| FR-12 | Each operation shall preserve authorship and timing. | Every event carries the original `created_by`, actual `updated_by` and server `updated_at`. The root supplies the creation time. Attempts to change the creator, submit an unrelated base, mutate history or write a shared balance fail. |
| FR-13 | Writers shall work completely offline in downloaded books. | In airplane mode, add, edit twice and delete an entry, then force-close and reopen. All four operations survive with stable IDs and the final amount contributes zero. A never-downloaded book shows “Connect to download”, never a fabricated zero. |
| FR-14 | The app shall automatically reconcile changes when connectivity and execution resume. | Writes settle in parent-before-child order per entry. Duplicate delivery, an app restart after submission and listener echoes cannot double count. A second signed-in device and a third viewer receive the confirmed result without pulling to refresh. |
| FR-15 | Concurrent edits shall converge deterministically. | Disjoint patches survive together. The greatest server timestamp and then greatest operation ID wins per changed field. Any delete wins over any edit. The history shows losing values and their authors. A user can reapply a value through a new edit or copy a deleted entry to a new ID. |
| FR-16 | The app shall surface freshness and pending work. | Show initial download, cached/offline, pending count, syncing, synced with time, and attention required with a reason. Pending rows are marked. A cache-only snapshot or unresolved write cannot produce a synced badge. |
| FR-17 | Rejected changes shall be recoverable without contaminating totals. | A revoked writer's queued operation does not appear to other users. Remove rejected changes and dependent drafts from the live projection. Keep the author's input sealed, show a recovery action, and stop displaying revoked ledger content. Transient failures retain their IDs and retry automatically. |
| FR-18 | The app shall compute totals from one effective version per live entry. | On every device, income minus expense equals balance. Replay in shuffled order with duplicates yields the same three values. The test vectors in the engineering plan pass exactly to the paise. |

## 4. Non-functional requirements

| ID | Quality | Release criterion |
|---|---|---|
| NFR-1 | Responsiveness | With 2,000 confirmed events and 100 pending events in a downloaded book, p95 local save-to-visible ≤ 150 ms and p95 warm book-open ≤ 500 ms on a named mid-range Android device and supported iPhone. Measure at least 30 repetitions on each in profile or release mode. |
| NFR-2 | Sync latency | With two foreground writers and a viewer, stable connectivity, RTT ≤ 150 ms and available quota, target p95 commit-to-viewer ≤ 3 s over 50 writes. Record queue-drain time independently. |
| NFR-3 | Durability | A local success indication requires one committed local database transaction. Kill and restart at each dispatch boundary. Zero silently discarded drafts or duplicate effective entries across 100 cycles. Never claim durability across uninstall, key loss, device loss or unrecoverable storage damage. |
| NFR-4 | Monetary integrity | Parse decimal text directly to integer paise. No binary floating point in the monetary path. Use checked or arbitrary-precision aggregation. Run at least 1,000 seeded permutations with duplicates, same-time edits, deletes and direction changes against a clean replay. |
| NFR-5 | Authorization | Deny unspecified operations. Require verified Auth, ledger-bound membership and immutable audit fields on every applicable request. Exercise rules with untrusted client SDKs. Never ship service-account credentials or an Admin SDK in the app. |
| NFR-6 | Invite abuse resistance | Generate 40 random bits with a cryptographically secure generator. Require a committed candidate for lookup, join and reservation. No code listing, self-issued roles or client-only throttling. Use App Check on production builds after attestation testing. The limit is per UID. Distributed abuse and repeated requests for the same candidate remain residual risks. |
| NFR-7 | Local privacy | Store local database keys in Keychain or Keystore-backed secure storage. Exclude sensitive stores from backups where supported. Redact amounts, notes, codes, tokens and user identifiers from logs and crash reports. Test account switching, app lock and revoked access. |
| NFR-8 | Quota efficiency | Pilot budget per project per day ≤ 35,000 reads and ≤ 14,000 writes, with ≤ 0.70 GiB storage and ≤ 7 GiB monthly outbound transfer. Track listener restarts, dependent reads, rejected requests and retries. Pause expansion when projected usage exceeds budget. |
| NFR-9 | Accessible status | Pending, failed and cached states must have text and screen-reader labels. Verify large text, negative balances, long names and narrow mobile widths. Color alone cannot convey credit or debit. |
| NFR-10 | Recovery and observability | Report only sanitized error classes, queue counts, latency and snapshot freshness. A failed migration leaves the old outbox recoverable. Invalid or incomplete history causes a repair state and withholds final totals until revalidated. |

## 5. Data dictionary and Firestore schema

### 5.1 Conventions

All listed fields are required unless a patch explicitly omits one. Extra fields and nulls are forbidden. Document IDs are strings. `L` is a ledger ID and `E` an operation ID, each 32 lowercase hexadecimal characters generated independently from 16 secure random bytes. `U` is a Firebase Auth UID. `C` matches `^[A-HJ-NP-Z2-9]{8}$`. The alphabet excludes I, O, 0 and 1.

`server time` means a Firestore Timestamp written using `FieldValue.serverTimestamp()` and checked against the Rules request time. A pending transform may be locally unresolved. Store UTC instants, preserve Firestore timestamp precision for ordering and convert only for display. UI validation trims names and categories and rejects whitespace-only strings. Rules enforce their stored length.

### 5.2 Collections

| Exact path | Fields and Firestore types | Invariants |
|---|---|---|
| `ledgers/{L}` | `owner_uid: string`, `kind: string`, `name: string`, `currency: string`, `archived: bool`, `created_at: timestamp`, `updated_by: string`, `updated_at: timestamp` | Kind is `personal` or `group`. Name 1–80 characters. Currency `INR`. Owner, kind, currency and creation time immutable. Creation sets archived false and both times to server time. |
| `memberships/{L}_{U}` | `ledger_id: string`, `uid: string`, `role: string`, `active: bool`, `joined_at: timestamp`, `updated_by: string`, `updated_at: timestamp` | A single document ID built from L, one underscore and U. Role is `admin`, `editor` or `viewer`. On creation, active is true and both times use server time. Ledger, UID and join time never change. Inactivation keeps the document reserved. |
| `inviteAttempts/{U}` | `code: string`, `at: timestamp` | Only the latest candidate is stored. The verified caller can write only their own ticket, using server time and a minimum 60-second interval. No deletes. |
| `inviteCodes/{C}` | `ledger_id: string`, `created_by: string`, `created_at: timestamp`, `ttl_hours: int` | Permanent, immutable reservation. The issuing admin is the creator. Lifetime is 1, 24 or 168 hours after server creation time. The code itself is the document ID. |
| `inviteHeads/{L}` | `code: string`, `ttl_hours: int`, `updated_by: string`, `updated_at: timestamp` | Private admin pointer. Missing means never issued. Empty code with lifetime 0 means disabled. Otherwise it references the newly reserved code and mirrors its lifetime. Only one code can be current. |
| `ledgers/{L}/events/{E}` | `entry_id: string`, `base_id: string`, `kind: string`, `patch: map`, `created_by: string`, `updated_by: string`, `updated_at: timestamp` | Append only. Kind is `create`, `edit` or `delete`. Creator is inherited from the root. The authenticated writer and server time are recorded on each event. |

On all documents with `updated_by` and `updated_at` these fields must equal the acting UID and server time at write. Invite validity requires an open group, matching current pointer and server time strictly before `created_at + ttl_hours`. No scheduled cleanup is required. There is no public directory, plaintext password store, shared totals document or separate mutable entries collection.

### 5.3 Event payload and logical entry

| Patch field | Type and validation |
|---|---|
| `money` | Map with exactly `direction: string` in `credit`, `debit` and `amount_minor: int` in 1…999,999,999,999 paise. Send both together. |
| `category` | String of 1–60 characters. Free text, stored with the entry. |
| `payment_mode` | String in `cash`, `upi`, `card`, `bank`, `other`. |
| `note` | String of 0–500 characters. Empty string clears it. |
| `occurred_at` | User-specified timestamp in [1900-01-01, 2200-01-01) UTC. Default to the device's current instant at entry creation. Never order conflicts by this field. |

| Kind | ID and base constraints | Patch |
|---|---|---|
| `create` | `entry_id == E` and `base_id == ""` | All five fields |
| `edit` | Fresh E distinct from entry ID. Base points to an accepted create/edit of this entry in this ledger. | Nonempty subset of the five fields |
| `delete` | Same reference rules as edit | Empty map `{}` |

The projected entry contains the five merged fields, ledger and entry IDs, creator, root server creation time, latest effective actor and timestamp, current base ID and deletion state. A tombstoned projection uses the greatest delete for its audit summary. Retain every event for history. Pending time estimates and outbox state are local only.

### 5.4 Query and index contract

| Screen or operation | Authorized query | Required index |
|---|---|---|
| My books | `memberships.where('uid', isEqualTo: currentUid)`. Filter active locally, then get known ledger paths. | Automatic collection single-field `uid` |
| Admin roster | `memberships.where('ledger_id', isEqualTo: L)` | Automatic collection single-field `ledger_id` |
| Book replica | Listen to the direct `ledgers/{L}/events` collection. No limit, filters or collection-group scan. | Built-in document key |
| Invite, membership checks and audit recovery | Exact document IDs only, subject to Rules | Built-in document key |
| Search, history, amounts and reporting | Local database queries over the replica and projection | Local indexes by account, ledger, entry, occurrence time and outbox status |

No Firestore composite indexes are required for v1. Disable single-field indexing of the events `patch` map and the `code` fields in invite heads and attempts. Keep membership indexes enabled. Query constraints are part of the security contract.

## 6. Acceptance evidence and references

The engineering plan supplies the rules, index file, emulator suite and six milestone gates. A release requires that suite, domain replay tests, real Android/iOS offline recovery tests and a documented quota estimate. An emulator pass alone cannot certify native persistence, app suspension or production billing.

- [Firestore quotas and paid-only features](https://firebase.google.com/docs/firestore/quotas)
- [Firestore offline behavior](https://firebase.google.com/docs/firestore/manage-data/enable-offline)
- [Firebase Authentication limits](https://firebase.google.com/docs/auth/limits)
- [Cloud Functions deployment plan requirement](https://firebase.google.com/docs/functions/get-started)
- [Firestore query authorization](https://firebase.google.com/docs/firestore/security/rules-query)
- [App Check capabilities and limits](https://firebase.google.com/docs/app-check)

