# 11. Hardening, waiting, and the first release build

Status: accepted, 26 December 2026. The owner gave a list. Some of it is meant for apps with a
server of their own. PaisaBook has none: it talks to Firebase, and the Rules decide there.

| Wish | Here |
|---|---|
| Redis cache | Not added. It sits between a server and its database. The encrypted copy on the phone does this job, also offline |
| Brotli | Firebase Hosting compresses the website by itself. An APK is compressed already |
| N+1 queries | One found, in looking for what to send. Now one query for all changes, guarded by a test. The list of books keeps one listener for each book, because the Rules check each one |
| API keys on the server | There is no secret in the app. The Firebase key only names the project and is meant to be public. The Rules protect the data |
| Secure cookies | The app and website set none |
| SQL injection | Every query with a value goes through Drift, which passes values separately. The few written ones contain no input |
| RBAC | Owner, editor, viewer, checked by the server in 325 cases |
| Timeouts | 15 s for data as before, now 20 s for signing in as well. The page of Google has none, because a person uses it |
| Automatic backup | Open, see below |
| Responsive, transitions, skeletons, empty states, layout shifts | Done, measured in `waiting_test.dart` and `edges_test.dart`, now also on a tablet |

## Waiting without movement
A skeleton has the size of what replaces it. “Your books” no longer pushes its list down while
it checks the connection; the sign for that has a place of its own in the bar. Nobody is told
“no books” before it is known.

## Backup
Every entry is on the server and on each device that opened its book, and changes only ever add
to the history. That protects against a lost phone, not against a deleted project. Scheduled
backups of Firestore need the Blaze plan with a credit card, which is the owner's decision.

## Signing
Releases are signed with a key of the owner in `C:\Users\Dhruvil\paisabook-release-key`, named
by `android/key.properties`. Neither is ever in Git. Without this key no later version can be
installed over an earlier one. Its SHA-1 has to be known to Firebase, or Google refuses to
sign in.
