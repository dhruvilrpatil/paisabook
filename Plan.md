# PaisaBook — Technical architecture and execution plan

**Version 1.0 · Companion to SRS.md · Android and iOS · Spark only**

## 1. Architecture decision

Choose **Flutter with Dart, FlutterFire, Riverpod and Drift**. Keep the accounting engine in a pure Dart package. Mobile Firestore supplies persistent caching, queued writes, server acknowledgements and real-time snapshots. Drift keeps the complete downloaded books, recoverable local intentions and deterministic projections the product needs beyond the SDK cache.

| Decision | Reason |
|---|---|
| Flutter over React Native | Both can use native Firebase SDKs. Flutter fits this project because the team can use one typed Dart model for widgets, serialization, background reduction and database tests. Money fits a native Dart integer per event, with `BigInt` for totals. React Native with native Firebase is viable, but would add a second implementation choice for exact integer serialization and native database bindings. Neither framework resolves edit conflicts automatically. |
| `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_app_check` | Use verified email/password, Standard edition Firestore in Native mode, server Rules and mobile attestation. Configure persistence before any Firestore use. No deployed functions, cron workers or subscription dependencies. |
| `flutter_riverpod` and `go_router` | Scope repositories to Auth UID, route guards to verified sessions and screens to one derived stream. Cancel listeners on disposal, sign-out and ledger switches. |
| `drift` and an encrypted native SQLite build | A transaction can save the intention, update the local entry and recalculate the visible totals together. Keep the key in platform-backed secure storage. Verify encryption with a wrong-key test on both OSes. |
| `intl`, immutable Dart values and unit tests | Parse and format INR at the boundary. Keep conflict decisions independent of language, locale, device clock, widget lifecycle and stream arrival order. |

The design assumes one permanent admin per ledger, an INR-only launch, viewer-first admission, and a pilot with modest event histories. The product uses one group per shared book. Supporting a group spanning multiple books would require a separate access boundary.

### 1.1 Repository layout

```text
paisabook/
  SRS.md
  Plan.md
  Execution_Prompt.md
  PROGRESS.md
  pubspec.yaml
  pubspec.lock
  android/
  ios/
  lib/
    main.dart
    bootstrap/         Firebase setup, environment selection, app lifecycle
    app/               router, theme, account scope, lock screen
    domain/            money, event types, pure reducer, totals, conflicts
    data/
      local/           encrypted Drift tables, migrations, projections
      remote/          Firestore paths, converters, server transactions
      repositories/    auth, ledgers, members, invites, entries
    sync/              outbox worker, acknowledgements, status, recovery
    features/
      auth/
      books/
      members/
      invites/
      entries/
      history/
      sync_status/
  test/                unit, repository, migration and widget tests
  integration_test/    mobile offline, account isolation and lifecycle tests
  firebase.json
  firestore.rules
  firestore.indexes.json
  package.json
  package-lock.json
  rules_test/
    paisabook.cjs
  docs/                ADRs, QA evidence, data handling, rollout, rollback
```

Use one Firebase project per environment where provisioned. Local tests target `demo-paisabook` only. Separate debug and release configuration. No production fallback when a debug emulator is unreachable. Commit lockfiles and document actual SDK versions.

### 1.2 Local storage contract

The app owns a separate encrypted database per UID. Include project/database identity in the namespace. All row keys below are scoped to that namespace. Never use a shared unpartitioned persistence layer for application projections.

| Local table | Key and minimum content |
|---|---|
| `books` | Ledger ID, metadata, last confirmed role and active state, archive flag, complete-download flag, last server freshness time. |
| `accepted_events` | Unique (ledger ID, operation ID), complete immutable payload, seconds and nanoseconds retained, index on ledger ID and entry ID. |
| `outbox` | Unique (ledger ID, operation ID), monotonically increasing local sequence, original UID, base ID, canonical payload excluding server transform, state, attempts, next retry, error class. Index on state and sequence. |
| `entry_views` | Unique (ledger ID, entry ID), effective values, winning operation per field, latest base, deleted flag, pending count. Index by ledger ID, occurrence time and entry ID. |
| `book_totals` | Ledger ID, confirmed and provisional sums stored as decimal integer strings, replica generation. Rebuildable from events. Never sent to Firestore. |

Run Drift on a background isolate. Keep raw user input sealed if conversion or storage fails. Test schema migration from the prior version with queued writes. The native Firestore cache is separate from Drift encryption. Apply OS file protection and backup exclusions, lock financial screens on account changes, and avoid rendering native cached data directly. Consider a device authentication gate for shared phones.

## 2. Online control operations

Use online Firestore transactions for administrative actions. Require server acknowledgement before showing success. A transaction callback may execute again, so generate identifiers before it and perform UI side effects after completion. Never use a read-dependent Firestore transaction for an offline entry.

### 2.1 Sessions, book creation and membership

1. Register with email/password, verify the address, reload the Firebase user and refresh the token. Listen to session and token changes. Lock the prior UID scope before opening the next.
2. Discover books using the caller's UID-constrained membership query. Only display active books. Read each known ledger ID directly. Admins load their roster with a separate ledger-constrained membership query. A global ledger scan is denied.
3. Create the ledger and owner membership together using the same L, authenticated UID and server timestamp transforms. Avoid pre-reading a new protected ledger document. Rules cross-check the pair with `getAfter`. On an ambiguous network outcome, reconcile by membership and the original L before creating another ledger.
4. The owner changes `role` or `active` plus both audit fields on a non-owner membership. Suspension preserves the row. Re-enable explicitly as viewer unless an editor role is deliberately chosen. Do not allow self-promotion, ownership changes or owner removal.
5. To archive, read the ledger and its head as owner, then clear any nonempty pointer and set `archived = true` with audit fields in the same transaction. The previously open group permits clearing the head. Reopening changes only the book and its audit fields. Personal books have no head.

### 2.2 Invite protocol with a server-enforced cooldown

A denied read cannot increment a counter in Rules. **Commit the proposed code before looking it up.** A bad guess then consumes the same cooldown as a valid one. All code checks use the last committed ticket. A user cannot substitute a different code during the check.

1. Generate eight independent symbols with `Random.secure().nextInt(32)` over `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`. This is a 40-bit space. For manual input trim and uppercase, then reject characters outside that alphabet. Never log candidate codes.
2. In a separate online operation, set `inviteAttempts/{uid}` to the normalized code and a server timestamp. Wait for success. The previous timestamp must be at least 60 seconds old. If an identical fresh ticket already exists, reuse it for that candidate. A ticket remains valid for 120 seconds unless replaced. A countdown is advisory.
3. **Issue or rotate.** The owner reads the group and owner-only head in a transaction, checks the version they intended to replace, then writes the fresh reservation and matching head atomically. Do not pre-read the missing reservation. Rules require a previously unused ID, the same group, the same lifetime and a valid ticket. On failure, confirm the current head and role. If still eligible and a collision is suspected, generate a fresh candidate after cooldown. Never overwrite a reservation. Check for stale UI if two owner devices rotate simultaneously.
4. **Join.** Fetch the exact reservation with a server read using the bound candidate. Read the target ledger ID from it. Check the caller's own membership list for an existing membership. For a new user, re-read the reservation inside an online transaction and write only `memberships/{L}_{uid}` as an active viewer. Rules independently revalidate the current ticket, pointer, group, expiry and target at commit. No raw code goes in the membership. A duplicate join resolves to the existing book if active. A suspended membership requires the owner.
5. **Expire.** Write the disabled head with empty code and lifetime zero. Natural expiry uses the reservation's server time plus its lifetime. Expired IDs remain reserved. Only the owner can read the head. Never expose a code through a ledger document or searchable collection.
6. Use one neutral invalid-code message for missing, disabled, expired and mismatched codes. Distinguish network failures and the caller's own cooldown. An issued code reveals the group ID and issuing UID to the ticket holder. Treat it as a bearer invitation and keep the default lifetime short.

The same ticket requirement covers reservation attempts so an admin cannot freely test code availability by trying to create codes. The rule limits **different candidates per verified UID**. It cannot enforce an IP-wide cap, prevent account farming or meter repeated reads of the same candidate. Enable App Check with Play Integrity and App Attest or an appropriate supported Apple fallback after testing real builds. Monitor abuse and disable invitations if required. Stronger global controls require a separately trusted service and a revised operating plan.


## 3. Offline data flow and concurrency

### 3.1 Bootstrap a ledger

1. In a verified UID scope, attach the caller's membership stream and observe the open book. On confirmed loss of access, stop displaying the ledger immediately. Never unlock a previously revoked replica based on an older cache event.
2. Maintain **one shared unfiltered events listener per open book**, with `snapshots(includeMetadataChanges: true)`. Send its results through the repository. SDK events containing pending writes are local echoes. Keep the outbox as the single source of pending UI state.
3. For initial hydration, stage a complete server-backed snapshot with `isFromCache == false` and no pending writes. Validate identities, schema and parent references. Build views and totals, then commit the replica and ready flag atomically. Never use a limited page, a cache miss or a partial load as the complete balance.
4. For subsequent snapshots, upsert newly confirmed events by ID. Reconcile a full server-backed snapshot on restart or reattachment, including when only metadata changed. Do not discard known events just because a cache-only snapshot is smaller. A missing committed event in a complete snapshot triggers an integrity check. Keep the last verified projection labeled stale until repaired.
5. Unsubscribe when leaving a book. Use one-shot recovery reads for unresolved writes to closed books. A closed book shows its last known freshness and refreshes on reopening. Every connected device viewing the same book gets its own live listener. Background execution depends on the OS.

### 3.2 Lifecycle of one offline save

| Step | Durable state | Implementation |
|---|---|---|
| 1. Validate | No mutation yet | Confirm the last-known writable role, open ledger and complete replica. Check decimal input and patch shape. Freeze the user's diff against the view they edited. Disable repeated submit for this form action. |
| 2. Identify | `queued` | Generate a 128-bit random operation ID once. For creates it is the entry ID. For edits/deletes select the latest visible create/edit ID as base, including an earlier local operation. Preserve the original creator and current actor. |
| 3. Save locally | `queued` | In one Drift transaction append the canonical intention and sequence, update the provisional entry and apply the balance delta. Show “Saved on this device” only after commit. Disk-full or key errors keep the form recoverable. |
| 4. Dispatch | `submitted` | A single worker per UID persists submitted state before sending. Use `events.doc(opId).set(payloadWithServerTimestamp)` without merge. The SDK can enqueue offline. Observe the future asynchronously. Never block UI completion on it. Limit concurrent independent entries, initially four. |
| 5. Sequence | `queued` or `submitted` | Allow one unresolved write per entry. Children stay in Drift until their parent is confirmed. Rules use `get` for the base, so an edit must not be sent in the same batch as its new root. Never drop a queued edit just because a later local delete exists. |
| 6. Confirm | `accepted` | Match a committed server event by path and canonical payload. Upsert it, remove its pending overlay, recompute the affected entry and retire the outbox row atomically. Only then release children. A listener may beat the write future. |
| 7. Recover | `retry_wait`, `blocked` or `rejected` | Classify failures as below. Keep original data and IDs across process restarts, account transitions and repeated callbacks. |

**Idempotency contract.** Firestore permits creation of an event exactly once. A duplicate set is an update and Rules deny it. On uncertain delivery, wait for the local SDK's previous mutations to settle when online, then resolve each outstanding ID using the server listener or `GetOptions(source: Source.server)`. Compare entry, base, kind, patch, original creator and acting UID. Normalize timestamps in the payload to Firestore precision before first persistence. The generated audit timestamp is excluded from the expected payload comparison and must exist on the accepted event.

- A matching server document is success, including after a duplicate-write denial. A mismatched document is an integrity error. Never overwrite it or silently mint a new ID.
- A confirmed absent document with a transient failure can be retried under the original ID. An unreachable, cached or permission-denied read does not prove absence.
- An unresolved SDK future can remain pending while offline. Do not race it with a second dispatcher. On startup, recover submitted rows even when the crash occurred between the local state transition and the SDK call. `waitForPendingWrites()` is a drain signal, never proof that each write succeeded.
- Retry unavailable, deadline and transport failures with exponential backoff, full jitter and a normal cap of 60 seconds. Back off more aggressively on quota pressure. Recheck on foreground or connectivity return. Refresh expired authentication once, then require reauthentication if needed.
- For an authorization failure, reconcile membership and check for an already accepted operation if allowed. If read access is unavailable, seal the unresolved intention and stop sending. A confirmed rejection removes its effect and blocks dependent drafts. Correcting a rejected change is a deliberate new action.
- On UID change, stop the worker and subscriptions, discard in-memory financial state and isolate the old store. Never replay a sealed operation under a different UID. Reconcile pending native writes before any cache reset. Do not call `clearPersistence()` as a routine sign-out mechanism.
- A server-confirmed suspension locks and purges the app's shared replica according to the device policy. Preserve only the user's protected pending input for recovery. Cached information already delivered to an offline device cannot be remotely erased by Rules.

### 3.3 Deterministic projection

For each ledger, deduplicate by operation ID. Partition by entry ID. Reject impossible cross-entry links and quarantine incomplete histories. For each entry, seed every field from the root exactly once. Sort confirmed **edits** ascending by `(updated_at.seconds, updated_at.nanoseconds, op_id)`, comparing lowercase hexadecimal IDs lexicographically. Apply only the keys present in each patch. The last patch touching a key wins. Treat the pair `money.direction` and `money.amount_minor` as one value.

After merging, any accepted delete permanently hides the entry, including when a stale sibling edit reaches the server later. Keep all sibling edits and tombstones in the audit view. Show the latest winning change for each field. Flag competing edits from the same base and edits suppressed by deletion. A user's offline edit may win by arriving late. Explain this in history and allow an explicit corrective edit. A deleted entry can only be copied into a new root.

For provisional display, overlay eligible unconfirmed operations in local sequence after accepted edits, excluding IDs already confirmed. Apply the same delete rule across both sets. No estimated server time or phone clock participates in confirmed ordering. The live entry's base for the next edit is the last effective edit or the creation ID if unedited. Local pending successors reference the previous queued version.

```text
contribution(entry)
  if missing or deleted       return (0, 0)
  if money.direction = credit return (money.amount_minor, 0)
  otherwise                   return (0, money.amount_minor)

on changed entry IDs, inside one local transaction
  for each distinct entry ID
    before = contribution(previous projection)
    after  = contribution(reduce(all events for this entry))
    income  = income  - before.income  + after.income
    expense = expense - before.expense + after.expense
  net = income - expense
  persist projections, sums and reconciliation state together
```

Use the same function for confirmed and provisional projections. Parse `"12.3"` as `12 × 100 + 30`. Reject a third fractional digit, invalid separators and exponent notation before conversion. Store each validated amount as a Firestore integer. Use Dart `BigInt` for aggregation and decimal-string SQLite storage for totals. Never pass through `double`, sum all event amounts, increment a remote balance or subtract a tombstoned entry twice.

### 3.4 Worked multi-device test

An admin A and editor B sync the opening state. Both go offline before each round. Viewer C stays online. Each row starts from the preceding confirmed state.

| Round and reconnection order | Income | Expense | Balance |
|---|---:|---:|---:|
| Open with ₹1,000 credit and ₹200 debit | ₹1,000.00 | ₹200.00 | ₹800.00 |
| B adds ₹500 credit and changes the debit note to “Lunch”. A adds ₹75.50 debit and changes the original debit to ₹250. B connects first. | ₹1,500.00 | ₹325.50 | ₹1,174.50 |
| A changes the original debit to ₹260, then B's competing ₹300 patch wins the server order. | ₹1,500.00 | ₹375.50 | ₹1,124.50 |
| A deletes the original debit. B's delayed edit to ₹400 arrives last. | ₹1,500.00 | ₹75.50 | ₹1,424.50 |

“Lunch” survives the first two rounds. The final history includes the ₹400 edit. The deleted debit contributes zero. Replay reordered duplicates and verify all three clients produce the same amounts.

### 3.5 Status indicators

| Display | Trigger and action |
|---|---|
| Connect to download | No complete replica. Show progress on first online load. |
| Offline · last synced at … | Cached snapshot or unavailable service with a complete replica. Indicate possible staleness even if network connectivity appears available. |
| Saved on this device · N pending | Count outbox operations once, including children waiting for a parent. Display provisional totals and allow inspection of the last confirmed totals. |
| Syncing | Reconnection, in-flight writes or a pending reconciliation. Observe both snapshot-level and document-level `hasPendingWrites`. |
| Needs attention | Authentication, access, quota, validation, disk or integrity issue. Expose the relevant recovery action. Access denial takes priority over displaying any ledger data. |
| Synced · time | Current server-backed snapshot, no pending SDK writes for the book, no outstanding or failed drafts, projection committed and active membership confirmed. |

Connection APIs are hints. A cache-only snapshot can occur while a connection is being established. Prefer “Cached · checking connection” until disconnection is known. Display pending count separately from connection state.


## 4. Firestore policy and configuration

The following complete files target an empty v1 database. For an existing project, inventory legacy paths, remove conflicting broad grants and migrate before rollout. Client SDKs are subject to these Rules. Trusted Admin SDKs bypass them and must be restricted through IAM. Every grant below relies on the verified email claim.

Use only the operation groups specified here. A create reads membership and ledger, and a child event also reads its base. An invite issue checks the ticket, book, reservation and head. These requests stay within 10 dependent access calls per operation and 20 per atomic group. Do not batch unrelated ledger changes. Recheck these budgets when changing Rules.

### 4.1 `firestore.rules`

```rules
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    function uid() { return request.auth.uid; }
    function verified() {
      return request.auth != null && request.auth.token.email_verified == true;
    }
    function id(x) { return x is string && x.matches('^[0-9a-f]{32}$'); }
    function code(x) { return x is string && x.matches('^[A-HJ-NP-Z2-9]{8}$'); }
    function exact(m, names) {
      return m.keys().hasAll(names) && m.keys().hasOnly(names);
    }
    function audit(d) {
      return d.updated_by == uid() && d.updated_at == request.time;
    }
    function book(l) { return /databases/$(database)/documents/ledgers/$(l); }
    function member(l, u) {
      let k = l + '_' + u;
      return /databases/$(database)/documents/memberships/$(k);
    }
    function head(l) { return /databases/$(database)/documents/inviteHeads/$(l); }
    function invite(c) { return /databases/$(database)/documents/inviteCodes/$(c); }
    function attempt() { return /databases/$(database)/documents/inviteAttempts/$(uid()); }
    function event(l, e) {
      return /databases/$(database)/documents/ledgers/$(l)/events/$(e);
    }
    function owner(l) { return get(book(l)).data.owner_uid == uid(); }
    function openGroup(l) {
      let b = get(book(l)).data;
      return b.kind == 'group' && b.archived == false;
    }
    function canRead(l) { return get(member(l, uid())).data.active == true; }
    function canWrite(l) {
      let m = get(member(l, uid())).data;
      return m.active == true && m.role in ['admin', 'editor']
        && get(book(l)).data.archived == false;
    }
    function validBook(d) {
      return exact(d, ['owner_uid','kind','name','currency','archived',
                       'created_at','updated_at','updated_by'])
        && d.kind in ['personal','group'] && d.currency == 'INR'
        && d.name is string && d.name.size() >= 1 && d.name.size() <= 80
        && d.archived is bool && audit(d);
    }
    match /ledgers/{l} {
      allow get: if verified() && canRead(l);
      allow create: if verified() && id(l) && validBook(request.resource.data)
        && request.resource.data.owner_uid == uid()
        && request.resource.data.archived == false
        && request.resource.data.created_at == request.time
        && getAfter(member(l, uid())).data.role == 'admin';
      allow update: if verified() && resource.data.owner_uid == uid()
        && validBook(request.resource.data)
        && request.resource.data.diff(resource.data).affectedKeys()
             .hasOnly(['name','archived','updated_at','updated_by'])
        && (!request.resource.data.archived || !existsAfter(head(l))
            || getAfter(head(l)).data.code == '');
    }

    // Pay for one candidate in a separate, committed write. Never use
    // getAfter for this gate. It also gates code collision checks.
    function ticket(c) {
      let a = get(attempt()).data;
      return a.code == c
        && request.time < a.at + duration.value(120, 's');
    }
    function validAttempt(u, d) {
      return verified() && u == uid() && exact(d, ['code','at'])
        && code(d.code) && d.at == request.time;
    }
    match /inviteAttempts/{u} {
      allow get: if verified() && uid() == u;
      allow create: if validAttempt(u, request.resource.data);
      allow update: if validAttempt(u, request.resource.data)
        && request.time >= resource.data.at + duration.value(60, 's');
    }
    function live(c, d) {
      return get(head(d.ledger_id)).data.code == c && openGroup(d.ledger_id)
        && request.time < d.created_at + duration.value(d.ttl_hours, 'h');
    }
    function validHead(l, d) {
      return exact(d, ['code','ttl_hours','updated_at','updated_by']) && audit(d)
        && d.ttl_hours is int
        && ((d.code == '' && d.ttl_hours == 0)
          || (code(d.code) && d.ttl_hours in [1,24,168] && ticket(d.code)
            && !exists(invite(d.code))
            && getAfter(invite(d.code)).data.ledger_id == l
            && getAfter(invite(d.code)).data.ttl_hours == d.ttl_hours));
    }
    match /inviteHeads/{l} {
      allow get: if verified() && owner(l);
      allow create, update: if verified() && owner(l) && openGroup(l)
        && validHead(l, request.resource.data);
    }
    function validInvite(c, d) {
      return exact(d, ['ledger_id','created_by','created_at','ttl_hours'])
        && id(d.ledger_id) && d.created_by == uid() && d.created_at == request.time
        && d.ttl_hours is int && d.ttl_hours in [1,24,168]
        && owner(d.ledger_id) && openGroup(d.ledger_id)
        && getAfter(head(d.ledger_id)).data.code == c;
    }
    match /inviteCodes/{c} {
      allow get: if verified() && code(c) && ticket(c) && live(c, resource.data);
      allow create: if verified() && code(c) && ticket(c)
        && validInvite(c, request.resource.data);
    }

    function joining(l) {
      let c = get(attempt()).data.code;
      let d = get(invite(c)).data;
      return ticket(c) && d.ledger_id == l && live(c, d);
    }
    function newMember(k, d) {
      return exact(d, ['ledger_id','uid','role','active','joined_at','updated_at','updated_by'])
        && id(d.ledger_id) && k == d.ledger_id + '_' + uid() && d.uid == uid()
        && d.active == true && d.joined_at == request.time && audit(d)
        && ((d.role == 'admin' && !exists(book(d.ledger_id))
             && getAfter(book(d.ledger_id)).data.owner_uid == uid())
          || (d.role == 'viewer' && joining(d.ledger_id)));
    }
    match /memberships/{k} {
      allow get, list: if verified() && (resource.data.uid == uid()
        || owner(resource.data.ledger_id));
      allow create: if verified() && newMember(k, request.resource.data);
      allow update: if verified() && owner(resource.data.ledger_id)
        && openGroup(resource.data.ledger_id) && resource.data.uid != uid()
        && request.resource.data.diff(resource.data).affectedKeys()
             .hasOnly(['role','active','updated_at','updated_by'])
        && request.resource.data.role in ['editor','viewer']
        && request.resource.data.active is bool && audit(request.resource.data);
    }

    function validMoney(m) {
      return m is map && exact(m, ['direction','amount_minor'])
        && m.direction in ['credit','debit'] && m.amount_minor is int
        && m.amount_minor > 0 && m.amount_minor <= 999999999999;
    }
    function validPatch(p, full) {
      let fields = ['money','category','payment_mode','note','occurred_at'];
      return p is map && p.keys().hasOnly(fields) && p.keys().size() > 0
        && (!full || p.keys().hasAll(fields))
        && (!('money' in p) || validMoney(p.money))
        && (!('category' in p) || (p.category is string
             && p.category.size() >= 1 && p.category.size() <= 60))
        && (!('payment_mode' in p) || p.payment_mode in ['cash','upi','card','bank','other'])
        && (!('note' in p) || (p.note is string && p.note.size() <= 500))
        && (!('occurred_at' in p) || (p.occurred_at is timestamp
             && p.occurred_at >= timestamp.date(1900,1,1)
             && p.occurred_at < timestamp.date(2200,1,1)));
    }
    function validBase(l, d) {
      let b = get(event(l, d.base_id)).data;
      return b.entry_id == d.entry_id && b.created_by == d.created_by
        && b.kind in ['create','edit'];
    }
    function validEvent(l, e, d) {
      return exact(d, ['entry_id','base_id','kind','patch','created_by','updated_by','updated_at'])
        && id(e) && id(d.entry_id) && audit(d)
        && ((d.kind == 'create' && e == d.entry_id && d.base_id == ''
             && d.created_by == uid() && validPatch(d.patch, true))
          || (id(d.base_id) && d.entry_id != e && validBase(l, d)
             && ((d.kind == 'edit' && validPatch(d.patch, false))
               || (d.kind == 'delete' && d.patch is map && d.patch.keys().size() == 0))));
    }
    match /ledgers/{l}/events/{e} {
      allow get, list: if verified() && canRead(l);
      allow create: if verified() && canWrite(l) && validEvent(l, e, request.resource.data);
    }
    // No other access is granted. In particular, no client hard deletes.
  }
}
```

### 4.2 `firestore.indexes.json`

```json
{
  "indexes": [],
  "fieldOverrides": [
    {"collectionGroup":"events","fieldPath":"patch","indexes":[]},
    {"collectionGroup":"inviteAttempts","fieldPath":"code","indexes":[]},
    {"collectionGroup":"inviteHeads","fieldPath":"code","indexes":[]}
  ]
}
```

### 4.3 `firebase.json`

```json
{
  "firestore": {
    "rules": "firestore.rules",
    "indexes": "firestore.indexes.json"
  },
  "emulators": {
    "auth": { "host": "127.0.0.1", "port": 9099 },
    "firestore": { "host": "127.0.0.1", "port": 8484 },
    "ui": { "enabled": false }
  }
}
```

Use an Android emulator's host bridge or a local device tunnel as appropriate. The iOS simulator can use host loopback. Keep the emulators isolated from public networks. Never let a test fall back to the default live project.

## 5. Development roadmap

Each milestone ends in a separate evidence report. Keep a known-good local checkpoint and the preceding test suites green. Code changes and local validation do not require a cloud deployment.

### Milestone 1 — Bootstrap and safety boundaries

**Covers NFR-5, NFR-7 and NFR-10 foundations.**

- [ ] Inspect the repository and current toolchain first. Scaffold only missing Flutter Android/iOS components. Keep application IDs configurable and isolate emulator, staging and release settings.
- [ ] Pin compatible Flutter, Dart, FlutterFire, Drift, Riverpod, Node, Firebase CLI and Java versions. Record the tested combination. Install the local test harness in Appendix A.
- [ ] Add fail-closed emulator wiring, a deny-all starting policy until the final Rules are installed, Auth routing, an empty ledger screen and account-scoped dependency injection.
- [ ] Implement encrypted store opening, migration scaffolding and sanitized logging. Set up CI for formatting, analysis, unit and widget tests. Record the design assumptions.
- [ ] **Gate** — start both emulators, show anonymous access is denied, run SQLite wrong-key and initialization tests, smoke-test the app and confirm release configuration cannot target emulators. Record any platform verification unavailable on this host.

### Milestone 2 — Authentication and books

**Covers FR-1–4 and FR-8, NFR-5 and NFR-7.**

- [ ] Install the complete v1 policy and index definitions before enabling client writes. Run Appendix A as a baseline. Keep invitation and entry screens disabled until their milestones.
- [ ] Implement registration, email verification, token refresh, session restoration, reset, lock, sign-out and UID isolation. Use the Auth emulator's verification flow.
- [ ] Create an atomic ledger/admin pair, list only the caller's memberships and support rename, archive and reopen. Add roster management with seeded members.
- [ ] **Gate** — verify an unverified account, two unrelated owners, personal privacy, owner immutability, partial batch denial, archive restrictions and account-switch isolation. Test the actual client query shapes against Rules.

### Milestone 3 — Invitations and authorization

**Covers FR-5–8, NFR-5–6.**

- [ ] Implement secure generation, input normalization, server ticket, countdown, lookup, owner-only code display, viewer-first join, explicit revoke, rotation and validity display.
- [ ] Complete promotion, demotion, suspension and restoration. Enforce UI permissions while retaining server checks. Configure real App Check providers behind environment-specific settings.
- [ ] Extend Appendix A with simultaneous reservations, two-device rotations, a role change during join, expiry boundary, batched bypass and replay after suspension.
- [ ] **Gate** — repeat tests as unauthenticated, unverified, nonmember, owner, editor, viewer and suspended user. Ensure invalid-code errors reveal no ledger details and no code is present in logs.

### Milestone 4 — Entry CRUD and balances

**Covers FR-9–12, FR-15 and FR-18, NFR-1, NFR-4 and NFR-9.**

- [ ] Implement integer parsing, amount and time validation, category and payment controls, create/edit/delete intents and history. A second tap on a pending form must not generate a second operation ID.
- [ ] Implement the pure Dart reducer, per-field winner provenance, tombstone logic, aggregate deltas, full rebuild and local filters. Store one durable pending operation per user action.
- [ ] Build ledger screen, transaction detail, conflict history, signed net balance, filtered subtotals and accessible empty/error states.
- [ ] **Gate** — pass the worked example, at least 1,000 seeded reorderings, ties resolved by ID, amount/direction replacement, duplicate retries, time-zone boundaries, invalid paise and overflow tests. Compare incremental results with full replay after each change.

### Milestone 5 — Offline sync and recovery

**Covers FR-2 and FR-13–18, NFR-1–4, NFR-7 and NFR-10.**

- [ ] Wire full hydration, pending indicators, durable outbox, parent ordering, snapshot metadata, reconnect retries, failure recovery and access-loss handling.
- [ ] Use two independent mobile app installations and a third viewer. Load a shared ledger, disconnect writers, perform the worked example and reconnect in both orders. Verify all projections and the exact event count.
- [ ] Force-close between local commit and SDK submission, during an offline write, and after server acceptance before local acknowledgement. Test long offline intervals, eviction, device clock skew, token refresh, listener interruption, quota errors, low disk and an offline role downgrade.
- [ ] **Gate** — run the SRS durability cycles, compare every device to the independent replay oracle, verify no cache-only synced badge, and record Android and iOS evidence. The Node emulator suite cannot substitute for mobile cold starts.

### Milestone 6 — Release and Spark operating budget

**Covers all requirements, especially NFR-1–2 and NFR-5–10.**

- [ ] Re-run the entire suite and measure p95 timings, listener counts, bytes, reads, dependent reads, writes, storage growth and retries at the intended pilot load. Compare with Section 6.
- [ ] Verify production IDs, App Check enforcement readiness, IAM scope, privacy copy, disabled debug providers, app lock, large text, screen-reader labels and real device sign-out. Check the current store requirements for account deletion and plan ownership/data retention before publication.
- [ ] Build Android App Bundle and iOS release artifacts where signing and toolchains are available. Rehearse a staged rollout with an earlier compatible binary, previous secure Rules and preserved outbox. Never roll back to permissive Rules.
- [ ] **Gate** — produce a release report with test evidence, quota headroom, outstanding risks, rollback commands and a go/no-go decision. Any missing mandatory platform evidence blocks a release-ready claim. Deployment, billing changes and store publication require explicit authorization.

## 6. Capacity and quotas

The initial design trades a complete, auditable replica for additional reads when opening a book. The projection is paged locally. Never limit the event listener to the latest page and treat it as a balance. Native persistence may reduce repeated downloads. After a disconnection exceeding 30 minutes, budget for a fresh query. Include rules-dependent reads, listener re-evaluations, minimum query reads and failed requests in estimates.

| Illustrative daily load across the project | Calculation | Estimated reads |
|---|---:|---:|
| New or long-reconnected book snapshots | 20 × 750 events | 15,000 |
| New events delivered to active listeners | 600 × 4 listeners | 2,400 |
| Approximate membership checks on those deliveries | 2,400 × 1 | 2,400 |
| Event authorization reads | 600 × up to 3 | 1,800 |
| Other reads, control operations and retry allowance | Assumed | 4,000 |
| **Estimated total** | **51.2% of 50,000** | **25,600** |

600 appended events and 150 other writes use roughly 750 writes, or 3.75% of 20,000. One book creation costs two writes, one successful issue costs three including its ticket, a fresh join costs two including its ticket and a logical delete costs one write. This is an example workload. Verify actual use on the Firebase console. The emulator does not model bills.

- Reuse active subscriptions and the local projection. Avoid a listener per entry, per list cell, per total or per historical page. Stop unused subscriptions and keep the roster on demand.
- At 2,000 events each, 20 full downloads alone cost 40,000 reads. That exceeds the pilot budget. Reduce new onboarding or concurrent open books, measure operational usage and plan a verified partitioned replica or trusted compaction design before expanding. Do not truncate audit history.
- Check daily operations, stored data including indexes, and outbound bytes separately. Immutable reservations and events accumulate. At the 70% planning threshold, review growth and reduce nonessential reads. Preserve locally accepted work and label stale views during throttling.
- No scheduled ping, managed backup, TTL deletion or paid backend is assumed. Document recovery limits. If longer-term retention or stronger anti-abuse controls require a service change, obtain a product decision before implementation.

## Appendix A. Runnable Rules and concurrency tests

Create `rules_test/paisabook.cjs` from the JavaScript block below. Run from the repository root with the three Firebase files from Section 4. Use a project-local Node package and committed lockfile. If a package manifest already exists, merge dependencies. The following commands show a fresh setup. The test executes only against the local demo database and clears its contents.

```bash
npm init -y
npm install --save-dev --save-exact firebase-tools@16.0.1 firebase@13.5.1 @firebase/rules-unit-testing@6.0.0
npx firebase emulators:exec --only firestore --project demo-paisabook "node rules_test/paisabook.cjs"
```

The reference run used Node 24, Java 25, Firestore emulator 1.23.0 and the versions above. Expected baseline is `PASSED 134`. The suite uses mocked Auth claims for Rules testing, controlled server-time fixtures for expiry, and two network-disabled JavaScript clients with an online viewer. The independent replay function covers the worked example. Also test actual Auth, native on-disk persistence, app termination, Drift and the Dart reducer separately.

### `rules_test/paisabook.cjs`

```javascript
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  doc,
  setDoc,
  getDocFromServer,
  query,
  where,
  collection,
  updateDoc,
  writeBatch,
  getDocsFromServer,
  deleteDoc,
  serverTimestamp,
  Timestamp,
  setLogLevel,
} = require('firebase/firestore');
const fs = require('node:fs');
const assert = require('node:assert/strict');
setLogLevel('silent');
let passed = 0,
  env;
async function check(name, fn) {
  process.stdout.write(name + ' ... ');
  await fn;
  passed++;
  console.log('PASS');
}
const yes = (n, p) => check(n, assertSucceeds(p));
const no = (n, p) => check(n, assertFails(p));
async function run() {
  const [host, port] = process.env.FIRESTORE_EMULATOR_HOST.split(':');
  assert.ok(['localhost', '127.0.0.1'].includes(host));
  env = await initializeTestEnvironment({
    projectId: 'demo-paisabook',
    firestore: { host, port: Number(port), rules: fs.readFileSync('firestore.rules', 'utf8') },
  });
  await env.clearFirestore();
  const db = (u, v = true) => env.authenticatedContext(u, { email_verified: v }).firestore();
  const a = db('a'),
    b = db('b'),
    c = db('c'),
    d = db('d'),
    x = db('x'),
    un = db('g', false),
    anon = env.unauthenticatedContext().firestore();
  const id = (n) => n.toString(16).padStart(32, '0'),
    l = id(1),
    p = id(2),
    m = id(3),
    C = 'A2345XYZ',
    D = 'J8PQRST2';
  const t = serverTimestamp(),
    rt = (u) => ({ updated_by: u, updated_at: t });
  const L = (w, i = l) => doc(w, 'ledgers', i),
    M = (w, u, i = l) => doc(w, 'memberships', i + '_' + u),
    A = (w, u) => doc(w, 'inviteAttempts', u);
  const H = (w, i = l) => doc(w, 'inviteHeads', i),
    I = (w, k = C) => doc(w, 'inviteCodes', k);
  const E = (w, n, i = l) => doc(w, 'ledgers', i, 'events', id(n));
  const book = (u, kind = 'group') => ({
    kind,
    owner_uid: u,
    name: 'Trip',
    currency: 'INR',
    archived: false,
    created_at: t,
    ...rt(u),
  });
  const mem = (u, role = 'viewer', i = l) => ({
    role,
    uid: u,
    ledger_id: i,
    active: true,
    joined_at: t,
    ...rt(u),
  });
  const start = (w, u, i = l, k = 'group') =>
    writeBatch(w)
      .set(L(w, i), book(u, k))
      .set(M(w, u, i), mem(u, 'admin', i))
      .commit();
  const get = getDocFromServer,
    list = getDocsFromServer;
  await no('orphan ledger', setDoc(L(a), book('a')));
  await no('orphan owner', setDoc(M(a, 'a'), mem('a', 'admin')));
  await yes('group bootstrap', start(a, 'a'));
  await yes('personal bootstrap', start(a, 'a', p, 'personal'));
  await yes('second group', start(x, 'x', m));
  await no('unverified bootstrap', start(un, 'g', id(4)));
  await yes('admin read ledger', get(L(a)));
  await no('anon read', get(L(anon)));
  await no('outsider read', get(L(b)));
  await no('ledger list', list(collection(a, 'ledgers')));
  await yes('self discover', list(query(collection(a, 'memberships'), where('uid', '==', 'a'))));
  await yes('admin roster', list(query(collection(a, 'memberships'), where('ledger_id', '==', l))));
  await no('unfiltered members', list(collection(b, 'memberships')));
  await no('unchangeable owner', updateDoc(L(a), { owner_uid: 'b', ...rt('a') }));
  await no('cannot demote owner', updateDoc(M(a, 'a'), { role: 'viewer', ...rt('a') }));
  await no(
    'personal roster by non-owner',
    list(query(collection(b, 'memberships'), where('ledger_id', '==', p))),
  );
  await no('anonymous ledger list', list(collection(anon, 'ledgers')));
  await no('extra ledger counter', updateDoc(L(a), { total: 1, ...rt('a') }));
  await no('self-admin', setDoc(M(b, 'b'), mem('b', 'admin')));
  await no('self-editor', setDoc(M(b, 'b'), mem('b', 'editor')));
  await no('ungated member', setDoc(M(b, 'b'), mem('b')));
  const ticket = (k = C) => ({ code: k, at: t });
  const bindTicket = (w, u, k = C) => setDoc(A(w, u), ticket(k));
  const head = (u, k = C, ttl = 24) => ({ code: k, ttl_hours: ttl, ...rt(u) });
  const inv = (u, i = l, ttl = 24) => ({ ledger_id: i, created_by: u, created_at: t, ttl_hours: ttl });
  const issue = (w, u, k = C, i = l) =>
    writeBatch(w).set(H(w, i), head(u, k)).set(I(w, k), inv(u, i)).commit();
  const seed = (fn) => env.withSecurityRulesDisabled((ctx) => fn(ctx.firestore()));
  const old = (sec) => Timestamp.fromMillis(Date.now() - sec * 1000);
  const age = (u, sec = 65) => seed((w) => updateDoc(A(w, u), { at: old(sec) }));
  await no('issue without ticket', issue(a, 'a'));
  await no('fake time', setDoc(A(b, 'b'), { code: C, at: old(60) }));
  await no('malformed code', bindTicket(b, 'b', 'ABC01IO!'));
  await no('other user ticket', bindTicket(a, 'b'));
  await yes('admin ticket', bindTicket(a, 'a'));
  await no('personal invite', issue(a, 'a', C, p));
  await no('orphan invite', setDoc(I(a), inv('a')));
  await no('orphan pointer', setDoc(H(a), head('a')));
  await no(
    'mismatched expiry',
    writeBatch(a)
      .set(H(a), head('a'))
      .set(I(a), inv('a', l, 1))
      .commit(),
  );
  await yes('atomic issue', issue(a, 'a'));
  await no('ungated code get', get(I(b)));
  await no('invite scans', list(collection(a, 'inviteCodes')));
  await no('private head', get(H(b)));
  await yes('invalid guess charged', bindTicket(b, 'b', D));
  await no('wrong guess', get(I(b, D)));
  await no('read different code', get(I(b)));
  await no('guess rebind', bindTicket(b, 'b'));
  await no('delete limiter', deleteDoc(A(b, 'b')));
  await no('join using ledger id', setDoc(M(b, 'b'), mem('b')));
  await no('read someone else ticket', get(A(c, 'b')));
  await no('one batch bypass', writeBatch(c).set(A(c, 'c'), ticket()).set(M(c, 'c'), mem('c')).commit());
  await age('b');
  await yes('fresh ticket after cooldown', bindTicket(b, 'b'));
  await yes('active code get', get(I(b)));
  await no('join different group', setDoc(M(b, 'b', m), mem('b', 'viewer', m)));
  await no('join personal', setDoc(M(b, 'b', p), mem('b', 'viewer', p)));
  await no('join as editor', setDoc(M(b, 'b'), mem('b', 'editor')));
  await no('join as other', setDoc(M(b, 'c'), mem('c')));
  await yes('join viewer', setDoc(M(b, 'b'), mem('b')));
  await yes('viewer read', get(L(b)));
  await no('viewer roster', list(query(collection(b, 'memberships'), where('ledger_id', '==', l))));
  await no('viewer elevate', updateDoc(M(b, 'b'), { role: 'editor', ...rt('b') }));
  await no('cross-ledger admin', updateDoc(M(x, 'b'), { role: 'editor', ...rt('x') }));
  await no('viewer invite', setDoc(H(b), head('b', '', 0)));
  await no('unbound collision probe', issue(x, 'x', D, m));
  await no('unbound head replacement', setDoc(H(x, m), head('x', D)));
  await yes('second owner ticket', bindTicket(x, 'x'));
  await no('global collision', issue(x, 'x', C, m));
  await no('archive with live pointer', updateDoc(L(a), { archived: true, ...rt('a') }));
  await yes('third party ticket', bindTicket(c, 'c'));
  await age('c', 130);
  await no('stale ticket read', get(I(c)));
  await no('stale ticket join', setDoc(M(c, 'c'), mem('c')));
  await age('a');
  await yes('new code ticket', bindTicket(a, 'a', D));
  await yes('rotate', issue(a, 'a', D));
  await no('rotated code get', get(I(b)));
  await no('rotated code join', setDoc(M(x, 'x'), mem('x')));
  await no('reclaim old code', issue(x, 'x', C, m));
  await yes('replacement code ticket', bindTicket(c, 'c', D));
  await yes('replacement code join', setDoc(M(c, 'c'), mem('c')));
  await yes('revoke code', setDoc(H(a), head('a', '', 0)));
  await no('revoked code read', get(I(c, D)));
  await yes('revoked ticket', bindTicket(d, 'd', D));
  await no('revoked join', setDoc(M(d, 'd'), mem('d')));
  await no('reactivate old code', setDoc(H(a), head('a', D)));
  await no('delete code', deleteDoc(I(a, D)));
  const data = {
    money: { direction: 'credit', amount_minor: 12000 },
    category: 'Pay',
    payment_mode: 'upi',
    note: '',
    occurred_at: old(100),
  };
  const root = (u, n = 10) => ({
    kind: 'create',
    entry_id: id(n),
    base_id: '',
    created_by: u,
    patch: data,
    ...rt(u),
  });
  const edit = (u, patch, base = 10) => ({
    ...root('a'),
    base_id: id(base),
    kind: 'edit',
    patch,
    ...rt(u),
  });
  const del = (u, base = 10) => ({ ...edit(u, {}, base), kind: 'delete' });
  const role = (who, r, active = true) => updateDoc(M(a, who), { role: r, active, ...rt('a') });
  await yes('create', setDoc(E(a, 10), root('a')));
  await no('viewer append', setDoc(E(b, 11), root('b', 11)));
  await yes('viewer list', list(collection(b, 'ledgers', l, 'events')));
  await no('outsider list', list(collection(x, 'ledgers', l, 'events')));
  await yes('promote', role('b', 'editor'));
  await yes('editor create', setDoc(E(b, 11), root('b', 11)));
  // Real emulator writes from two independent disconnected SDK clients.
  const { disableNetwork, enableNetwork, getDocFromCache, onSnapshot } = require('firebase/firestore');
  const cash = (amount_minor, direction = 'debit') => ({ direction, amount_minor });
  const create = (u, n, money) => ({ ...root(u, n), patch: { ...data, money } });
  const change = (u, patch, base = 21) => ({ ...edit(u, patch, base), entry_id: id(21) });
  const events = (w) => collection(w, 'ledgers', l, 'events');
  const compare = (f, g) =>
    f.updated_at.seconds - g.updated_at.seconds ||
    f.updated_at.nanoseconds - g.updated_at.nanoseconds ||
    (f.id < g.id ? -1 : f.id > g.id ? 1 : 0);
  function totals(rows) {
    const unique = [...new Map(rows.map((r) => [r.id, r])).values()].sort(compare);
    const state = new Map();
    for (const e of unique) if (e.kind === 'create') state.set(e.entry_id, { ...e.patch });
    for (const e of unique) if (e.kind === 'edit') Object.assign(state.get(e.entry_id), e.patch);
    for (const e of unique) if (e.kind === 'delete') state.delete(e.entry_id);
    let income = 0n,
      expense = 0n;
    for (const { money } of state.values()) {
      if (money.direction === 'credit') income += BigInt(money.amount_minor);
      else expense += BigInt(money.amount_minor);
    }
    return [income, expense, income - expense, state.get(id(21))?.note];
  }
  const rows = (s) =>
    s.docs.filter((doc) => doc.id >= id(20)).map((doc) => ({ id: doc.id, ...doc.data() }));
  await yes('opening credit', setDoc(E(a, 20), create('a', 20, cash(100000, 'credit'))));
  await yes('opening debit', setDoc(E(a, 21), create('a', 21, cash(20000))));
  await Promise.all([list(events(a)), list(events(b))]);
  async function round(left, right, first, count, expected) {
    let stop, timer;
    const seen = new Promise((resolve, reject) => {
      timer = setTimeout(() => reject(new Error('viewer timeout')), 15000);
      stop = onSnapshot(
        events(c),
        { includeMetadataChanges: true },
        (s) => {
          if (!s.metadata.fromCache && !s.metadata.hasPendingWrites && rows(s).length === count)
            resolve(rows(s));
        },
        reject,
      );
    });
    try {
      await Promise.all([disableNetwork(a), disableNetwork(b)]);
      const queue = (w, ops) => ops.map(([n, payload]) => setDoc(E(w, n), payload));
      const pending = [queue(a, left), queue(b, right)];
      for (const [w, ops] of [
        [a, left],
        [b, right],
      ])
        for (const [n] of ops)
          assert.equal((await getDocFromCache(E(w, n))).metadata.hasPendingWrites, true);
      for (const ix of [first, 1 - first]) {
        await enableNetwork([a, b][ix]);
        await Promise.all(pending[ix]);
      }
      const viewer = await seen;
      assert.equal(viewer.length, count);
      for (const log of [viewer, rows(await list(events(a))), rows(await list(events(b)))])
        assert.deepEqual(totals([...log, ...log].reverse()), expected);
    } finally {
      clearTimeout(timer);
      stop();
    }
  }
  await check(
    'offline adds and disjoint edits B then A',
    round(
      [
        [22, create('a', 22, cash(7550))],
        [23, change('a', { money: cash(25000) })],
      ],
      [
        [24, create('b', 24, cash(50000, 'credit'))],
        [25, change('b', { note: 'Lunch' })],
      ],
      1,
      6,
      [150000n, 32550n, 117450n, 'Lunch'],
    ),
  );
  await check(
    'same field A then B',
    round(
      [[26, change('a', { money: cash(26000) }, 23)]],
      [[27, change('b', { money: cash(30000) }, 23)]],
      0,
      8,
      [150000n, 37550n, 112450n, 'Lunch'],
    ),
  );
  await check(
    'delete then delayed edit',
    round(
      [[28, { ...change('a', {}, 27), kind: 'delete' }]],
      [[29, change('b', { money: cash(40000) }, 27)]],
      0,
      10,
      [150000n, 7550n, 142450n, undefined],
    ),
  );
  await no('editor rename', updateDoc(L(b), { name: 'Changed', ...rt('b') }));
  await no('editor invite', setDoc(H(b), head('b', '', 0)));
  await no('editor manage roles', updateDoc(M(b, 'c'), { role: 'editor', ...rt('b') }));
  await no('overwrite', setDoc(E(a, 10), root('a')));
  await no('purge', deleteDoc(E(a, 10)));
  await no('forged creator', setDoc(E(b, 12), { ...root('b', 12), created_by: 'a' }));
  await no('forged actor', setDoc(E(b, 12), { ...root('b', 12), updated_by: 'a' }));
  await no('forged audit time', setDoc(E(b, 12), { ...root('b', 12), updated_at: old(60) }));
  await no('incomplete create', setDoc(E(b, 12), { ...root('b', 12), patch: { note: 'x' } }));
  await no('wrong root', setDoc(E(b, 12), root('b', 13)));
  await no('unknown base', setDoc(E(b, 12), edit('b', { note: 'x' }, 99)));
  await no('other entry base', setDoc(E(b, 12), edit('b', { note: 'x' }, 11)));
  await no('changed creator', setDoc(E(b, 12), { ...edit('b', { note: 'x' }), created_by: 'b' }));
  for (const [i, patch] of [
    {},
    { evil: 1 },
    { note: 'z'.repeat(501) },
    { money: { direction: 'debit' } },
    { payment_mode: 'foo' },
    { occurred_at: 'yesterday' },
    { category: '' },
    { note: 2 },
    ...[0, -1, 1.5, 1000000000000].map((amount_minor) => ({
      money: { direction: 'debit', amount_minor },
    })),
  ].entries())
    await no('invalid patch ' + i, setDoc(E(b, 12), edit('b', patch)));
  await yes('editor patch', setDoc(E(b, 12), edit('b', { note: 'tea' })));
  await yes(
    'parallel amount',
    setDoc(E(a, 13), edit('a', { money: { direction: 'debit', amount_minor: 101 } })),
  );
  await yes('editor delete', setDoc(E(b, 14), del('b', 12)));
  await yes('delayed sibling retained', setDoc(E(a, 15), edit('a', { payment_mode: 'cash' }, 13)));
  await no('delete as parent', setDoc(E(a, 16), edit('a', { note: 'revive' }, 14)));
  await no('unknown entry key', setDoc(E(a, 16), { ...root('a', 16), balance: 1 }));
  await no('delete payload', setDoc(E(b, 16), { ...del('b'), patch: { note: 'x' } }));
  await no('cross-ledger base', setDoc(E(a, 16, p), edit('a', { note: 'x' })));
  await no('viewer delete', setDoc(E(c, 16), del('c')));
  await yes('archive', updateDoc(L(a), { archived: true, ...rt('a') }));
  await no('archived append', setDoc(E(a, 16), root('a', 16)));
  await yes('archived read', get(E(c, 10)));
  await yes('unarchive', updateDoc(L(a), { archived: false, ...rt('a') }));
  await disableNetwork(b);
  const deniedWrite = assertFails(setDoc(E(b, 31), root('b', 31)));
  assert.equal((await getDocFromCache(E(b, 31))).metadata.hasPendingWrites, true);
  await yes('disable', role('b', 'viewer', false));
  await enableNetwork(b);
  await check('offline write rejected after removal', deniedWrite);
  assert.equal((await get(E(a, 31))).exists(), false);
  await no('revoked read', get(E(b, 10)));
  await no('revoked append', setDoc(E(b, 16), root('b', 16)));
  await no('revoked rejoin', setDoc(M(b, 'b'), mem('b')));
  await yes('restore viewer', role('b', 'viewer'));
  await yes('restored read', get(E(b, 10)));
  await seed((w) =>
    writeBatch(w)
      .set(H(w), head('a', D))
      .update(I(w, D), { created_at: old(90000) })
      .commit(),
  );
  await age('d');
  await yes('expired code ticket', bindTicket(d, 'd', D));
  await no('expired code read', get(I(d, D)));
  await no('expired code join', setDoc(M(d, 'd'), mem('d')));
}
run()
  .then(() => console.log('PASSED', passed))
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(async () => {
    if (env) await env.cleanup();
  });
```

## Appendix B. Implementation references

- [Configure Firebase in Flutter](https://firebase.google.com/docs/flutter/setup)
- [Native offline persistence, local queries and metadata](https://firebase.google.com/docs/firestore/manage-data/enable-offline)
- [Real-time listeners and pending writes](https://firebase.google.com/docs/firestore/query-data/listen)
- [Transactions and atomic writes](https://firebase.google.com/docs/firestore/manage-data/transactions)
- [Security Rules access calls and validation](https://firebase.google.com/docs/firestore/security/rules-conditions)
- [Server time in Security Rules](https://firebase.google.com/docs/reference/rules/rules.firestore.Request)
- [Rules testing with the emulator](https://firebase.google.com/docs/firestore/security/test-rules-emulator)
- [Listener billing and dependent reads](https://firebase.google.com/docs/firestore/pricing)
- [Firestore free quota and limits](https://firebase.google.com/docs/firestore/quotas)
- [FlutterFire persistence and pending-write APIs](https://pub.dev/documentation/cloud_firestore/latest/cloud_firestore/FirebaseFirestore-class.html)
- [Encrypted Drift databases](https://drift.simonbinder.eu/platforms/encryption/)

