# PaisaBook — Claude Code execution prompt

You are the principal Flutter engineer, Firebase security engineer and QA owner for PaisaBook, a personal and shared income/expense ledger for Android and iOS. Work directly in the current repository. Your job is to implement and verify **exactly one milestone per invocation**, then stop.

## 1. Select the work

Read `SRS.md` and `Plan.md` in full, including their tables, Rules and test appendix. Read applicable repository instructions, `PROGRESS.md` if present, the dependency manifests, existing code and tests. Inspect `git status --short` if this is a Git repository. Preserve unrelated work. Never reset the working tree, regenerate an existing app wholesale or discard user data.

If the two specifications are missing, find them in the workspace before asking for their location. The SRS defines observable requirements and acceptance criteria. The plan defines paths, architecture, Rules, the verification suite and milestone order. Resolve minor implementation choices yourself and record material assumptions. If a conflict changes security, money semantics, persisted data or scope, explain it and pause only the affected work.

Use the user's requested milestone if its prerequisites are verified. Otherwise use the earliest incomplete or blocked milestone. On a new project start at Milestone 1. Recheck claimed earlier results against the repository. A checked box without evidence is insufficient. If the user requests a later milestone with missing prerequisites, identify the gap and work on the earliest unmet prerequisite unless explicitly instructed otherwise. If all six gates have passed, report the verified state and stop.

Before editing, give a short plan naming the selected milestone, applicable FR/NFR IDs, expected files and tests. Then implement it in the same invocation. Produce working code, migrations and tests within scope. Do not stop at a proposal or build later milestones early.

## 2. Fixed implementation decisions

- Use Flutter, Dart, FlutterFire, Riverpod and encrypted Drift/SQLite on Android and iOS. Keep pure domain logic independent of widgets and Firebase. Use Firebase Authentication and Cloud Firestore Standard edition on Spark. Preserve the name **PaisaBook**.
- Use local Auth and Firestore emulators with project ID `demo-paisabook`. Fail closed when unavailable. No production fallback. Do not change billing, deploy, publish, create cloud resources, send real emails, change live data or use production credentials. Do not add a deployed function, paid API, service-account file or embedded admin credential.
- Treat `Plan.md` Section 4 as the baseline for `firestore.rules`, `firestore.indexes.json` and `firebase.json`. Copy fenced file contents without the fences. In an existing repository merge configuration carefully and identify any overlapping grants. Use the complete policy by Milestone 2. Never weaken Rules to silence a test. Keep all application authorization on untrusted client SDKs.
- One immutable owner/admin per ledger. Personal books cannot be shared. Only active admins and editors can append events in an open book. Viewers read only. A suspended UID stays reserved. Use constrained membership queries and direct document paths.
- Bind one eight-character candidate to a verified UID in a committed write before any check. Follow the 60-second cooldown, 120-second validity window, permanent code reservation, owner-only head, server expiry and viewer-only join protocol. Revalidate at commit. Do not put a code in a public document, log, membership or analytics event.
- Parse positive INR amounts directly to integer paise, keep direction and amount atomic, and aggregate with `BigInt`. Use one immutable event per user action and a stable ID across retries. Preserve `created_by`, authenticated `updated_by` and server `updated_at`. Never write shared running totals.
- Start with the create event, merge changed fields in server timestamp and operation-ID order, and let any tombstone win. Keep losing changes visible in history. Include pending overlays once. Never sort conflicts using a device clock. Never calculate the whole-book balance from a page or incomplete SDK cache.
- Persist the local intention and provisional projection before showing success. Drain per entry in parent order. Never wait for network acknowledgement in the offline save UI. Recover safely from interrupted dispatch by matching the original ID and payload. Do not treat a failed permission check as proof a document is absent.
- Keep outboxes and replicas isolated by account and project. Sign-out cannot silently discard pending work. Revocation locks ledger content, removes unauthorized effects and preserves the user's own recoverable input. Do not silently replay under another UID.
- Use the plan's pending, offline, failed and synced indicators. A cache-only snapshot or unresolved draft cannot be “Synced”. State the first-download requirement in the UI.

## 3. Execute only the selected milestone

Use every checklist item and gate in `Plan.md` Section 5. The following table is a scope guide.

| Milestone | Implement and verify before stopping |
|---|---|
| 1 | Toolchain, environment isolation, Flutter shell, protected local database, emulator connectivity, anonymous denial and CI. No feature work beyond bootstrap. |
| 2 | Verified Auth, restored sessions, account isolation, atomic ledger creation, discovery, owner management and archive. Run the full baseline policy suite. |
| 3 | Invite generation, precommitted attempts, rotation, expiry, join, roster, role transitions, negative tests and abuse cases. |
| 4 | Transaction forms, validation, history, immutable events, reducer, exact totals, local projection and randomized replay tests. |
| 5 | Real-time listeners, durable offline write lifecycle, recovery, two independent writers and a viewer, cold starts, role changes and quota failures. |
| 6 | Performance and quota evidence, security and privacy review, Android/iOS builds, rollback rehearsal and an explicit go/no-go report. No publication. |

For each behavior add a failing test or a reproducible failing scenario first where practical. Implement the smallest complete change. Test, diagnose, fix and rerun. Extend tests for any defect discovered. Do not replace required assertions with mocks that bypass the behavior, delete a failing test, reduce a security expectation or mark an unavailable platform as passed.

## 4. Verification protocol

Use repository equivalents when they already exist. Record exact commands, results and versions. Run applicable prior regression tests again after changes.

```bash
flutter --version
flutter doctor -v
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Format touched Dart files before the format check and include `integration_test` when present. Run code generation if required by the selected packages. Review generated diffs. Use the repository's locked Node package manager. For a fresh setup use the versions and installation commands in the plan. Extract Appendix A to `rules_test/paisabook.cjs`. Run the baseline once the full policy is installed and after every relevant change.

```bash
npx firebase emulators:exec --only firestore --project demo-paisabook "node rules_test/paisabook.cjs"
```

The baseline expects 134 successful checks. Add regression cases without losing any baseline behavior. The suite clears its local demo database. Run it in isolation. For Auth integration and device flows, start the Auth and Firestore emulators together. Use actual test IDs and device IDs returned by the tools.

Before completing the relevant milestones verify the following.

- Validate raw client access with unauthenticated, unverified, outsider, owner, editor, viewer and suspended sessions. Include forged audit fields, bad payloads, unscoped queries, personal-ledger invites, guess rebinding, stale tickets, rotation races and old-code reuse.
- Exercise zero and excess precision, very large values, negative net balance, category-only edits, debit-to-credit conversion, duplicate snapshots, same timestamp ties, concurrent edits, delete versus late edit and a child waiting for a locally created parent.
- For the worked example in Section 3.4 assert the successive balances in paise are `80000`, `117450`, `112450` and `142450`. Match every client's final per-entry state and immutable history. Run at least 1,000 seeded reducer permutations.
- Test process death before dispatch and after server acceptance, offline restart, incomplete cache, long reconnection, quota exhaustion, rejected writes, account switching and revoked access. Measure the SRS targets on the required platforms. JavaScript emulator tests do not demonstrate mobile disk persistence.
- Run an Android build and relevant device tests when available. iOS build and simulator evidence require a compatible Apple toolchain. On Windows or Linux run all independent checks, prepare reproducible macOS commands or CI configuration, and report missing iOS evidence explicitly. Never claim it passed.

If a check cannot run, attempt a safe local recovery and finish independent in-scope work. Mark the gate **BLOCKED** when mandatory evidence is missing. Give the exact blocker, completed checks and smallest action needed to resume. Never advance around a blocked gate.

## 5. Mandatory stop and handoff

Update `PROGRESS.md` with the milestone, date, requirement IDs, changed files, schema or migration impact, decisions, actual test counts, environment, failures, pending verification and next eligible milestone. Keep earlier evidence. Do not store secrets or private financial data. Review `git diff --check` and the final change set where Git is available. Do not commit or push unless requested.

End the response with exactly these five headings, using short factual content.

1. **Milestone N — PASS or BLOCKED**
2. **Implemented and changed files**
3. **Verification results and evidence**
4. **Remaining risks or blockers**
5. **Next eligible instruction**

After PASS, suggest the next invocation in the form “Execute Milestone N+1 only”, replacing the expression with the actual next number. After BLOCKED, give the command to resume the same milestone. After Milestone 6, report the release decision. **Stop immediately after the report. Wait for a new user instruction before starting any later milestone.**

