# Life

The simulation for the phone: no screen, and none of Apple's frameworks. It lives **the same lives** as `simulation/` in Python, to the last bit of
every number. A rule is decided in the ontology and in `docs/SIMULATION.md`, then done in Python, and then here.

It names no state, no thing, no action and no place. All of those come from `rules.json`, which `morrow-ontology export` writes. What is named in
code is what Python names as well: the systems, the components, and the kinds of definitions.

## What is where

| Where | What | In Python |
| --- | --- | --- |
| `Sources/Living/Household.swift` | **Begin here.** What the game holds in its hand: a world, its diaries, wishes and receipts, a save. `Shown` is what there is to see | `players.py`, App |
| `Looks.swift` | How somebody looks, and how they looked at each age | nothing yet: Portraying isn't built |
| `Stepper.swift` | The seconds at which something can begin or end, and the order of the systems | `stepper.py` |
| `Receiving.swift`, `Acting.swift` | Inputs; Starting and Resolving | `receiving.py`, `acting.py` |
| `Feeling.swift` | Surrounding, Physiology, Wearing | `feeling.py` |
| `Choosing.swift` | Deciding | `choosing.py` |
| `Learning.swift` | Learning | `learning.py` |
| `Growing.swift` | Genes, bodies, Development, Committing, Hatching | `growing.py` |
| `Ailing.swift` | Sickening, Aging, Dying | `ailing.py` |
| `Look.swift` | What is asked of a world: quantities, tests, factors, expectations | `world.py`, the hand of a system |
| `World.swift`, `Memory.swift` | How a world is held in memory. This is the one thing that is built otherwise than in Python: see Speed | `world.py` |
| `Saving.swift`, `Loading.swift` | A world as text, and back | `world.py` |
| `Unfamiliar.swift` | What becomes of a pet when the rules around it change (SIMULATION.md, section 14) | nothing yet |
| `Book.swift`, `Rules.swift` | Reads the export, the only place that knows its form; and makes it ready | `book.py`, `rules.py` |
| `Diary.swift` | The days of a pet in words. All of them come from `texts.json` | `diary.py` |
| `Numbers.swift`, `JSON.swift` | Arithmetic and chance that are the same everywhere; reading and writing | `numbers.py` |
| `Golden.swift` | Lives a recorded life again and says where it comes out otherwise | `golden.py` |
| `Sources/Definitions` | The files it is lived by, all written by `tools/export_rules.py` | |
| `Sources/lived` | The same from the command line, to compare and to measure | |
| `InGame/` | **Fills `Life` of `app/Core`** with a household (`Lived`). A package of its own, so that life itself never needs anything of the app | |
| `InGame/Sources/Playing` | Somebody who plays, without a screen: for tests, and for `app/tools/game.mjs <folder> life` | |

## Which Python it follows

| Commit | What of it | Here |
| --- | --- | --- |
| `69c29e3` | The first simulation, and its three golden lives | the same |
| `689cba1` | The same simulation with a later ontology | was the same. Its recorded lives have given way to those of `36a1460` |
| `36a1460` on branch `simulation` | Entry 2 of `simulation/CHANGES.md`, the ten decisions of `alive.md` | **the same:** every life in `Tests/LivingTests/Golden`, and the three golden lives of that commit |
| `be2903b`, `109a0ac`, `770e85f` on `main` | The ten countries, lines of founders, calling; one order of lists; the egg in the grass | not taken over: waits until Python has them |

To take a change over: read what changed in `simulation/`, and do the same in the file beside it in the table above. Then

    uv run python app/Life/tools/export_rules.py        # the definitions anew
    uv run python app/Life/tools/golden.py write        # Python lives all of them anew. Takes some minutes
    uv run python app/Life/tools/golden.py diary
    swift test --package-path app/Life

If a life comes out otherwise, `golden.py steps` and `lived --steps` find the second, and `golden.py differ` finds the number.

**The files here are those of `36a1460`,** and neither the ontology nor the `simulation/` beside them is: they are written in a checkout of that commit. So don't run these here until
both have been joined with the ten countries, lines and calling. Then `orders.json`, `Book.ordered` and `order` in `export_rules.py` go (FINDINGS.md, B).

`calm.json` is the ontology's direction of that name: which definitions there are not in a world where nobody falls ill and nobody dies. The script
makes sure that it does nothing but leave something out.

## How "the same" is known

A recorded life is what a world began with (or a save to go on from), every input, and at chosen seconds a SHA-256 of the whole save as text. That
text has everybody with all they have, and each number with all its digits, letter for letter as Python writes it. So one print that is equal says
that everything is.

- **36 lives** are in `Golden/`: four kinds of home, one, two, three and eight pets, illness, hunger until death, storms, two weeks without anybody, a whole
  life of 190 days, 20 of the ontology's stories from their saves on (two with eggs), three weeks in a calm world, one with a player who teaches it something, one in which it gets to know when somebody comes and then waits in vain, and one in which a player asks for
  everything there is to ask for.
- Each is lived twice in the tests: in one go, and saved and opened again at up to nine seconds in between.
- **The diaries** of eight of them are compared word for word, also across saves.
- **The arithmetic** is compared with 2717 numbers of Python's, by their bits.

In a debug build the tests leave out the eight longest lives, unless `ALL_LIVES` is set, and on Windows a release build finds no tests at all. `lived` in
release lives all 36:

    swift run -c release --package-path app/Life lived Sources/Definitions/Resources/rules.json Tests/LivingTests/Golden/*.json

(without `numbers.json` and `*.diary.json`, which are no lives).

## Speed

On a Ryzen 9 9950X that others were using at the same time. Nothing was measured on a phone.

| | One pet | Three pets |
| --- | --- | --- |
| A second, and all there is to see then | 0.1 ms | 0.5 ms |
| A week away, after a month of life | 0.20 s | 1.7 s |
| Three days ahead, hour by hour, for the widget | 0.12 s | 1.2 s |
| A save, written / opened | 5 ms / 14 ms, 0.6 MB | 32 ms / 74 ms, 3.8 MB |

These are the best of several runs. With every core busy the same has taken four times as long. `lived rules.json --app 30` measures this again. The definitions are ready in 6 to 30 ms, once. Python takes about 0.9 s for a day of one pet.

It is fast because of how things are held and not because anything is left out: names are numbers, tests and factors are flat rows, and what is hot of
a pet is in plain memory with one owner (`Memory.swift`). **Whoever touches that memory has to free it there, and nobody may keep a pointer into a list
that can grow.** That went wrong once, and only showed after 98 days of one life. So `a-whole-life` stays among the tests.

## Saves

`Household.saved` is one text: the world as Python writes it, diaries, looks of each age, wishes that wait, receipts, whether it is a calm world, and `form`. A
newer form than this version knows is refused and not touched. An older one is filled in as section 14 says. What nobody knows here is kept whole in
`Unfamiliar`, and goes back to its place as soon as a version knows it. Whoever changes how a save is written raises `Household.form` and adds an old one
to the tests.

## In the app

    Keeper(Lived(now: now, calm: false))      somebody new
    try Lived(saved: bytes)                   and again. Throws the game's own `Save.Trouble` if it can't be read

- **A founder has hatched as it begins** (section 7, Eggs), and nobody has seen that yet. So whoever begins a life puts it into `Kept.awaited`: there is an egg,
  somebody knocks from the inside, and with the second knock back it comes out before one's eyes.
- **After a long absence** `Keeper.catchUp` lives it a day at a time. That comes to the very same, and others can ask something in between.
- **Ahead:** a copy lives on for three days (`Keeper.ahead`). Lives are values: whoever goes on gets a household of its own.
- **Things:** a request can name the kind (`thing`) or the very one (`which`). Without `which` life takes the one its pet loves most, one that lies where
  it is, or a new one. A new one is there one second later, and the act begins then.
- **What is done with it** is only its `activity` if that takes its hands. Whoever is praised, or sees a raised hand, goes on with their own.
- **Days:** one `Experience` a day, with all lines of the diary. What the diary has no words for stays out of it.
- **Coming and going.** Whoever plays is there from a world's first second. `comes` puts them where one comes into that country, `goes` takes them out of it, and whatever they were doing ends. While they are
  there with idle hands they look on, which is a little company; the household asks for that by itself. Whoever does something without having come has come. And when a save is opened in which somebody is
  still there, the app had been closed from outside, and they go in its first second. A copy (`isCopy`) goes on with them there. So ask for `goes` before looking ahead.
- **What a country needs to know:** `seen.level("Signal_Rain", in: place)` is how much of a signal there is, 0 to 1, wherever it comes from: the hour or the year (`cycles`), what goes on by itself
  (`happenings`, each with its place, when it ends, and what it `gives`), or what stands there (`heard`, by place). Without a place it is the most there is in any. Nests, berries and toys are `things`, each
  with what can be seen of it (`states`).
- `Being.line` is ready for the name of a founder's line, such as `Line_Whisk`, and nil until the rules here have lines.
- How an egg from a friend could come to live here is thought out in [VISITS.md](VISITS.md).

**To see it live, without a phone:**

    node app/tools/game.mjs <folder> life 14 5            two weeks with somebody who plays: pictures, all that is said and done, the pages
    node app/tools/game.mjs <folder> life 14 8 2-8        nobody comes from the second day to the eighth
    node app/tools/game.mjs <folder> life 185 8 3+148     somebody sees to it meanwhile, and then it is old

**Tests of `InGame`** grow real bodies. Without optimizing that takes eight minutes, and with it half of one:

    swift test --package-path app/Life/InGame -Xswiftc -O
