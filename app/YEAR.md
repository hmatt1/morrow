# The year

Each country changes with the year, in its own way. What is here works and is tested, but the game doesn't ask for it yet. It goes on after the first build on the owner's phone.

| File | What is in it |
| --- | --- |
| `Core/Sources/MorrowCore/Kit/Year.swift` | Which day it is, from `Seen.cycles` (`Signal_Winter` and `Signal_Harvest` together), and what that makes of a country |
| `Core/Sources/MorrowCore/Resources/year.json` | The ten years as data: colors, how low the sun stands, how tall and thick things grow, and for each country its idea in a sentence |
| `Core/Tests/MorrowCoreTests/YearTests.swift` | Today's look stays as it was drawn, nothing is seen from one day to the next, no color is misspelled |

Without a year, `Place.make` and `Load` do just what they did. The small changes for it are in `Place.swift`, `Planting.swift`, `Kit/Growth.swift`, `Kit/Setting.swift` and `Morrow/Renderer.swift`.

## Still to do

1. **Switch it on.** Where the game makes a place for somebody, `Load(id)` becomes `Load(id, Year(seen.cycles))`: in `Game.swift`, and in `Outward.swift` for the widgets. Moments that are compared with the web version stay without a year.
2. **While the app stays open for days,** the year stands still until the place is made again. Opening the app is enough for now.
3. **Compare pixel by pixel** each country without a year and at the time it was drawn in. The tests compare colors, sun, plants and lists, not pictures. This was begun and not finished.
4. **On a phone:** how it looks, and how long a place takes to make.
5. **South of the equator** it is the same as in the north, because the simulation knows only one winter. That is for the ontology to decide first. If only the picture turned round, somebody would freeze in summer.
6. **Weather** goes over the country after the year: `weather.over(place.country)`. The year's tests pass beside the unfinished weather of the branch `countries`; no picture has been drawn with both.
