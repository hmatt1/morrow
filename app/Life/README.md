# Life

The simulation for the phone: no screen, and none of Apple's frameworks. It lives **the same lives** as `simulation/` in Python, to the last bit of
every number. A rule is decided in the ontology and in `docs/SIMULATION.md`, then done in Python, and then here.

It names no state, no thing, no action and no place. All of those come from `rules.json`, which `morrow-ontology export` writes. What is named in
code is what Python names as well: the systems, the components, and the kinds of definitions.

## What is where

| Where | What | In Python |
| --- | --- | --- |
| `Sources/Living/Household.swift` | **Begin here.** What the game holds in its hand: a world, its diaries, wishes and receipts, a save, a forecast. `Shown` is what there is to see | `players.py`, App |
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
| `InGame/` | **Fills `Life` of `app/Core`** with a household. A package of its own, so that life itself never needs anything of the app | |

## Which Python it follows

| Commit | What of it | Here |
| --- | --- | --- |
| `69c29e3` | The first simulation, and its three golden lives | the same |
| `689cba1` | The same simulation with the ontology of this branch | the same: every life in `Tests/LivingTests/Golden` |
| `simulation/CHANGES.md` on branch `simulation`, entry 2 (the ten decisions of `alive.md`) | | not taken over: waits until it is settled |
| The ten countries, lines of founders, calling (`be2903b`) | | not taken over: waits until Python has them |

To take a change over: read what changed in `simulation/`, and do the same in the file beside it in the table above. Then

    uv run python app/Life/tools/export_rules.py        # the definitions anew
    uv run python app/Life/tools/golden.py write        # Python lives all of them anew. Takes some minutes
    uv run python app/Life/tools/golden.py diary
    swift test --package-path app/Life

If a life comes out otherwise, `golden.py steps` and `lived --steps` find the second, and `golden.py differ` finds the number.

**This branch has no exporter yet.** Until it does, name a checkout that has one: `export_rules.py --exporter ../morrow`. It has to be newer than
`be2903b`: what `withheld`, `goesRound`, `isA` and the fields of components are is read from the export as well (FINDINGS.md, B).

## How "the same" is known

A recorded life is what a world began with (or a save to go on from), every input, and at chosen seconds a SHA-256 of the whole save as text. That
text has everybody with all they have, and each number with all its digits, letter for letter as Python writes it. So one print that is equal says
that everything is.

- **33 lives** are in `Golden/`: four kinds of home, one, two, three and eight pets, illness, hunger until death, storms, two weeks without anybody, a whole
  life of 190 days, 20 of the ontology's stories from their saves on (two with eggs), and one in which a player asks for everything there is to ask for.
- Each is lived twice in the tests: in one go, and saved and opened again at up to nine seconds in between.
- **The diaries** of five of them are compared word for word, also across saves.
- **The arithmetic** is compared with 2717 numbers of Python's, by their bits.

In a debug build the tests leave out the eight longest lives, unless `ALL_LIVES` is set, and on Windows a release build finds no tests at all. `lived` in
release lives all 33:

    swift run -c release --package-path app/Life lived Sources/Definitions/Resources/rules.json Tests/LivingTests/Golden/*.json

(without `numbers.json` and `*.diary.json`, which are no lives).

## Speed

On a Ryzen 9 9950X that others were using at the same time. Nothing was measured on a phone.

| | One pet | Three pets |
| --- | --- | --- |
| A second, and all there is to see then | 0.08 ms | 0.3 ms |
| A week away, after a month of life | 0.22 s | 1.9 s |
| A forecast of two days, hour by hour | 0.08 s | 0.6 s |
| A save, written / opened | 5 ms / 14 ms, 0.9 MB | 22 ms / 100 ms, 4.4 MB |

`lived rules.json --app 30` measures this again. The definitions are ready in 6 to 30 ms, once. Python takes about 0.9 s for a day of one pet.

It is fast because of how things are held and not because anything is left out: names are numbers, tests and factors are flat rows, and what is hot of
a pet is in plain memory with one owner (`Memory.swift`). **Whoever touches that memory has to free it there, and nobody may keep a pointer into a list
that can grow.** That went wrong once, and only showed after 98 days of one life. So `a-whole-life` stays among the tests.

## Saves

`Household.saved` is one text: the world as Python writes it, diaries, wishes that wait, receipts, and `form`. A newer form than this version knows is
refused and not touched. An older one is filled in as section 14 says. What nobody knows here is kept whole in `Unfamiliar`, and goes back to its
place as soon as a version knows it. Whoever changes how a save is written raises `Household.form` and adds an old one to the tests.

## For whoever builds the app

    .package(path: "Life/InGame")   ->   import LivingInGame
    Keeper(try Lived(now: now))          Lived is a `Life`

- **Live it beside the main thread,** as `Keeper` does. After a long absence live it in pieces, such as a day at a time: that comes to the very same.
- **Ask for `forecast` right before something is shown,** and anew whenever somebody has done something. What it foretold counts for nothing then.
- **Things:** a request can name the kind (`thing`) or the very one (`which`). Without `which` life takes the one its pet loves most, one that lies where
  it is, or a new one. A new one is there one second later, and the act begins then.
- What the border has no place for yet is in FINDINGS.md, C. `Lived` has `body(of:)` and `forecast` besides `Life` until it does.
