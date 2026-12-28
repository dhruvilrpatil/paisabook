# 4. Look and motion

Status: accepted, 23 December 2026. The colours, the balance card and the entry form were
replaced by [decision 5](0005-book-page-and-quick-entry.md), the lines at the top by the
Aurora of [decision 7](0007-aurora-graphs-and-photos.md). Changes nothing about money, sync
or access.

## Where it comes from
The owner asked for components from [React Bits](https://reactbits.dev). React Bits is
made for React in a browser and cannot run in Flutter. So the ideas that suit a ledger
were built again as Flutter widgets in `lib/ui`. No code was copied. Each file names the
component it follows, and [THIRD_PARTY.md](../THIRD_PARTY.md) has the credit and the
limits of the licence.

| Widget | After | Used for |
|---|---|---|
| `RollingFigures` | Counter | Balance, income, expense, amount of an entry |
| `SloshGauge` | Slosh Gauge | Share of the income that is spent |
| `BalanceRibbon` | Activity Ribbon | Balance of any day in the last week, month or year |
| `SwipeRow` | Swipe Row | Edit and delete in the list |
| `StatusMark`, `ShinyText` | Status Mark, Shiny Text | Sync status, busy screens |
| `RubberSegment`, `GlideSelect`, `SquishSwitch` | the same names | Choices in forms and filters |
| `CodeSlots`, `KeyReveal` | the same names | Joining with a code, showing a code |
| `ToastHost` | Swipe Toast | Short messages |
| `Aurora`, `BlurText`, `SpringIn` | Aurora, Blur Text, Animated List | The menu and the top of most pages, sign-in, new rows |
| `LightRays` | Light Rays | Behind the page of a book |
| `IconRail`, `PillNav` | Rubber Segment, Dock | Views of a book, places and actions |
| `BookMenu` | Staggered Menu | Everything besides entries |

`Seal` is our own: a rosette drawn from the ID of a book or member. Accounts have no
public names or pictures, so this helps to tell them apart.

## Colours
See decision 5. Turmeric is for “waiting”, vermilion for “needs attention”. Colour never
carries a meaning alone. All pairs of text and ground reach 4.5 : 1 in light and dark;
`test/ui/theme_test.dart` fails if one does not. The app uses the phone's own font,
because it has the ₹ sign and nothing has to be downloaded.

## Rules for movement
- The exact amount is on the screen, and in the screen reader, from the first moment.
  Only the picture of it moves.
- With “reduce motion” on, everything shows its end state at once. Flutter also shortens
  every animation then, so nothing that decides something may be timed with one, unless it
  uses `AnimationBehavior.preserve`.
- Nothing moves on a page at rest, apart from the lights behind it and the sign for work
  in progress. The list of books and an open book stop waiting after ten seconds
  without an answer, and say that they are offline.
- Every gesture is a shortcut. The same can be done by tapping, with a keyboard and with
  a screen reader. Deleting by swipe always asks first.
- Nothing on the screen jumps while an entry is being sent.

## Sums on the chart
The chart adds whole paise and turns them into a position only when it draws. Tests
compare every day with a separate sum. Entries dated after today are not on the line, so
the chart says how much they are.
