# What living the same lives again has found

Where Python and the page say two things, Python was followed. Names such as `FINDINGS:held` in the code are those of `simulation/FINDINGS.md`,
and the ones below are from here.

## A. In Python

### A1. A pet that remembers something elsewhere can't go on from a save (`sightings-after-a-save`)

After a save is opened, `simulation/` fails as soon as a pet looks at what it remembers: `KeyError: (9, None)`, or `'<' not supported between instances of
'int' and 'tuple'`. The schema tells two sightings apart by `seenThing` and `seenSomeone`, so loading makes keys of two. `learning.py` and
`acting.py` go by the thing alone. It happened in all five lives that were last recorded with the app closed in between: `closed-often`, `everything-asked`,
`two-eggs`, `siblings` and `old-tricks`.

Swift keeps them by thing, and a save changes nothing. To record those lives at all, `tools/golden.py` mends the keys from outside (`go_on`).
`test_sim_same_life.py` opens saves and goes on, but it seems never with a pet that remembers something elsewhere.

### A2. Whoever comes to a full home ends the world (`forget`)

`receiving.py` turns somebody away with `self.h.world.forget(creature)`, and `World` has no `forget`. So the ninth pet that is founded in a home for eight is
an `AttributeError`. Here it is turned away.

### A3. It gets weary of birthdays (`weary-of-birthdays`)

Weariness is kept by `ActionDefinition`, but whoever has a birthday is the doer of it, and so `Happening_Birthday` is written into that table too. It does
nothing, because nobody chooses a birthday. Copied, or the saves would differ.

### A4. How a part is rolled, and where it starts, gets lost (`rolled`)

`founders_genome` leaves out `rolled` and a sprout's own `startingLevel`, and a part of a body has no `rolled`. Copied. So every part is drawn as if it
weren't rolled, and begins where its channel does. As far as this branch's samples go that changes nothing that lives by it, but the looks do.

### A5. What is used up as something begins stays half there

What is used up at `Start` is gone from the world, but keeps its levels and its place, because `world.left` is cleared before anybody sees to it. No
definition uses up anything at `Start` yet. Copied.

### A6. Rain has nothing to say

`Happening_Rain` has no words in `simulation/data/texts.json`. So the diary falls back on the summary of the ontology, which is for people who build: "Rain
for one to five hours...". Copied, so that both write the same. But such a line is marked (`Diary.Line.isSummary`), and the app never shows it.

### A6b. Who has no name yet is "another" (`no-name-yet`)

Python's diary calls whoever has no name "another", also the one whose diary it is: "Another is there. It is very new." Here that one is "somebody", as on the
pages of the app. Every recorded life gives its pets names, so nothing differs there.

### A7. The golden lives of the simulation are older than its ontology

`simulation/golden/*.json` were recorded before this branch's ontology, and `morrow golden` refuses them here. With the ontology of their own commit all
three are the same in Swift.

### A8. Stories say 0 where 0.0 is meant

A save made of a story has whole numbers in fields that hold a `double`, and writes them as it got them. So the same life has another text than one that
was lived up to there. `tools/golden.py` makes them what the schema says before it records.

## B. The export

It has everything that was needed, and nothing in it differs from what Python reads.

1. **Order.** The export sorts every list, and the Python that is followed here (689cba1) goes through them as they were written. That gives places other ids
   (`opensWith`), and other last bits to every sum and product. In that order no life came out the same. `tools/export_rules.py` writes `orders.json`, which
   says where Python has another order. Since cea7f60 the build puts lists in order as it loads them, and Python reads through it. So with the next golden lives
   `orders.json`, `Book.ordered` and `order` in `export_rules.py` go.
2. **What was missing** (`withheld`, `goesRound`, `isA`, the fields of components and records) is in it since cea7f60.

## C. The border (`app/Core`, Life.swift)

Everything in `Seen` and `Request` is filled by `Lived`. What is still open, for whoever builds the app or decides the rules:

1. **Nobody comes after somebody.** When the last one has died and one has taken leave, nobody is there any more, and nothing in life can change that: `Found`
   is only possible in a world's first second. The pages already say "There is an egg in the grass. It can wait." For that the game has to begin a new world,
   or the rules have to let somebody come. That is the owner's to decide.
2. **`comes` and `goes` (`comes-and-goes`)** are kept and saved, and say whether somebody was there on the last evening. The world itself doesn't hear of them: the
   Python that is followed has no such inputs. They come with entry 2 of `simulation/CHANGES.md` (`ComeHere`, `GoAway`).
3. **`Action_Call` and a country's own act** aren't in these rules. They get a receipt and an outcome `Failed`, and it doesn't come when it is called. They come with the
   ten countries.
4. **A long absence is never asked about (`long-absence`).** A world asks before it crosses more than `longestTrustedAbsence`, because a clock can be wrong (section 6).
   `catchUp` goes a day at a time, so it never comes to that. Nobody dies of what nobody has seen, but a clock that was set wrong for a while makes it older for good.
5. **Rain, thunder, berries, butterflies, minnows and nests** are there in life (`Seen.happenings`, `Seen.things`), and no country shows them yet. So it "waits for a
   minnow" where nobody sees one, and gets wet under a clear sky.
6. **Two nights.** Life's daylight is brightest at noon by the phone's clock, and that of the picture goes by the sun of the time zone. In summer and winter they are
   apart by an hour or two.
7. **`close` and `tricks` need a threshold,** and no data has one: what it expects has to be above 0.35 (`Household.plain`). It is only for showing. It
   belongs into data.
8. **Its eggshell** on the page of its days takes the colors of its body as it is now. The blots on it follow what is largest on that body, and so they change while it
   grows. `Life.form(of:at:)` with the second in which it hatched would give the egg that one saw.
9. `Kin.country`, `with` and `says` are nil. They come with moving and with friends.

## D. What neither simulation has

Visits and messages, pairings and children's genomes, expressions, groups. Portraits are kept by the household and not by the world (`Looks.swift`), by what
section 13 says of them, until Python has them. What happens to a living pet under newer rules is only here
(`Unfamiliar.swift`), after section 14, and so there is nothing to compare it with but its own tests.
