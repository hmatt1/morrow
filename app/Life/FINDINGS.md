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
for one to five hours...". Copied.

### A7. The golden lives of the simulation are older than its ontology

`simulation/golden/*.json` were recorded before this branch's ontology, and `morrow golden` refuses them here. With the ontology of their own commit all
three are the same in Swift.

### A8. Stories say 0 where 0.0 is meant

A save made of a story has whole numbers in fields that hold a `double`, and writes them as it got them. So the same life has another text than one that
was lived up to there. `tools/golden.py` makes them what the schema says before it records.

## B. The export

It has everything that was needed, and nothing in it differs from what Python reads.

1. **Order.** In be2903b it sorts every list, and Python goes through them as they were written. That gives places other ids (`opensWith`), and other last
   bits to every sum and product (`scaledBy`, `emits`, `multiplies`). In that order no life came out the same. `tools/export_rules.py` writes `orders.json`, which says
   where Python has another order. **As soon as Python reads its book through a build that puts lists in order as it loads them, every golden
   life in Python and here has to be recorded anew once,** and `orders.json`, `Book.ordered` and `order` in `export_rules.py` can go.
2. **What was missing in be2903b:** what nobody can begin while an illness is seen (`withheld`), which channels go round (`goesRound`), which entities
   are somebody (`isA`), and the fields of components and records, without which nobody can say what in a save is unknown. All four are in the
   newer exporter that lay uncommitted in the main checkout as this was written. `Book.swift` reads that form, **so that exporter has to be committed
   before `app/Life` is merged,** or the definitions can't be written anew.

## C. The border (`app/Core`, Life.swift)

Filled: beings with activity, visible states, signs, traits, experiences with what the diary says, `ails`, `close`, `tricks`, `death`; things, outcomes,
receipts, family; all kinds of requests. What is left, for whoever builds the app:

1. **No body (`bodies-at-the-border`).** `Being` has nothing that `Components` of `app/Beasts` could be made of. Life has it: `Lived.body(of:)` gives parts, measures, evidence,
   what is settled, joins and sprouts by the very names that `Components` uses. *Suggested:* an optional `body` in `Being`, or asking `Lived` for it
   whenever a stage changes and once a day.
2. **No forecast.** Widgets and notifications need one. `Lived.forecast(until:every:)` has glimpses, and warnings with their words. *Suggested:* add it to `Life`.
3. **Nobody can answer a long absence (`long-absence`).** A world asks before it crosses more than `longestTrustedAbsence`, because a clock can be wrong (section 6). The border has no
   such request, so it goes on without asking. That can't kill anybody: nobody dies of what nobody has seen. *Suggested:* a request `away`.
4. **`comes` and `goes` only get a receipt (`comes-and-goes`).** Python has no such input yet. It comes with `alive.md`, point 6.
5. **`Action_Call` and a country's own act** aren't in this branch's ontology. They get a receipt and an outcome `Failed`, so nothing gets lost without a word.
6. **`looks` is empty,** because nothing keeps portraits yet, in Python neither. `Death.accompanied` is nil, `Kin.country`, `with` and `says` are nil.
7. **`Ticket` can't be made of its two numbers** from outside the package. A saved one is read through `JSONDecoder`. *Suggested:* a public `init(a:b:)`.
8. **`close` and `tricks` need a threshold,** and no data has one: what it expects has to be above 0.35 (`Household.plain`). It is only for showing. It
   belongs into data.

## D. What neither simulation has

Visits and messages, pairings and children's genomes, portraits, expressions, groups. What happens to a living pet under newer rules is only here
(`Unfamiliar.swift`), after section 14, and so there is nothing to compare it with but its own tests.
