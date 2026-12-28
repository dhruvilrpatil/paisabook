# 5. The book page and quick entry

Status: accepted, 24 December 2026. Replaces the colours, the balance card and the entry
form of [decision 4](0004-look-and-motion.md). Changes nothing about money, sync or access.
Colours of income and of categories: [decision 6](0006-categories.md). The background and
the graphs: [decision 7](0007-aurora-graphs-and-photos.md).

## Where it comes from
The owner sent four pictures of a budget app and asked for its way of working, mixed with
the components of decision 4. Its layout was followed; its icons, words and code were not
taken.

| In the pictures | Here |
|---|---|
| Teal to navy at the top, a dark sheet below | The same colours, with lighter words so that all can be read |
| Name of the budget at the top | The open book with its balance. Leads to the other books |
| Column of signs with a chart beside it | Categories of a month, balance, balance over time, calendar, month by month |
| Bar with the sum and dates of a month | One for each month. It stays on top while its entries pass below |
| Timeline | Amounts left of a line, what they were for on the right |
| Accounts: cash, bank, credit card | The ways of payment every entry has |
| Panel for a quick transaction | For new entries, edits and copies. Red for expense, green for income |
| Calculator | A row with plus, minus, times and divided by |

Left out: photos, because the specification has no place to store them, and everything
about a paid version, because there is none.

## Accounts are ways of payment
The specification fixes five of them (`cash`, `upi`, `card`, `bank`, `other`) and the Rules
refuse any other field. So “Accounts” adds up entries by payment. Accounts with their own
names and opening balances would need new Rules, a new local database version and a change
to the specification.

## All entries stay in the list
The pictures show one month at a time. The specification asks for all live entries, newest
first. So every month is in the list, each under its own bar.

## The panel
- It slides over the page it belongs to, which stays in sight. It has an address of its own
  (`/new`, `/edit`), so the way back and a reload work.
- The amount is a normal text field that keeps the keyboard of the phone away. Typing on a
  real keyboard and pasting work, and so does a screen reader.
- Without a chosen date the entry gets the moment it is saved.
- Categories used most in this book come first. They never scroll out of sight.

## Calculating
`lib/domain/calculator.dart` works with whole numbers as fractions. Only the result is
rounded, to the nearest paisa, and it is shown before anything is saved. A plain amount
follows the same strict rules as before.

## Sums
One pass over the entries gives the sums by month, category, day and payment. Tests compare
all of them with plain sums over the same entries.

## Where the money went (added 25 December 2026)
The owner sent three more pictures: a tap on the middle of the ring opens “Category
Distribution”, and a tap on a category there opens its entries by date.

| In the pictures | Here |
|---|---|
| Band with the dates, income and expense | The same. The dates open a choice of periods: this month, last month, this year, all time, chosen dates |
| Ring with names and percentages around it | The same. Names keep their distance and never cross the ring; the smallest parts are only in the list |
| List with a picture, the number of entries and the amount | The same, with what is inside a category below it |
| Button and hint for monthly limits | A button to the categories, where limits are set |
| History with a band for the filter and large day numbers | The same, with what the entries add up to |
| Time beside the category on the home page | The same |

- The middle of the ring used to change between income and expense. The new page has both,
  so the home page shows expense, and income only when nothing was spent that month.
- The history shows income and expense of the category, as in the picture. With the filter
  taken away it is the whole book.
- Sums are withheld while a book is incomplete, as on the home page.
- Left out: the envelope for sending the list by mail, because the specification has no
  export, and the part for unspent money in the ring of the home page.
