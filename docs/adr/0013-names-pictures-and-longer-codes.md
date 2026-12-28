# 13. Usernames, pictures, and longer codes

Status: accepted, 26 December 2026. Asked for by the owner. It replaces “books store no names”
from ADR 0009, and changes the Rules.

## Who sees what
- Everybody has a username. Until they choose one it is their email address, as the owner
  decided. **So members of a shared book see each other's email address by default.** The page to
  join says so before joining.
- `profiles/{uid}` holds the name and the picture. Only that person can read it.
- `ledgers/{l}/people/{uid}` holds a copy for every shared book. Only active members of the book
  read it, and everybody writes only their own.
- Members now also see the list of members with their roles. Only the owner changes it.
- The name at Google is not used.

## How the copies stay right
Saving writes the profile and then all shared books. A book that could not be reached is put right
when it is opened the next time. Somebody with an app older than 0.1.2 has no name yet and is shown
as “Member ab12cd”.

## Names
1 to 80 characters. What cannot be seen is left out, apart from the two signs that Indian scripts
and some emoji need. Names need not be unique. Two equal ones in a book get their short ID, which
nobody can choose.

## Pictures
Ten drawings from the owner, `lib/domain/person.dart`. The server keeps only their names.

## Codes
7, 30 or 60 days, with 7 chosen at first. The Rules still accept 1 hour and 1 day from older apps.
A code that works for 60 days can be passed on for as long, so “Turn off this code” matters more.

## The Rules came later than the app
Version 0.1.2 was tried before they were deployed. The profile could not be read then, and the
button to change the name was switched off without a word, so the owner took it for missing. Since
0.1.3 it always works, and the page says when the server did not answer.
