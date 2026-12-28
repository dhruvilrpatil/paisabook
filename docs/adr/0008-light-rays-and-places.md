# 8. Light Rays, and where an entry was made

Status: accepted, 25 December 2026. Asked for by the owner: Light Rays of
[React Bits](https://reactbits.dev) behind the page of a book, which turn green for three
seconds after an income and red after an expense, the Aurora in the menu, and the
coordinates of every new entry with a button for Google Maps.

## Light Rays
- Written from scratch like the Aurora ([decision 7](0007-aurora-graphs-and-photos.md)): a
  fan of coloured points, one line for every degree. `ground_light.dart` lets both move, at
  24 pictures a second and only while they can be seen.
- An entry that was just added on this device sends a wave of light down the rays and gives
  them its colour for three seconds. Changing or deleting one does not. With “reduce motion”
  the colour comes without the wave. The colour only repeats what the list and the message
  say.
- The source is as bright as on the website only behind the name of the book, which has a
  ground of its own. Everywhere else the light is as strong as words allow.
  `test/ui/ground_light_test.dart` measures the pixels of both lights on three sizes, in all
  colours, and how long the colour stays.
- Menu, entry pages and all other pages keep the Aurora.

## Where an entry was made
**It is shared.** The owner was asked, because it changes the Rules and what the server
stores, and decided on 25 December 2026 that all members of a book see it. It is the second
difference between `firestore.rules` and the policy in the plan. As with everything in the
history of an entry, a place cannot be erased later, so the panel says who sees it.

### What is stored
An optional part `place` of an entry, on the server and in the encrypted database:
latitude and longitude in whole millionths of a degree (11 cm) and the accuracy in metres.
Whole numbers, because two copies of an event have to be the same text on every device.
A place never appears in a log.

### How it becomes exact
- The device is only asked while an entry is recorded, and never in the background. It
  starts when the panel opens, so that there is mostly a good place when somebody saves.
- All measurements are kept meanwhile. The most exact one counts, as long as it agrees with
  the newest. Otherwise the person has moved on. Anything worse than 1,000 metres is no
  answer.
- **Saving never waits.** If nothing within 30 metres was found, the app goes on for up to 20
  seconds and then adds the place as a change of the entry: “You added the place”. It only
  replaces a rough place by one that is at least twice as exact and agrees with it. So
  driving away never moves an entry.
- A changed entry keeps its place. A copy gets its own.
- On Android every source of the phone is asked (`PlaceReader.kt`), because satellites are
  exact but slow and networks the other way round. In a browser it is up to the browser.
- When it is blocked or switched off, the panel says so and how to change it. The entry is
  saved without a place.

### Choice
On by default, as asked for. Touching the place in the panel leads to a switch, for each
book and only on this device (`books.with_place`).

### Google Maps
The button on the page of an entry, and “Map” behind its row in the list, open
`https://www.google.com/maps/search/?api=1&query=…`. Phones with the app open it there.
Google learns the place only when somebody presses the button. `url_launcher` 6.3.2 opens the
address.

### Limits
- iPhones do not measure yet: their part cannot be built or tried without a Mac. They show
  the places of others and open them.
- A computer without Wi-Fi often only knows its town. Such a place is worse than 1,000 metres
  and is left out.
- The browser pane of the Claude app refuses every page the location. Use Chrome or Edge.
