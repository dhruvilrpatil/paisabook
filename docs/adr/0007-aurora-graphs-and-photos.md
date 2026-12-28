# 7. Aurora, graphs and photos of books

Status: accepted, 25 December 2026. Asked for by the owner: graphs that work and look like
those of [React Bits](https://reactbits.dev), its Aurora as the background, and a photo for
each book, from the device or ready-made. Replaces the blue with engraved lines of
[decision 5](0005-book-page-and-quick-entry.md). The page of a book has had Light Rays
instead of the Aurora since [decision 8](0008-light-rays-and-places.md).

## Graphs
| Fault | Now |
|---|---|
| A month with one category had no ring. A full circle was drawn as an arc that ends where it begins, which is nothing | Circles |
| “1 year” squeezed a young book into the right edge | The line begins the day before the first entry, and says “since 29 Nov” |
| Only the highest amount was written beside the line, none beside the bars | A scale in round steps, zero always on it, with dashed lines |
| No days between the first and today | First, middle and last day, and a label that follows the finger |
| The reading vanished with the finger that covered it | It stays. Touching the same day again goes back to the period |
| Bars of empty months before the book began | Left out, as long as three remain |
| The arrows led to empty months without end | From the oldest month with entries to the present one |
| Percentages could add up to 99 or 101 | Always 100 |
| Discs of the calendar had one colour | Green when more came in, red when more went out |

`test/ui/graphs_test.dart` measures what is really drawn, and compares it with sums that are
worked out there in another way: the height of the line on a day, the length of every bar
and the size of every part of the ring.

The line is soft like the one of React Bits, but never leaves the range between two days,
so it shows no balance that never was. The amounts beside it are exact.

## Aurora
- React Bits draws it with a shader. Here it is a net of a few hundred coloured points,
  written from scratch, because a phone has to draw it behind every page. It looks the same
  on every device and needs no shader to be prepared.
- Violet, blue, green, blue, violet, as on their site. Their green is so bright that no
  words could be read on it. Ours are the lightest shades on which they can, and below the
  bar at the top, where the graphs stand, the light is weaker. A test checks all words and
  all colours of categories on every shade.
- It moves at 24 pictures a second, and only while it can be seen: not below another page,
  not in the background, and not with “reduce motion”. This is the only exception to the
  rule of [decision 4](0004-look-and-motion.md) that nothing moves on a page at rest.

## Photos of books
A book had a rosette made from its ID. The owner of a book can now choose one of twelve
pictures drawn for this app, or a photo.

- **It is shared.** The owner was asked, because the plan fixes the Rules exactly, and
  decided on 25 December 2026 that all members see it. So it is kept with the book on the
  server, in a new optional field `photo`. This and the place of an entry
  ([decision 8](0008-light-rays-and-places.md)) are the only differences between
  `firestore.rules` and the policy in the plan. `test/platform_configuration_test.dart`
  allows these additions and no others.
- The Rules let only the owner change it. They accept the name of a picture (up to 20 small
  letters) or up to 32 KB of bytes, nothing else. They have to be deployed before an app
  that uses them.
- Firebase Storage was not used. It needs a paid plan, and the specification excludes that.
  A photo is cut to a square of 256 pixels and stored as a JPEG, mostly 10 to 20 KB. Every
  device loads it with the book.
- Only the pixels are kept. The place, time and camera that a photo file names are gone.
- A photo from the server is checked before it is opened: it has to be a JPEG of at most
  1,024 pixels a side. A small file can claim to be a huge picture. Anything else, or a
  picture that a newer app knows, shows the rosette.
- On the device it is in the encrypted database, in the columns `scene` and `photo` of
  `books` (still version 3, which was never released). Losing access removes it.
- Android shows its own choice of pictures, so the app needs no permission and sees only
  the chosen one. A few lines in `MainActivity.kt` do this. **iPhones only get the
  ready-made pictures so far**: their part cannot be built or tried without a Mac.
- The pictures are drawings in `lib/ui/scene_art.dart`, sharp at every size. Their names
  are on the server, so they must never change.
- `image` 4.3.0 writes the JPEG. Flutter itself can only write PNG, which is about five
  times as large.
