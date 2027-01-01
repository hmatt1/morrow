# The first simulation

Here a pet lives for the first time. You say who looks after it and for how long, and read its diary.

```
uv run morrow live --days 14 --player gentle --seed 7
```

Another `--seed` is another pet with another life. The same seed is always the very same life, on any machine.

| To | Do |
| :--- | :--- |
| Read a life, from the egg on | `uv run morrow live --days 14 --player gentle --seed 7` |
| See who can look after it | `uv run morrow live --help`, or `data/players.json` |
| Choose the country, or have several pets, in winter | add `--pets 3 --home snow --date 2026-12-20` |
| Watch one day minute by minute, with the numbers | `uv run morrow watch --day 20 --player gentle --seed 7` |
| See whether the promises of `docs/NUMBERS.md` hold | `uv run morrow many --lives 20` |
| See what pets of some players do all day | `uv run morrow many --players gentle playful --lives 20 --days 40` |
| See how alive they are: nights, comfort, tricks, waiting | `uv run morrow alive --players gentle cuddler --lives 20` |
| Live the ontology's stories with many seeds | `uv run morrow stories blanket --seeds 40`, or all of them without a name |
| Compare with the recorded lives | `uv run morrow golden` |

The first start takes some seconds longer, because the ontology is read and kept as one file in `simulation/.cache`.

## What it is

It is built from `docs/SIMULATION.md` and from nothing else, and it reads the ontology. No state, thing, action or place is named in the code:
what you add in `ontology/samples` is there the next time a pet lives. What was unclear on the page, and what was found out about the numbers,
is in [FINDINGS.md](FINDINGS.md). What has changed since the first one, for whoever builds the same elsewhere, is in [CHANGES.md](CHANGES.md).

| File | What is in it |
| :--- | :--- |
| `book.py`, `rules.py` | The definitions, and what they ask: tests, factors, readings, what is expected |
| `world.py`, `stepper.py` | Who and what there is, how it is saved, and one step after another |
| `receiving.py`, `acting.py`, `choosing.py` | What is asked, what is done, and what a pet wants |
| `feeling.py`, `learning.py` | What reaches whom, what that does, and what stays of it |
| `growing.py`, `ailing.py` | Bodies and character, illness, old age and death |
| `friends.py`, `sealing.py` | An egg from a friend, who its family is, and how a world knows its own yes again |
| `visiting.py` | What is taken down of a visit. What is played of it is in `acting.py` |
| `players.py`, `diary.py`, `many.py`, `alive.py`, `stories.py` | Those who play, those who write it down, and lives by the hundred |
| `numbers.py`, `golden.py` | Arithmetic that is the same everywhere, and lives for the Swift version to match |
| `data/` | The players, the words of the diary and the promises |

Each system gets only what the ontology says it reads, sees and writes. With `debug` on, as in the tests, anything else raises.

## What isn't there yet

- Friends, but for an egg that two homes have agreed on. What is done on a visit is lived and remembered, but two who promise themselves to each other on a visit don't become partners yet. `BondTold`, and
  offers between phones, raise.
- Portraits, and the expressions: whoever draws a pet will read those.
- What a living pet gets from newer rules, and what an older save lacks.
- Groups of wild ones.
- Some of the stories: those with offers or told in several worlds, and those that leave a body half told. `morrow stories` says which and why.

## The recorded lives

`golden/` has three lives as inputs, and how the world was at chosen seconds. Another version that lives the same inputs has to come to the
same numbers, to the last bit. They hold for one state of the ontology. After a change to it, record them again:

```
uv run morrow golden --write
```
