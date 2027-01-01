# What the simulation found

What the numbers and rules come to when a pet really lives (A), and where `docs/SIMULATION.md` is still open (B). What the first simulation found
(commit 69c29e3, in the history of this file) was settled in `.opencode/work/alive.md`. This is how it is since then. What changed in rules, data and
code is in [CHANGES.md](CHANGES.md).

## A. How it lives

Thirty days from the middle of May, one pet in the wilds, each row the middle of 20 lives. `uv run morrow alive --players gentle cuddler brief trainer` gives them all.

| | before | gentle, twice a day | cuddler, three times | brief, once a day |
| --- | --- | --- | --- | --- |
| mean stress (it rests at 0.1) | 0.004 | 0.04 | 0.04 | 0.07 |
| how much of the time stress is at nothing at all | 99% | 0% | 0% | 0% |
| ... of the calm half and the nervous half by genes | 0.004, 0.004 | 0.022, 0.058 | 0.019, 0.051 | 0.050, 0.082 |
| how much comfort it expects of its player | +0.08 | +0.54 | +0.66 | +0.51 |
| sniffs at something, times a day | 204 | 7 | 7 | 7 |
| plainly delighted, times a day | 77% of all the time | 0.4 | 0.7 | 0.3 |
| asleep between ten and five | 36% | 76% | 79% | 76% |
| sleeps the long sleeps in one and the same place | | all | all | all |
| greets its player as they come | | 83% | 63% | 74% |
| was looking out for them before | | 78% | 62% | 61% |
| nests at the end | 34 | 4, one at a place | 4 | 4 |

Each of the ten decisions:

1. **Care takes as long as a hand takes.** A meal is 20 seconds, medicine 20, praise 5, wrapping it up and holding it close up to a minute, and what that gives goes on for half an hour
   by itself. A whole visit of somebody gentle is a little over three minutes. All promises of NUMBERS.md were lived with these times (D).
2. **Calm is a place.** Nothing presses stress against 0 any more. What works against stress works by how much there is of it. A pet with very calm genes still comes
   close to 0 when all is well, by its genes.
3. **Luck once for each action.** Ten new lamps make sniffing hardly likelier than one does (`test_sim_alive.py`).
4. **What is well known isn't new.** Newness is a small memory of its own, and no expectation. It wears off in some minutes and comes back over weeks. "watching" comes out in every life, and did in 3 of 24.
5. **There is a night.** It sleeps in one piece, in its own place, until it is rested. At seven in the morning 1 to 4% are asleep. Around noon about half are: it dozes through the heat of the day.
6. **You come and go.** While nobody is there nobody is there. It learns at what hours somebody comes, goes to where they come from a little before, and runs to meet them.
7. **Delight** passes in minutes, and is for what is better than expected.
8. **Who is weak is weak.** Hungry, ill or hurt it does next to nothing that takes strength (0% of its time, and 10% when well). One that starves lies there for 57% of its time (20 lives each with the forgetful and the watcher, before the last change to Comforting).
9. **It can be taught.** Somebody who raises a hand twice a day and is glad of a tumble has a pet that does it on day 9 (the quickest tenth), on day 15 (the middle) or not within the month (7 of 20).
   That counts from the day on which more than half of its answers of three days were the trick.
10. **Nests** fall apart after about a week, and there is never a second one at a place.

### In the ten countries

The middle of six lives in each, thirty days from the middle of May, with somebody gentle. `uv run morrow alive --home tide` is one of them.

| | wind | tide | marsh | canyon | snow | wood | heath | rain | bones | high |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| mean stress | 0.06 | 0.06 | 0.05 | 0.04 | 0.06 | 0.04 | 0.03 | 0.06 | 0.04 | 0.06 |
| stress at nothing at all | 0% | 0% | 0% | 0% | 0% | 0% | 0% | 0% | 0% | 0% |
| comfort expected of its player | +0.58 | +0.61 | +0.61 | +0.56 | +0.58 | +0.56 | +0.48 | +0.58 | +0.54 | +0.60 |
| sniffs a day | 7 | 7 | 8 | 7 | 7 | 7 | 7 | 7 | 8 | 7 |
| delighted, times a day | 0.4 | 0.7 | 0.6 | 0.5 | 0.5 | 0.4 | 0.4 | 0.9 | 0.5 | 1.5 |
| asleep between ten and five | 77% | 76% | 74% | 76% | 78% | 74% | 74% | 74% | 80% | 76% |
| greets its player | 78% | 76% | 72% | 84% | 76% | 84% | 76% | 89% | 78% | 70% |
| the same thing in any hour, at most | 5 | 6 | 6 | 5 | 5 | 5 | 6 | 5 | 5 | 5 |
| a trick, with a trainer: the day | 15 | 19 | 17 | 13 | 16 | 24 | 14 | 18 | 19 | 25 |

Measured just before the last three numbers changed (gusts draw a little more again, climbing is learned a little faster, a call pays off within two minutes), and not since. Nobody there fell ill of what can kill. Three things had to be put right for that: the warm ground of the heath and the desert calmed all day and pressed stress to nothing in the heath 61% of the time, and the comfort of its player was
worth +0.14; now warmth, lights and clouds calm by how upset it is, as cover does. A gust, the giant and the sky were done up to eleven times an hour. And looking out for company with somebody who only feeds it sat on the very edge of what
can be seen.

### What is left of it

- **Somebody gentle who seldom wraps it up** doesn't get to see the blanket: 0 times in the middle, 22 in the luckiest tenth. With the cuddler it is 12 times a month in the middle, but there are lives without. Whether
  that is most lives over 120 days is for the next part of the work.
- **Two days of one player are still alike.** What makes one day differ from another is the next part of the work, "Lives worth watching" in alive.md.

## B. The page

Settled on the page since: arithmetic and the order of sums, which function chance is, how a hand gets to a pet and that somebody can be gone, that whoever is held decides nothing, when a creature
decides again, weariness of what has just ended, waiting after being turned away, cycles, sightings, its own place, what curiosity is about, what is made first (which also says how an app knows the ids of a
world's first second), and that letting go holds.

Still open. What is built is what is recommended, unless it says otherwise here. For the first two the code says `FINDINGS:` and the name.

- **`joined-share`**: how much skin there is to share goes by how many parts a body has, "settled as the body begins". But a Count counts joined parts as one, so the day two sheets join there would be less for both. Here joins don't
  count for that.
- **`rounding`**: `apartSecond` is a whole number, and what company makes up for isn't always. Here it is rounded to the nearest.
- **Everything that ever was.** What is gone keeps its id and kind for good. Butterflies and minnows come by the dozen, so after a life of 168 days there are some 3,000 that were. Recommended: what no memory, trace or occurrence names goes
  altogether.
- **Distance costs nothing.** A pet crosses its home for anything. There is no number for it.

## C. How the stories did

With 24 seeds each. `inSomeWorld` only asks for some life, so a number below all of them is no fault there.

| Story | What came of it |
| --- | --- |
| apple (48 lives), birthday, door, last-apple, left-alone, midwinter, second-pair, stove, time-away, touch, two-eggs, well-fed, eyed-ears, race | all as told |
| blanket (100 lives) | It is soothed by its own blanket more than by one just like it in 100, would rather bring that one in 99, and did so within the hour in 56 (59 of 200 before). Never wrapped up: 0 of 100, for all three |
| watching | It goes to the box it saw used rather than to another in 24 of 24 (3 of 24 before) |
| raised-hand | 21 of 24 (never before) |
| old-tricks | 3 of 24 |
| siblings | 2 of 24 (never before). What must never be never was |
| wing | not in 24. It needs four generations that all go the same way, and may only be rare. What must never be never was |
| friend, stranger | not lived: meeting isn't built |
| grandchild, long-life, lost-connection, one-sided, promise, race-with-a-friend, restored-phone, shared-ball, twins | not lived: they are told in several worlds |
| faces, first-winter, no-ears, rain, same-fear | not lived: what they leave untold of a body isn't filled in |

Two claims that should always hold nearly always do: in "blanket" it wants its blanket more after the medicine than before in 97 of 100, and in "watching" Pip is more upset after the stranger than
before in 23 of 24.

What changed in them, because they took for granted what wasn't so: in "raised-hand" and "old-tricks" somebody feeds them, and is glad at once and not half a minute later. In "door" both are asleep, so nobody walks out before the door is
shut. In "touch" Moss remembers a little less harm, or it wouldn't be held at all. In "apple" it has gone without food for three days, and the apple is rotten but still there.

## D. How the promises of NUMBERS.md did

`uv run morrow many --lives 16`. Every one is kept in every life:

| If a player... | then | kept in |
| --- | --- | --- |
| comes twice a day, to feed and hold it or to play, in spring and in winter | healthy, and trusts them | 64 of 64 |
| comes once a day, in spring and in winter | hungry by then, and well | 32 of 32 |
| only ever feeds it | stays alive, and can be seen to look out for company | 16 of 16 |
| misses a day | plainly hungry, not ill, nothing held against anybody | 16 of 16 |
| stays away for two days, with nobody there | ill, and one meal saves it | 16 of 16 |
| goes away for a weekend | sulks, and has forgotten it by the end of the second day | 16 of 16 |
| goes away for five days | blames them, and three to four days make up for it | 16 of 16 |
| sees it starve and doesn't feed it | dies two days later | 16 of 16 |
| never looks at all | it can't die | 16 of 16 |

The promises about families and young aren't checked, because eggs from elsewhere aren't built.

## E. Lives worth watching: where that stands

`uv run morrow apart` asks a blind reader: after one week each of two diaries without names, whose is this other week? Both lived in the same country under the same weather. It goes by words alone. The first week of a life doesn't count.
The aim is nine in ten.

| | before (8 worlds, 28 days) | with customs and tastes (6 worlds, 42 days) |
| --- | --- | --- |
| the same player, other genes | 47%, which is a coin | 69% |
| the same genes, other players | 84% | 78% |
| days with something not told for two weeks | 45 to 54% | 50 to 57% |
| habits that a diary could name | none | 6 to 9 a life |
| ... that at most one in four others in the same world has | none | 4 to 6 a life |

- **What was missing was in the mind, and not in the texts.** What a pet did first in the morning, in thunder or after being held was drawn anew each time. So there was nothing to tell. Now it gets into the way of it (CHANGES, 5).
  Among 18 pets in Wind country with the same kind of player there were ten different things done first after being held.
- The two columns aren't measured in the same way (the days differ), so the 84% and 78% may be the same. Two gentle sorts of players are hardest to tell apart (gentle and caller 57%), and both of them do nearly the same.
- All pets go with the wind when it gets up, so that is nobody's own.
- There was a taste for hiding by nerves as well, and the numbers above were measured with it. It was taken out: a very nervous pet hid for 53% of its time and was calmer for it than one of middling nerves. `ordinary.json` was measured with it too, so it has hiding a little too high.
- Still open: the same few lines for playing and tumbling come back every other day, and a habit is told in nearly the same words each time.

## How this was measured

- Everything is the real thing, `App` and `Player` in `players.py`, with a different seed for each life. Nothing is averaged before it is lived.
- `uv run morrow alive` for A, `uv run morrow stories --seeds 24` for C and `uv run morrow many --lives 16` for D.
- The small model is `tools/tests/living.py`. `tests/test_sim_beside_living.py` lives four visits in both and finds the same levels and the same expectations, to a thousandth.
