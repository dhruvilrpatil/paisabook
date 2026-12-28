# 2. Accounts, books and invitations

Status: accepted for Milestones 2 and 3, 22 December 2026.

- **Changes that need the server run in transactions**, even plain writes. A normal
  write made offline is queued and looks successful. A transaction fails.
- **Screens read only the local store.** Server data reaches it after the server has
  confirmed it. Cached Firestore results are ignored, so an old cache can never
  unlock a book after access was removed.
- **A lost answer is settled by looking**, not by trying again blindly. Book IDs and
  codes are chosen before the first attempt.
- **Codes are looked up in a transaction.** In the emulator, a plain read on an open
  connection is checked against an old time.
- **Wrong, expired, replaced and turned-off codes give one message.** Sign-in and
  password reset do not reveal whether an email has an account.
- **Restoring a member always makes them a viewer.** Editing must be given again.
- **Members appear as short IDs.** The data model stores no names or emails.
