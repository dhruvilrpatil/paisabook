# 6. Categories with their own colour

Status: accepted, 24 December 2026. Categories inside categories added on 25 December.
Asked for by the owner with pictures of a budget app: income green, expense red, a colour
for each category, a way to add new ones, and to hold “Food” to put “Dinner” and “Lunch”
inside it.

## What an entry stores
Still only a name of up to 60 characters, as free text. The specification and the Rules
allow nothing else, so neither was changed. Any name can be typed without adding it first.

“food”, “Food” and “ Food ” are the same category: one colour, one part of the ring, one
suggestion, one filter. An entry still shows its category as it was typed.

## Categories inside others
- One that is added inside “Food” is stored as `Food › Dinner`. So other members and other
  devices see where it belongs, and an upper category that they do not know appears by
  itself. The sign `›` is on no keyboard, so nobody makes one by accident.
- Lists show “Dinner” below “Food”, entries show “Food › Dinner”. Typing “dinner” is enough
  as long as only one has that name.
- There is one level, as in the owner's pictures.
- Because the place is a part of the name, it cannot change later. A category with a plain
  name can still be put below another one, but only on this device.
- Some built-in ones stand inside others, such as “Water” in “Bills”. Every version of the
  app knows them, so their names stay plain.
- The ring, the limits and the filter count what is inside a category with it. Choosing a
  part of the ring shows what it consists of.

## Adding and removing
Holding a category, in the list or as a button in the entry panel, opens a menu. The list
has a button for the same menu, for those who cannot hold or do not know about it.

Removing never changes entries. A category that nobody uses is forgotten. One that is
built in, or that entries use, would come back by itself, so it is marked as hidden: it
leaves the lists and suggestions, and entries keep its colour and picture. Adding the same
name again brings it back as it was. “Other” cannot be removed, because “Skip” needs it.

## What this device stores
Colour, picture, monthly limit, a place that was changed later, and what was removed are
in the encrypted database, in the table `saved_categories` (version 3), for each book. When
access to a book ends, its categories are removed with the rest of its data.

They stayed on the device until 26 December 2026. Since then they belong to the account and are
the same on all its devices, and no other member sees them
([decision 14](0014-deleting-an-account-and-the-same-data-everywhere.md)).

## Colours
- Income is green and expense is red. Blue is only for what can be pressed or is chosen.
- `PaisaColors.tones` has 73 colours, chosen by a script so that each is as far from all
  others as possible, on dark and on light. A test guards the distance. The 31 built-in
  categories have the first 31. Those used most, such as food, rent and travel, have the
  most different ones.
- The number of a colour is stored. So the list of built-in categories must keep its order,
  and one added later must not take a number that a device may have given away already.
- A new category gets the first colour no other one has. The first ten of these differ
  even more from each other, because they are seen side by side.
- Names that only appear in entries get theirs in the order of the oldest entry, so a new
  name changes no earlier colour.
- After 73 categories in one book the colours repeat. So many cannot be told apart by
  colour alone, which is why each also has a picture or letter and its name.
- A category called like one of the pictures, such as “Dinner”, has that picture unless
  another was chosen.

## Choosing last
As in the owner's pictures, someone can type an amount and press “Expense” right away. The
list of categories then opens, and choosing one saves the entry. “Skip” saves it as
“Other”, because every entry must have a category. Closing the list saves nothing.

## Limits
What was spent this month on a category and on those below it. Going over a limit is shown
in the list. It never stops anyone from recording.
