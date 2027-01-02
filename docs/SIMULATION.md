# Simulation

How a life is worked out from the ontology: the current method. Its formulas and numbers are expected to change. What must not
change is in [RULES.md](RULES.md). Each field's meaning is its comment in `ontology/schema`.

No simulation system is written yet. This is what they are to be built from.

## Stories

The rules must be able to produce these, without content that names them:
1. **Blanket.** Comforted in one particular blanket as a baby, a grown pet that is frightened brings that blanket to the
   caretaker. A second blanket of the same kind doesn't do as well.
2. **Watching.** A younger pet sees another calm down in a box, and tries that box itself when upset.
3. **Apple.** Ill after a rotten apple, a pet avoids apples, still eats one when starving, and slowly relearns.
4. **Last apple.** Two pets want it. One gets it, the same one on every replay.
5. **Grandchild.** What neither parent showed comes back, in the child of two who live in different homes.
6. **Touch.** The same hand calms a pet that trusts it and frightens one that doesn't.
7. **Time away.** The same inputs give the same life, however the app was opened and closed.
8. **Friend.** Met again a month later under another name and looking different, it is known by its key and remembered.
9. **Stranger.** It looks just like a friend, so a pet goes up to it. It is somebody else, and there is no egg.
10. **One-sided.** Two romp. One comes to like the other. That one likes everybody by hearsay, and is too tired to learn anything of its
    own. No egg, and nobody is told why.
11. **Lost connection.** Both agreed, one yes got lost, and the game was updated meanwhile. The same egg comes, once.
12. **Restored phone.** Both agreed, one phone was lost, and its world goes on from a save older than that. The friend's home gives back the
    seal of its yes, and the same egg comes, once.
13. **Twins.** One genome in two homes grows two bodies.
14. **Two eggs.** A warm egg and a cool one give different hatchlings, and neither can die.
15. **The wing.** Four generations for one joined surface. No founder, child or grandchild has room for it.
16. **Stove.** Two are cold, one of them near a stove. It gets warm and calm without touching it, and thinks well of that stove.
17. **Door.** In January a shut door keeps the cold out of one room, and an open one lets it into the other.
18. **Siblings.** Fed just as much, one grows sheets for the air and the other thick down. Neither ever has all there could be of both.
19. **Second pair.** A second pair of sheets brings less skin than it takes, so each of them stays rounder.
20. **First winter.** What a pet's back became as a baby leaves less for the down on its ears, for the rest of its life.
21. **Same fear.** It shows on a pet with two ears, and on one with four sheets on its back and no ears.
22. **No ears.** A pet without any is dangerously cold, and its player can see that.
23. **Shared ball.** Two pets chase one's ball on a visit, and both remember it. Only its owner has it, and there it wears out.
24. **Faces.** One of two siblings has seven eyes and one has none. Both are tired, and that shows on either.
25. **Well fed.** Two with the same body in their genes are fed differently. One comes to be broader: the body itself, and not a part of it.
26. **Raised hand.** Owner and stranger both raise a hand. Only one of them is glad of what comes of it, and that one gets to see the trick.
27. **Old tricks.** An old pet does its trick on a sign. The young one that watches gets better at it, and does it on that sign too.
28. **Left alone.** Two whom a pet loves are away for days. It sulks at both when they are back, and forgives the one that makes up for it.
29. **Promise.** Two pets of two homes become partners just as the phones lose each other. The home that never heard it does when they meet
    again. Two of one family never do, however fond they are.
30. **Race.** Four pets of one home run. Any of them can come in first, and one does.
31. **Race with a friend.** Two pets run on two phones. The friend's comes in first, and that is so on both.
32. **Birthday.** The phone is off all day. The birthday comes all the same, and never again when the clock is set back to it.
33. **Midwinter.** A feast on the shortest day of the year, once, though its player flies across the date line just then.
34. **Long life.** An old pet's end is seen from afar. It never comes within days of being seen, and never at all while nobody has seen it.
35. **Eyed ears.** An eye turns up on each of a pet's ears, where nobody in its family ever had one, and in some life it grows as good as any.
36. **Last place** (hard limit). A pairing and a move want it. One gets it, and the egg that was promised comes all the same.
37. **Full house** (hard limit). Nobody gets into it, not even asleep in a box that is carried there in another.
38. **Crowded home** (crowding). Two fatal wounds at once, and one player saves both. The other home is untouched.
39. **Home egg** (home-breeding). A pet and its own grown child have an egg at home. No friend had to come by.
40. **Rain.** It falls on one with six legs and on one with none, who is hurt besides. All of that can be seen on both, and either goes in by
    itself.
41. **High water.** The sea covers the way back from a rock far out. Whoever is there stays there until it goes out again.
42. **Lanterns.** Small lights gather round one that is alone in the dark and calm it. They are no company, and don't count as any.
43. **Giant.** In the clouds one meets somebody as large as a hill. One that is afraid meets nobody.
44. **One-day flowers.** Rain that somebody asks for makes flowers in the desert, and nowhere else.
45. **Called.** Two people call a pet by the same word. One holds it then, and the other has medicine. It comes to learn which is which.
46. **The egg in the grass.** After the last pet has died somebody finds another egg. It waits for three days, and hatches in their hands.

A story can be told in several worlds, each with its own clock. Each says who is in it, what gets there, what is lost on the way and when its
rules change. 36 to 39 are told with a direction (section 11) laid over the samples. Those of whole groups are in section 18.

What a story leaves out is untold, and drawn as for a founder of no line: a block, a gene, or one channel of a sprout. What it does tell must be
able to descend from founders: a sprout speaks of nothing that its founder's doesn't, and of the same as what it was made from.

What a story says of its past must have been possible: how many sprouts its families can have gained, how old parents were, how long
eggs took, and how much a body can grow. All that rests on numbers, and tuning is free (rule Checks 2). So when a changed number no longer
bears a story out, also in what it says can never happen, the build reports which story and which number, and nothing fails. What no number
could make right does fail: a parent that hatched after its child, or a wing on a founder.

What a definition says of itself has to be so: that something is `beyondFounders`, or what an allocation `rulesOut`. The build holds that to
what the limits prove. Whoever changes one of these on purpose changes the definition with it.

## 1. Kinds of thing

| Root | Meaning | Where |
| --- | --- | --- |
| Definition | A kind, fixed when the game is built (blanket) | `ontology/data`; what is only there to try things out, `ontology/samples` |
| Part | A piece of a definition, written inline in it (a test inside an influence) | inside its owner |
| Entity | One individual in one world (this blanket) | the save |
| Component | State owned by one entity | the save |
| Record | One fact involving several things | the save, inside a component |

**Entities:** `World` (one), `Home`, `Creature`, `Outsider`, `Caretaker`, `Thing`, `ThingAbroad`, `Place`. `Agent` is a Creature or Caretaker, `Individual` a
Creature (lives here) or Outsider (lives elsewhere), and `Someone` any of these three. Ids are typed, come from a counter in the world and are never reused, so a pet can
remember a lost blanket. `Something` is a Thing, or a ThingAbroad (a friend's, known from a visit). Each has a kind: `SpeciesDefinition`, `ThingKindDefinition`, `PlaceKindDefinition` or `HomeKindDefinition` (a
Caretaker and the World need none).

**Who is who.** Ids are for use inside one save. An Individual or a Home also has a `key`, for all worlds and for good. Whatever two worlds tell
each other or agree on names everyone by key.
- `worldKey` is drawn once, and `branch` at the start and again whenever a restored copy goes on. Both come from true chance, never the
  seed.
- A founder's or home's key is its worldKey, the branch it began under and its serial, joined by `/`. A child's is its pairing's key and its
  place in that. An offer's is its home's key and a part from true chance, a pairing's those of its two offers. An
  ailment has none: who has it, what it is and when it set in say which one it is.
- Keys are compared whole. Two histories that claim one key are a conflict, and nothing is merged. The two can meet, but not pair.
- `geneticOrigin` is the one conception a genome came from: a founder's key, or what the pairing gave. Twins share one. It needn't
  be anyone's key.
- An Outsider is one record for each key. No system runs for it, and nothing done here can name it. It takes part only in what a visit agreed
  on (section 12). What isn't known of its lineage is missing, and can be filled in once. A founder is known to have no parents, which is
  something else. That two histories told it differently is saved too (`disputed`), and never ends.
- `Pethood` says that a creature is a pet, for good. The game's protections come from that alone. Nothing ever asks whether somebody is
  followed one by one:

  | | A pet | Anybody else who lives here |
  | --- | --- | --- |
  | Begins | From an egg found by somebody who has nobody, or from one agreed on with a friend | Out of a group (section 18) |
  | As an egg | Never falls ill, never dies | Isn't handed to Sickening or Dying either, but shares its group's luck |
  | Dies | Only of an ailment, and only after its player saw the warning and had time, or of old age, seen from afar (section 13) | Of either without anybody having seen it, or as any life of its group can |
  | Has young | Only with a friend's pet that is no close relative (section 12). `Consent` does nothing for anybody else | With others of its group |
  | Let go, moved with a group, or skipped over | Never, and never along with something that is | Can be |

  Dying reads it, and so does every system that `sparesPets`. The build refuses one that could take a life and doesn't. In a world without
  groups everybody is a pet.
- `PetName` is what the player calls it. It says nothing about who it is.

**How this is built.** As an entity component system: entities are ids, components are what is saved about them, and systems are what
changes them, besides what the app or the stepper does (`alsoWrittenBy`). ATLAS.md goes through it in "How the game is built".
- A definition is never an entity. Components and records point to it by name.
- Whatever in a component holds records says how in `storedAs`. An `OwnEntity` is an entity of its own with a link to the owner of the
  component, so that it can come, change, be found and go without the others: an impression, an ailment, an activity, a part of a body.
  What is `Whole` stays in the component in one piece, because it is only read or passed on together, or is one at most that nothing refers
  to: a genome, a committed body, whereabouts. What is in a record is kept with it.
- What runs for a class one at a time skips whoever has a component that `setsAside`: the dead, and what is Gone.
- The `World` is there once, so its components are singletons. What is `replacedEachStep` is an event: exposures and what each push did.
- No engine or language is chosen by this.

**Components** say which entity classes own them (`ownedBy`, one or more). A property holds one value, a table with one value per
definition (`keyedBy`), one optional record, or a list of records. A list says what identifies a record in it (`identifiedBy`) and how
it is bounded: not at all because it is `keptForGood` (parts of a body), by count (`keepsAtMost`, dropping the lowest `forgetsLowest`
first, then the lowest identity; `forgetsLowest` is a stored property or the record's one declared computed value, such as an
impression's total evidence now; what is about a class in `neverForgets` stays, and doesn't count), by age (`keepsHours`), by step (`replacedEachStep`), or `untilEnded` (removed by the system that owns
it). A table has no entry where a definition doesn't apply to its owner. `writeOnce` works for tables and single records, and for lists
that are keptForGood: those only gain records. `lockedBy` names the write-once table or list that overrules this one.

Tables are dense, iterated in definition order, and saved by name, never by position. All numbers are 64-bit.

**Parts** are typed by the loader from the field they are in and, where a field accepts several classes, from the one key
that class declares (`recognizedBy`). No recognized key, or two, is an error that names the JSON path. Every part has a
closed shape. The parent checks only the class of its parts, so SHACL never recurses.

**Units.** Every number declares one: Level (0 to 1), Expectation (-1 to 1), Evidence (0 and up), Probability, Seconds,
Hours, Days, Count, Amount (0 and up, a reading before it is made a level), Turn (a share of a full turn), Weight (0 and up), Strength
(any, not 0). The build takes its range from the unit.

## 2. Roles

Every action, happening and exposure can involve up to five participants, each with one fixed name everywhere:

`Doer` (Agent), `Other` (Agent), `Thing`, `Tool` (a second thing that is used for it), `Place`. In rules, `Self` is the entity the rule is about.

`Partner` isn't one more of these. In a rule it is whoever Self is with: the other one of Doer and Other, whichever of the two Self is. So what
is between two works the same whoever of them began. A caretaker is with a creature only in what that caretaker does. In what a creature does
to a caretaker by itself, such as nudging one who isn't playing, it is with nobody.

Cuddle: Doer caretaker, Other pet. Wrap up: Doer caretaker, Other pet, Thing blanket. Bring: Doer pet, Thing blanket, Other
caretaker. Hide: Doer pet, Thing box. Brush: Doer caretaker, Other pet, Tool brush. An entity that sees or hears it without a role is a
Bystander.

Whoever does something is somewhere. So the tests and factors of an action can name `Place` also when it involves none: that is then the
place its doer is in. What the action gives off remembers that place too. So whoever was often cuddled in one room can come to feel at home
there.

## 3. Tests and factors

A **Test** is one of these parts, recognized by its key:
- `quantity` with `atLeast` and/or `below`, and of a reading also `atMost`, which looks at its raw amount
- `duringStage`
- `nearItsEnd`, true or false: whether `nearSecond` is there (section 13). Every system that looks at such a test reads `LastDays`
- `expects` a Dimension of a role (`about`), with `atLeast` and/or `below` (Self's own expectation), and `firsthand` when only what it lived
  through with that very one as its partner counts. Only the Doer or the Other can have been that
- `circumstance`: a named `CircumstanceDefinition`, whose `onlyWhen` is a list that must all pass
- `anyOf` / `noneOf`: a list of the tests above. They don't nest in each other; use a circumstance. Circumstances can't
  refer to one another in a loop.

A list called `onlyWhen` passes when every test in it passes. An empty one passes.

A **PartTest** asks something of one part of a body: `channel` with `atLeast` and/or `below`, `wentToward` a direction, or `growsFrom` a
region (it or what it is on begins there). `where` is a list of them that must all pass.

A **Factor** is a number from 0 to 1: a `quantity`, `howWellOr` (how well an action was done, or this when nobody played it as a game; only
in what that action emits), `newness` of a role (how new that one is to Self, by section 9; 0 when nobody has the role), or `expects` + `about` with `side` Good or Bad (the size of a good expectation, 0 if it is bad, or the reverse,
and `firsthand` as above), through a `curve` (Linear, or Saturating 1-(1-x)^2, or Steep x^2), optionally `inverted` (1 minus the result). A
list called `scaledBy` is their product, 1 if empty.

A `quantity` that is a reading of what is between two (section 7) says in `about` toward whom Self has it, `Partner` included. Without `about` it
is the greatest there is toward anybody.

`quantity` tests and factors may say `of` a role; the default is Self. A signal read by a test or factor is its highest
current exposure. A quantity the entity doesn't have fails its test, is 0 in a factor, and as a cause pushes nothing, not even through
a Centered curve. So having no such gene is different from having it at 0.

Of a guest only visible states and traits can be read, as last seen (`LastSeen`), and never its genes or what it expects. What it is, for
what is expected of its kind, is there too. If its home didn't say, nothing is expected of it for its kind. `firsthand` never looks at a
kind. Of a thing that a friend brought only visible states can be read too, as they were when it was brought.

**Self** is: in an influence, drive or dimension, the entity itself; in `watchingScaledBy`, the one that watches (Doer and Other are whom it
sees); in a pairing, a home's own creature; in a home's policy, that home; in an action, the Doer; in `declinedWhen`, Other; in a thing or
place kind, that thing or place; in an illness, the ill creature; in a happening, its place, or the creature that an Anniversary is about.

## 4. Causes

`InfluenceDefinition`: `cause` (Gene, Signal, State, Trait or Reading), `effect` (State, Trait, or a Channel or Direction of parts `where`
that passes), `during` (Egg, Hatched or Both; Hatched when left out), `strength` `strengthPer` a Timescale (a unit, not a schedule),
`responseCurve` (Linear x, Centered 2x-1, Saturating, Steep), `onlyWhen`, `scaledBy`.

- An influence stays inside one entity: cause and effect are both Self's. Only emissions cross between entities.
- Roles other than Self are allowed only when the cause is a Signal, because only an exposure knows who was involved.

**States** have `describes`: Creature, Thing or Place. A creature has every Creature state whose `during` is its phase, unless its species
lists some in `startsWith`: then it has those. One that is `onlyIfNamed` only those have that list it, and listing it says nothing about the
others. A thing or place has only those its kind lists there (state, level). `startingLevel` is the default. `restingLevel` with
`halfLifeHours` are optional together; without them a state stays where it is put. Lifelong traits may have them too, so muscle can waste.
Rule of thumb: if it returns to rest by itself in hours or days, it is a state.

**Signals** are what an entity is exposed to. An exposure keeps its participants, so nothing is added up before rules that
ask who did it have run.

## 5. Where signals come from

An **Emission** part: `signal`, `level`, `to`, `onlyWhen`, `scaledBy` (roles allowed), and either throughout, or
`afterSeconds`: for that long after a successful end.

| Emitter | `to` | When |
| --- | --- | --- |
| Action | Doer, Other, Thing, Tool, Place, Bystanders | while it is done |
| Action that is a contest | Best, Rest | only afterwards |
| Happening | Everyone (creatures in reach), Things, Places; an Anniversary also its Doer | while it lasts |
| ThingKind | Inside, Holder, Around | always |
| PlaceKind | Inside, Next | always |
| HomeKind | Inside: in each of its places (section 11) | always |
| Illness | Bystanders | while ill |

An action that involves no Place can give something to the one it is done in.

So a box shelters whoever is in it, a spoiled apple gives a different signal from a fresh one, and a cold can be caught.

- **Around** a thing is every creature, egg and thing in the same place but itself, held or inside something or neither, and the place.
  So a stove warms a room and whoever is in it, and one apple can spoil the next.
- **Next** to a place is whoever and whatever is in a place that a passage joins to it, at the emission's level x the passage's `openness`.
  It isn't given to that place itself, and is never handed on: what a garden gives reaches the room beside it and not the one behind that.
- **Through things.** What is given Around, or by a place, is also multiplied by the `letsThroughScaledBy` of every thing that has either the
  thing that gives it or the one that receives it inside, and not both. A kind that says nothing about that lets all of it through.

`HappeningDefinition` (thunder): `onlyWhen`, `chancePerHour` p, `shortestSeconds`, `longestSeconds`, `reaches` Place or World. It gets
one chance every `happeningChanceEverySeconds` c when it isn't already under way, 1 - (1 - p)^(c / 3600), drawn by happening, place and
moment, so a busy world has no more thunder than a quiet one. One that reaches the World is drawn once, not per place, and its tests may
read only cycle signals. What it `makes` is put in its place, or in every place when it reaches the World, by Surrounding as it starts or
ends: autumn leaves piles of leaves. `CycleDefinition` (daylight, winter): gives one signal to every place from local time: `period` Day or Year, or `everyHours` for one that keeps
a time of its own, such as the sea; `peaksAt` (share of the period), (1 + cos(2 pi (x - `peaksAt`))) / 2, with x how much of the period has passed: of the local day, its seconds / 86400, and of the local year (the days
before today + that) / the days it has. Of `everyHours` e, with q = (createdAt + t + localOffset) / (3600 x e), it is q - floor(q). The local time offset is an input. Places pass their signals to who is inside
through ordinary emissions, scaled by the place's own states.

**Rain and storms** are happenings like any other, and nothing in here is made for them. In the samples they come over the whole world by
chance and give `Signal_Rain` to the places, a storm more of it than rain does.
- A kind of place under the open sky hands that on to whoever is in it, as far as its `Openness` lets it, just as it does with daylight. A
  den and a room say nothing of rain, so none falls there. Thunder is given to everyone, and so is heard in a den as well.
- Rain makes wet. Who is wet grows cold, also in summer, for as long as it takes to dry, and that goes on after it has come in. Thunder
  frightens whoever is easily upset, and hardly anybody else.
- It goes in by itself: being wet is a reason to seek shelter, like being cold or upset, and whoever sleeps wakes of the cold as in any
  night. So the worst weather there can be makes nobody ill who can get under a roof. `test_surroundings.py` plays nights and weeks of it.
- Snow is rain in the depth of winter (`Signal_Winter`), which is for whoever draws it to say. It does the same.

**Birthdays and holidays** are happenings that `comesOn` certain days instead of by chance. What they give, make and teach is like that of
any other.
- The local day at second t is floor((createdAt + t + localOffset) / 86400), by the offset there is at t.
- **The first day is saved as it is lived.** Whoever hatches, meets somebody, dies or hears of a death has the `localDay` there was then saved
  with it. Everything that comes round is counted from that date, so it is the same wherever its player has gone since. Section 14 says what a save
  gets from before that was kept.
- A date comes round once a year. An Anniversary comes every `everyMonths` on the day of the month of its first day. The first day itself is
  none: a birthday comes `everyMonths` after hatching at the soonest. In a month without that day it is the last one.
- **What is kept** is `heldDay`, the local date on which it last fell. There is one for each date, or one for each place (`heldIn`) when the
  happening `reaches` a Place: such a feast comes to every place, once each. For each creature there is one for each day it remembers.
- At each boundary, for each of these, by dates alone: D is the last day it fell on that isn't after today. If `Calendar` has nothing of it
  yet, `heldDay` is yesterday. If D is after `heldDay` and is today or yesterday, it begins as soon as its `onlyWhen` passes, and `heldDay` is
  D. If D is after `heldDay` and longer ago, `heldDay` is D and nothing begins. `heldDay` never goes back.
- So it comes exactly once. When the phone was off the world lives through that day afterwards, as through any. A clock that goes back finds
  it held already. A day that travel left out altogether is made up for the day after. And when newer rules let it come more often or less,
  it goes on from the next day by those, for everybody who lives.
- Its Doer is the creature it is about. Whom that one met or lost is only there to be asked about in its tests: what it gives off doesn't
  name them, so they get no credit for a day they had no part in. The end is drawn between its two durations, as for any happening.
- A friend from another world is remembered like anybody, each in their own world by its own calendar. That somebody elsewhere has died is
  known only when their home says so, which it does of whoever was a partner here (section 9). The day of that loss is the one on which it
  was heard.

**Order:** cycles give their signals to places; happenings start and end; happenings emit; place kinds emit, and with them the homes they are in;
everything else emits. Only happenings, place kinds and home kinds may read signals in their emissions and tests: a happening only cycle signals, a place
or home kind only those of cycles and happenings. So nothing waits on itself.
- Two places that are Next to each other never wait on each other, because neither of them receives what the other gives.
- A place does receive what a thing gives Around, and what an action gives to its Place, but only after it has given off its own. If that
  were a signal it reads, it would have to wait, or would read half of it. The build refuses that: such a signal needs a name of its own.
- States and `openness` are read as they are at the boundary, so what a signal does to them counts from the next one on.

**An exposure** holds: signal, level, receiver, source (the activity, happening, thing, place, ailment or after-effect), its definition,
participants, and the dimensions any expectation used in working out its level. The same signal from one source to one receiver is one
exposure, at its highest level. Participants: an action's own, and the place it is done in; a happening's Place; a thing's Thing and Place;
a place's Place, also for whoever is Next to it; an illness's ill creature as Doer. After-effects have their receiver, level and
participants fixed when the action ends, so an eaten apple can still matter.

**Whereabouts** (Creature, Caretaker, Thing): exactly one of in a Place, inside a Thing, or held by an Agent. No loops.
Being inside counts as being in the place that contains it.
- **Before anybody or anything goes, whoever and whatever is in it or held by it gets out** into the place it was in. That is so however it
  goes: used up, taken away by the player, dead, or let go into a herd. So nobody is ever left nowhere.
- What moves takes along what is in it and held by it, all the way down. So whoever moves something looks there first. If somebody in there
  may not be moved so, such as a pet by anything that `sparesPets`, or into a home that doesn't let them in, nothing moves.

**Passages** join two places of one home, one at most for each two, the same from either side. Each has a kind (a door), with its
`travelSeconds`, and an `openness` that stays as it is until an action's `leavesOpen` changes it. A home that has none is open throughout
for whoever goes, and nothing gets from one of its places to the next.
- **A way that is only there at times**, such as a bar of sand that the sea covers, has an `onlyWhen` in its kind, which reads the signals of cycles and nothing
  else. While it doesn't pass the passage counts as shut, for whoever goes and for what is given Next, and its `openness` stays as it is. It is looked at as
  somebody decides, and again as the intent is settled: if the way has gone meanwhile, Failed. Whoever is beyond it stays there until it is back, so a place
  that can be cut off needs a shelter of its own.

## 6. Time

Time is whole seconds since the world was created. The world is a chain of **boundaries**: every whole minute, and every
second where an input takes effect or something starts or is due: an activity, happening, after-effect, window, life stage,
trace deadline, ailment deadline, or an intent to settle. A **step** [s, t) goes from one boundary to the next, 1 to 60 seconds.

**At a boundary, at once.** The pet's answer to a touch comes from here.

| # | System | runsFor | Does |
| --- | --- | --- | --- |
| 1 | Receiving | World | Applies this second's inputs in order, one after another (sections 11 and 12) |
| 2 | Starting | Creature | One just begun: starting levels, body, a founder's genome by its species and a line of the home it begins in, a child's genome from its pairing. A founder's egg is as far along as one that has lain there for a while. It hatches at once if its species has nothing to wait for. One that lives already: what newer rules add (section 14) |
| 3 | Resolving | World | Ends what is over, also when somebody in it has died or is no longer what it is for; then lets out whoever is in things that are gone and takes those out; settles intents, starts activities, moves things |
| 4 | Dying | Creature, hatched | Section 13, and keeps a last portrait |
| 5 | Portraying | Creature | A portrait when a stage begins at t, or it hatched |
| 6 | Surrounding | World | Section 5: happenings, then every exposure for the coming step |
| 7 | Deciding | Creature | When idle, or when something began that concerns it (Deciding again, below). Writes an intent |

**Across the step, once its end is reached.**

| # | System | runsFor | Does |
| --- | --- | --- | --- |
| 8 | Physiology | Creature | States; notes what each push did |
| 9 | Wearing | Thing, Place | The same for things and places, without the note; marks a thing whose kind says `goneWhen` as Gone |
| 10 | Development | Creature | Traits, and the measures and evidence of each part |
| 11 | Committing | Creature | Whatever a window has closed on by t |
| 12 | Hatching | Creature, egg | Hatches when `hatchesWhen` passes |
| 13 | Aging | Creature, hatched | Notes that the end of a long life has come near (section 13) |
| 14 | Sickening | Creature, hatched | Ailments begin and end |
| 15 | Learning | Creature | Section 9, and the experiences it keeps |

- Each system finishes for every entity before the next begins, and reads all its inputs before storing anything. Rates use
  values from the start of the step: a system that needs a component another has already moved declares `readsAtStart`. Learning does, for all
  that says how readily a creature learns.
- A world that is saved or shown has finished the first half of its last boundary.
- **A boundary is saved as one, or not at all:** the inputs it applied and how far back others are refused, what was settled, approved, promised and
  delivered, and whoever begins, with all that Starting gives them. So an app that dies in the middle finds the world as it was before, with the
  inputs still to come. There is never a delivery without its egg, nor an egg without its delivery. **Nothing is told to another phone but
  what is saved already.** If the app dies between the two, that is as if the message had been lost.
- An intent from Deciding is settled at a boundary `intentSettlesAfterSeconds` later. After one that Failed or was Declined, the creature decides
  again no sooner than `retryAfterSeconds` after that, unless something begins that concerns it.
- **Deciding again.** A creature that is doing something goes on with it, unless at this very boundary one of these began and it does nothing that
  dulls noticing: something was done to it, wherever that was done from, somebody gave a sign in its place, a happening that gives something off reached its place, or a
  caretaker came, anywhere in its home that a way leads to, or one who was in its place up to now has gone to another that a way leads to, or to another home, or one whom it had seen somewhere else is in its place now, unless it has only just begun what it does. What others do by themselves never makes it think again, or two in one place would never let
  each other finish anything. If what it then wants most is what it is doing already, with the same ones, it goes on with that.
- **On its way.** A creature with an intent that isn't settled yet decides nothing else until it is, but for one thing: if at this very boundary somebody began to give it a sign, as its Other, or a caretaker who was in its place up to now has gone to another that a way leads to, or to another home, and it does nothing
  that dulls noticing. Then it decides again from where it still is, and what it chooses takes the place of that intent, unless it is the same with the same ones. So whoever is on its way to an apple hears a call, too, and sees that somebody leaves.
- **Whoever is held decides nothing:** a creature that is the Other, or a rival, of something that `occupiesOther` waits until that is over. Only a
  caretaker can begin something that `occupiesOther` with one that is held already. Another creature that tries has Failed. Whoever only lives through a visit still hears a call (section 12).
- **What reads a level at a boundary reads it as it is by then.** In one thing that isn't enough: weariness of what has just ended is only written at the
  end of the coming step, so Deciding adds it itself for whatever of its own ended at this boundary (section 10).
- Thresholds (tests) are looked at only when their system runs. Crossing one mid-step makes no boundary. That is the rule, not
  an approximation to be corrected. Only deadlines make boundaries.
- Windows and stages are half-open [opens, closes). Their ages are counted from Beginning or from Hatching as each says in `countsFrom`, and
  one that isn't a whole number of seconds counts as the nearest that is. Dead creatures are skipped by everything, and so is what they were
  doing: it gives nothing off any more.

**Arithmetic.** One bit more or less is enough for another choice and so for another life. So whatever lives a world uses + - * / and the square root on
64-bit floats, which are the same everywhere, and works out everything else from these in this way and no other:
- 2^x is 0 below -1070. Otherwise n = floor(x + 0.5), r = (x - n) x 0.6931471805599453, p = 1, and then for k from 14 down to 1: p = 1 + r x (1/k) x p. It is p x 2^n,
  which is exact.
- ln x: x = m x 2^e with m at least 0.5 and below 1. If m is below 0.7071067811865476, m is doubled and e is one less. s = (m - 1) / (m + 1), q = s x s, t = 0, and then
  for every odd k from 25 down to 1: t = t x q + 1/k. It is 2 x s x t + e x 0.6931471805599453.
- The cosine of a turns: a is taken to between -0.5 and 0.5 by a - floor(a + 0.5), and made positive. Above 0.25 it is 0.5 - a, and the sign is turned. Up to 0.125 it is the
  series of the cosine from its term with n = 20 down to 2: t = 1 - q x t / (n x (n - 1)), q being the square of a x 6.283185307179586, n even. Above that it is the series of
  the sine of 0.25 - a in the same way, from n = 21 down to 3, times that angle.
- **Floats are added one after another,** each sum rounded, in the order that is written. The pushes on one state or trait: first those whose cause is no signal, by the name of the
  influence; then exposure by exposure, by the name of the signal and then the id or serial of what gives it, and for each of these by the name of the influence. Names
  are compared letter by letter.

**Chance.** A draw is a number u with 0 < u < 1 that depends on nothing but what it is drawn for: the world's seed, the name of the system, the second, the entity, what it is for, and
whatever tells it from others of that kind. All of that is written as text with the character U+001F between, and hashed with SHA-256. The first 52 bits of
that as a whole number, plus one half, divided by 2^52, is u. What each draw is for and by what, as it is written there, is in `simulation/`, where each is a call of `chance`, and in
the golden lives. A whole number from a to b is a + floor(u x (b - a + 1)).

**Ids** and serials come from one counter, in the order in which things are brought about: a home, then its places in the order of `opensWith`, then whatever the next
input brings. So an app knows in the first second what id something will have.

**Inputs** are records: id, second, sequence number, payload. The same id twice does nothing. All inputs of one second are applied
together, so the second still being lived is never processed: advancing to now stops before it. An input for a second already done takes
effect at the earliest one that isn't. If the device clock goes back, the world waits.
- **A world that goes on from a save,** because the app had ended or on another phone, first ends whatever visit was under way. As a restored copy
  it also draws a new `branch`. An app knows a restored copy by a mark in a file that is kept out of backups: if that is missing, the save has come
  from elsewhere. Should it ever miss one, no agreement depends on that. Each time it goes on it draws a new `run`.
- An applied input is remembered for `inputsKeptHours`, by the world's own clock. As Receiving forgets older ones it moves `refusesBefore` to
  max(refusesBefore, now - inputsKeptHours), and saves that. An input from before then is refused, because it could have been applied and
  forgotten. So nothing a player asked for is ever done twice, also when newer rules keep inputs for longer: that saves more from then on
  and brings nothing back.
- What another phone tells is stamped with the second at which it gets here, so that isn't enough for it. It is recognized by its own
  keys: a visit, the number of an event, an offer, a pairing, or two partners with which turn of theirs it is and in which visit that was said.
- A message that needs something that isn't here yet waits among the pending inputs, for as long as those are kept.
- A world in which nothing has been lived has no `lastBoundary`. Its first inputs are those of second 0.
- **Requests**, from the player: Act, Stop, ComeHere, GoAway, AddThing, MoveThing, RemoveThing, AddPlace, AddPassage, AddCaretaker, EstablishHome, ChangePolicy,
  MoveCreature, NamePet, Found (only while no pet lives in the world, section 11), Consent, Withdraw, ClaimEgg, ClockOffset, WarningSeen, ConfirmAbsence
  (needed before the world crosses a gap longer than `longestTrustedAbsence`). None can name what a creature inherits or how it is to grow.
- **Messages**, from another phone: Meet, ThingBrought, VisitEvent, BondTold, VisitEnds, OfferArrives, ApprovalArrives, Refusal. No player
  writes one.

True chance (`worldKey`, `secret`, `branch`, `run`, each phone's part of a `visitKey` and of an `offerKey`) is drawn by the app and comes in with an input, so
replaying the inputs still gives the same life.

**Advancing** never makes a boundary, so when the app was open changes nothing.

**One step for a state** with level x, rest r, half-life H, over h seconds, with f a push per second (strength / seconds in
strengthPer x response x scaledBy; every exposure is its own push) and F their sum: e = r + F H / ln 2, then
x' = clamp(e + (x - e) 2^(-h/H)). Without a half-life, x' = clamp(x + F h). The clamp comes once, last.
What one push did is that push alone: f H / ln 2 x (1 - 2^(-h/H)), or f h. If the clamp cut the result, the pushes toward
that end are scaled down equally until the total is what happened. So opposite pushes both count, even when they cancel.

**Chance** is a pure function of (world seed, system, second, entity, purpose, and the ids of whatever is being drawn for). A part's
position is never used, and neither is the order in which anything is stored or gone through. Whoever has no id is drawn for by what it is
(section 18). Unrelated draws can't shift each other. Only systems declaring `usesChance` are handed it.

**What is made first.** Ids and serials come from one counter, and draws are for ids. So everything that is made in one step has its turn:
- **Names** go letter by letter, and entities, activities and happenings by their id or serial, the lowest first.
- **What a definition lists** has no order by being written in one. Wherever one is needed, also to multiply and to add up, it is that of the
  export ([EXPORT.md](EXPORT.md)), and the build reads every list in it.
- **Receiving** does each input whole before the next: by second, then by sequence, then by id. An EstablishHome brings the home, then its
  places by the names of their kinds, one of each, and then joins its passages. Those have no id: two places are what tells one from another, and
  no two are ever joined twice. So whoever asks for several things in a world's first second can count on which id each will get. A Found
  brings the home first, in just that way, if there is none of its kind yet, and then the egg.
- **Surrounding** first ends what is over, by serial. Then come the days that come round: by the name of the happening, then by the id of the
  place or creature it is held for, then of whom it is about. Then what comes by chance: by name, then by the id of the place. Each that begins
  takes its serial before anything it makes.
- **Resolving** first ends what is over, by serial. Of each, what goes on afterwards comes first, emission by emission and of each by the
  ids of its receivers, and then what it makes. Then intents, in the order in which they are settled (section 8). What fails takes a serial then.
  What begins takes one after all that it ends, and before what it makes.
- **What is made** comes making by making. Of each, place by place if it is for several, and as many as it says, one after another. So of two
  things of one kind that come in one second the first has the lower id, and is another thing for good.

**What replay promises:** the same starting world, rules version, seed and accepted inputs give the same life. A forecast,
for widgets and notifications, is a copy of the world advanced with no further inputs. It is thrown away afterwards, and is
only true if nobody does anything. So a warning it makes says who is ill, with what and since when. If that never came true, having seen it
counts for nothing.

**Cost.** A quiet day is 1,440 steps, a year 525,600. The simulation may skip or batch only where the result is identical. The
main app writes timelines and saves; a widget reads them and doesn't simulate.

## 7. Development

- `TraitDefinition.aspect`: Body or Character. A Character trait can't use an Irreversible window, and has both
  `playerSeesLow` and `playerSeesHigh`, because neither end is the good one.
- Plasticity, u from 0 to 1 across the window, f what is left after closing (0 if Irreversible): Constant 1;
  Falling 1-(1-f)u; Peaked f+(1-f)(1-|2u-1|). 0 before opening, f after closing. Each step uses its midpoint.
- Traits move by push x plasticity, as a state without rest (or with, if it has one).
- A trait has one level for the whole creature. What parts of a body have is below, and each part goes through its windows by itself.

### What is inherited

A genome is two sets, one from each parent. A set has blocks, at most one variant of each `BlockDefinition`. A block has occurrences: alleles
(a gene and a level) and sprouts (where a part is attached, how it is turned and which side of it is up, and levels by channel and direction).

- **Addresses.** An occurrence's full address is its block and its address there. The same one means the same inherited thing, in any
  world and any species: the same gene, or a sprout on the same thing and on as many sides. It never depends on who carries it or on a
  place in a list. A founder's are written in its species or its line. A new one is a print of where it comes from: the first 32 letters, in hex, of the
  SHA-256 of genetic origin, which set, mutation, block of its source and address of its source, put together as for a draw (see below). So
  what came about separately never shares one, and it is as long after a hundred generations as after one, however often a copy is copied.
  Addresses are compared whole. In a story of the ontology one can be written out instead, for whoever reads it.
- **Showing.** Two alleles at one address give their mean (Blended), the higher (HigherWins) or the lower (LowerWins). An unmatched one
  is paired with itself (Alone) or with 0 (AgainstNothing). Over all addresses of a gene: the sum, at most 1 (Added), or the highest
  (Highest).
- **Lines.** A founder comes of a `LineDefinition`. Those it can come of are the lines of its species that are `foundIn` the kind of its home, by
  their names, letter by letter. With n of them and a draw u it is the one at floor(u x n), counted from 0. The draw is one of Starting for this
  creature, with the purpose `line`, and has nothing to do with those for its genome. Where no line is found nothing is drawn, and it has what its species says.
  - Its home is that of the place it is in as Starting gives it its genome. By then all inputs of that second have been applied. So whoever is
    moved in the very second in which they are found comes of the home they were moved to, and whoever is inside a thing or held by somebody then of
    the one that those are in.
  - What the line gives in `foundsWith` takes the place of the same block of its species, whole. All else is its species'.
  - Which line it was is kept in its `Lineage` (`ofLine`), for whoever shows where it comes from. No rule goes by it, and whoever descends from two lines has blocks of both. Nobody asks for a line
    either (Game 13).
- **Founders.** Each of the two sets is drawn by itself: founderMean + founderSpread x t, t from a triangle on -1 to 1 peaked at 0, clamped.
  So two of one line are plainly of a kind and never the same. Two lines give different addresses, so their parts are matched with nothing:
  a child of both has the whole of each block from one of them, and its body, its color and its marks halfway between the two.
- **Passing on.** For each block, one of the parent's two, whole, with equal chance. If one of its sets lacks the block, that is what is
  passed on half of the time. A block that holds an `Unknown` stops here: it is handed on as it is.
- **Mutating.** Each `MutationDefinition` happens or doesn't to each occurrence it fits (a Shift in sprouts to each level), with chance
  mutationChance x scaledBy, read from the parent's genes. All look at the block as it was received. Then, in this order:
  1. Shift and Move: how far is a uniform draw within +/- mutationSize, for a Move one for each coordinate: `along`, `around`, `leaning`,
     `turned` and `rolled`, of which one that was left out counts as 0. All that fall on the same level or coordinate, by whatever mutations,
     are added up first. Then a level is clamped, once, and a turn goes round. So does a hue, which is a place on a circle too (see "What goes
     round").
  2. What is added is the same in all that isn't said here, where its measures start included. Copy adds the same on the same thing, beside
     its source: `along` and `around` are each moved by a draw between half of mutationSize and all of it, either way. `around` goes round. An
     `along` that would pass 0 or 1 goes as far the other way instead, so at the root of what it is on a copy sits further out, and at the tip
     further in. If that would pass the other end it sits at that end. So a copied part never sits exactly in its original. Extend adds one
     with the same levels at the far end of its source (`along` 1, not mirrored). Graft adds one with the same levels by another sprout, and
     goes into the block of that one. Which one is a draw u from all of the set as it was received, without the body itself and without blocks
     that hold an Unknown: put in order by block and then by address, each compared letter by letter, it is the one at floor(u x how many
     there are), counted from 0. Half the time it is beside it, on the same thing and as far away as a copy, and otherwise on it, anywhere
     along and around. It is mirrored if its source is there on both sides, or what it is beside is, but not where all that is on something is
     there twice anyway. So a pair stays a pair wherever it goes, and what was one can become two. `copiedFromBlock` says where it came from
     if that is another block. A block with an Unknown neither gives nor gets one. They come in the order of a draw each has for that. One
     that would go past additionsPerPassing, mostOccurrences or deepestBranching doesn't happen, and the next is looked at.
  3. Lose is looked at for whatever was there before the additions, all at once. What is lost goes with all that is on it as the block is
     after 2, also with what has only just come there. So it makes no difference which is looked at first. If that would leave a block that had
     sprouts without any, none of them goes this time: from nothing nothing could ever grow there again.
- **The body itself** is one of the sprouts: the one attached to nothing. Shift reaches it like any other, and Move only how it leans and
  turns. It is never copied, extended or lost, and nothing is drawn for that. So whatever a family comes to, there is always one body, and
  one only.
- **Where parts can come to be.** A new sprout only ever comes beside or on one of its block. So a block never gets to a region that no founder
  has it on, and what a family can come to on one region is bounded by how much its own blocks gain (section 17).
- **How families stay readable.** Each sprout can be gone again each time it is passed on, with all that is on it, and a block gains one at most. So
  the more there are, the more get lost, and families wander about well below their limits, now simpler and now wilder than their parents. The samples' numbers are chosen for that, and
  `uv run python tools/tests/breeding.py` shows what they come to after 1, 5, 20 and 100 generations, in circles of friends who begin with
  founders of different lines.
- **Every draw says exactly what it is for:** genetic origin / set / mutation / block / address / which level or coordinate / whether, how far, or
  which first, and for a graft by which one, and beside or on. Which variant of a block is passed on has origin / set / block. So no two are ever the same draw, and twins get the same.
- **How it is drawn.** Two phones have to come to the same last bit, so this is exact. A draw u is above 0 and below 1. Its parts are written one after another
  with the character U+001F between, as UTF-8. The first 52 bits of the SHA-256 of that, plus a half, divided by 2^52, are u. Names are without `life:`.

  | Drawn | Its parts |
  | --- | --- |
  | Which variant of a block | origin, set, block, `which variant`. The first set's if u is below a half |
  | Whether a mutation happens | origin, set, mutation, block, address, target, `whether`. It does if u is below its chance |
  | How far, and what comes first | the same with `how far` or `which first` at the end. For a graft also `by which` and `beside or on`: beside if below a half |
  | A child's species | origin, `species`. The first parent's if below a half |
  | Luck in a contest on a visit (section 12) | `visitKey`, the number of the event, the side |

  The set is `First` or `Second`. The target is the channel or direction for a Shift in a sprout, the coordinate for how far something moves or sits beside its source, and
  otherwise `all of it`.
- **From a draw to a number.** How far is (2u - 1) x mutationSize. Between half of it and all of it, either way, is x = 2u - 1, and then mutationSize x (x + 1) / 2, or mutationSize x (x - 1) / 2
  when x is below 0. Going round is x - floor(x), and 0 should that come to 1. What falls on one level is added up in the order of the names of the mutations, and a gene that
  shows at several addresses in the order of its blocks and then its addresses.
- **All that is added is in one order,** genes that are copied among them, by the draw each has for what comes first. What is added is a copy of its source as that is after 1.
  `additionsPerPassing` counts sprouts alone.
- **To compare with.** For the origin `alder/1/2/c0+birch/1/2/77/origin/1` and its set `First`: which variant of `Block_Back` is 0.9386144351491755. Whether `Mutation_SproutMove` happens to its `bud` is
  0.9787557861760384. How far that would go `along` is 0.13669863218663114, which for a mutationSize of 0.1 is -0.07266027356267378. The child's species is 0.7844547137918388. And what
  `Mutation_SproutExtend` adds to that bud is at `dd90fbf800224535212a32137919ff82`.

### Growing a body

A body is the species' core with parts on it. No mutation touches the regions of a core. A genome says nothing about minds, actions or homes.

- **The body itself.** How the core is shaped is the first part, whose sprout is attached to nothing: how tall and broad it is, how far it
  winds, how large its head is and how long its neck, its color and its marks, and by `leaning` how far it leans over from standing upright.
  All its regions go along with that. It has a block, measures and a place in `Body` like any part, and settles in the same windows. So one
  can be squat, tall, hunched or winding. A push is for it and for every part alike, unless its `where` says otherwise: what is for some
  region passes it by, and `bodyItself` is for it alone or for all but it. So one can be fed broad without its eyes growing wide.
- **It takes after both parents.** Its block is `Blended`: each measure goes toward what lies halfway between the levels of its two sets, and
  it leans and turns halfway between them from the start. Hue and `turned` go by the circle (see "What goes round"). What only one set speaks
  of goes by that one. Every other part is of one parent or the other, because no two parts can be mixed. For that every species has the
  body itself in the same block at the same address: any two can have young together, and there is always one body.
- **Scale and proportion.** How large all of a creature is, is a trait (body size), and everything on it is drawn at that scale. The measures of
  the body itself are proportions: how tall for its breadth. How thick the down on it is, is a trait too (its coat), which the cold thickens
  and which keeps it warm. Down as a measure is for the parts on it. So neither is ever said twice.
- **What it isn't.** It goes no direction, joins nothing, and nothing is attached to it but by a region. It isn't counted in `mostParts`,
  takes nothing of any allocation, and no reading gathers it. So how it is shaped never decides what a creature can do, or have done for it.
- **A face** is parts like any other: eyes, a mouth and teeth are sprouts on two regions at the front, with channels that say how much of a
  part is an eye, how wide it opens and how hard it is. So they can be copied, lost, grow huge or turn up elsewhere. Between those two is a
  region that takes no parts. What must be read on anybody shows there or on all of the creature (section 15).
- **Legs** are parts too, on a region of their own along the underside, in a block of their own. So a child has all the legs of one of its
  parents, and they can be copied, branch, grow long, turn up elsewhere or get lost, down to none at all. The feet are another region, which
  takes no parts: whatever somebody stands on, what shows there shows.
  - What sits on that region and is at least as long as `Reading_Footholds` asks is a leg and reaches the ground. What is shorter is a bump.
    So a newborn has none yet, whatever it will have. Who has none goes along on its belly. How many there are says how it walks.
  - **No number of them is a lack.** Longer legs make the way shorter (`travelScaledBy`), and more to hold on with makes climbing less work
    (`effortScaledBy`). Who has none has just what there is without them, and nothing else ever asks about legs: no illness, no wish and
    nothing that a player does.
- **Marks.** `Pattern` is how much of them there is, `Marking` what they are like and `MarkHue` their color. What they are like is one line
  from bands to a single patch, so what lies halfway between two parents looks as if it did. The color of marks changes less readily from one
  generation to the next than that beneath them, so a family can be known by it.
- **Which way a part goes, and which side of it is up.** It begins like what it is on: going the same way, with the same side up. The body
  itself goes toward its head, and its back is up. Then it is turned three times, one after the other: round the way it goes by `turned`,
  clockwise as seen from where it goes to; over toward what is its upper side by now by `leaning` x half a turn; and round the way it goes by
  now by `rolled`. A region is turned by the first two in the same way, and has no `rolled`. Nobody can tell a round and straight part that is
  rolled from one that isn't. A curved one curves away from its upper side, and a flat one has that for its face: so `rolled` decides whether
  a horn curves back or forward, and whether a sheet lies or stands. The `Mirrored` one of two is the image of the `Original`.
- **What a genome says nothing of,** because it is older than that (`knownSince`) or its family never had it, isn't there at 0. A measure that
  is missing isn't that measure at its lowest, and no part comes up for a sprout nobody inherited. Nothing is ever filled in, and nothing is
  read from what is missing. Whoever draws it then does as without that measure, and always alike for the same body:

  | Missing | How it looks |
  | --- | --- |
  | The body itself, or one measure of it | As whoever draws it has it |
  | The whole block of legs, or a core without that region | On as many legs as whoever draws finds fit for its shape. With the block, and nothing in it that is long enough, on none |
  | `Marking`, `MarkHue` | Marked as its other looks suggest: one kind and one color for the same hue and pattern |
  | `Head`, `Neck` | A head of middling size for its body, and a neck as its height and breadth suggest |
  | `Pupil`, `White` | Round and large, and no white |
  | `rolled` | As at 0, because leaving it out means that |
  | A `startingLevel` of a sprout's own | It begins where its channel does |

- **On which core.** That of its species as it begins, for good: `Scaffolds` names it, and a portrait too. A core that was released never
  changes. Another shape is another core, and only bodies that begin later are built on it.
- **Which variant.** Starting takes one of the two variants of each block, by its `scaffoldExpression`: the one with more sprouts (Fuller) or
  with fewer (Sparer), and between equals one drawn from the genetic origin. Of a Blended one it takes both, or the only one there is.
  `Scaffolds` says which, for good. What parts go on
  growing toward is read there, and that choice is never worked out again. The other variant stays in the genome.
- **Which parts.** Each sprout gives one part, in the `Middle`, or two if it or anything it is on is mirrored: an `Original` and a
  `Mirrored` one, never one without the other. A sprout on a region the core lacks, or where that takes no parts, doesn't grow, nor does
  what is on it. They come in the order of how many parts are below them, then block, then address, each compared letter by letter. A pair
  counts as two and fits in whole or not at all. With the first that doesn't fit in mostParts it ends. After that no part comes or goes.
  The saved body is the truth and is never grown again.
- **Measures.** A part has the channels its sprout names, each from the `startingLevel` which that level of its sprout gives, or else from its
  channel's. So a newborn's eyes are wide from its first day, and no leg is. **Whoever hatches has a face:** in one and the same
  block every line has eyes in the middle of its head that begin wide (a Width of 0.45 to 0.7), or without eyes a mouth that begins as a broad
  smile, and nothing else there begins larger than a nub. What is eerie about somebody comes as it grows. A start goes along with its sprout wherever that is passed on,
  copied or grafted, and no mutation changes it. A measure moves as a state does (section 6), with the sprout's level as its rest, the
  channel's half-life, and the pushes on it. Only the time is cut: h x plasticity instead of h.
- **Directions.** A part whose sprout names none goes none: it has no evidence, and nothing of it is suppressed. In any other evidence
  starts at leaning x `leaningCounts`; pushes x plasticity add to it, and it never falls below 0. When their shared window closes the
  highest wins, and equals are drawn between. Channels that direction doesn't favor, and that aren't committed yet, are committed as they
  are, `suppressed`.
- **Joining.** Two parts are neighbors when one is attached to the other, or both to the same part or region. Parts on opposite sides are
  not, but a part in the middle can be a neighbor of both. Once both neighbors have committed at least `joinsAt` and went the same way,
  they join, and stay joined whatever `joinsAt` becomes. Nothing joins with nothing. All that are linked by joins are one surface. What is
  attached to what doesn't change.
- **What goes round.** A channel whose primitive `goesRound`, Hue and MarkHue, is a place on a circle: 1 is 0 again. The way from a to b is
  ((b - a + 0.5) mod 1) - 0.5, so it always goes the shorter way, and between two that are exactly opposite it goes back. A measure moves toward
  its sprout's level by that way instead of by b - a, a push carries it on past the end, and it is taken mod 1 where another is clamped.
  What lies halfway between two is a + half that way, a being the lower of the two, so that it is the same whichever parent comes first.
  Which color a place on the circle is, and which way they run, is for whoever draws.
- `CommittedBody` holds what can't change any more, by part: measures, the way it went, joins. Bodies lock part by part.

### What competes

How much would grow comes from genes, food and age, as above. How much can is another matter: an `AllocationDefinition` is one opportunity
that several channels share, in all parts of a body together. A full measure in one part takes `takes` of it, and a smaller one as much
less. How much there is of it depends on nothing but how many parts it is `sharedAmong`: 1 + (n - 1) x `furtherShare`, n being what that
reading counts and at least 1, or 1 for a body of any size if it says nothing. That is settled as the body begins, because parts neither
come nor go. No care makes it more, and with a `furtherShare` below 1 a copied part brings less than the one before. So what is held back is
how much of a body is one thing or another, and not how many parts it has.

- **What is taken** is worked out from the body: the sum over all parts of `takes` x measure. So nothing is saved for it, and nothing can be
  given back that is still there: what a window closed on, a direction suppressed or a join holds goes on taking its share for life. Only a
  measure that falls leaves room, from the next step on.
- **Sharing out.** In each step every measure's change is worked out first as if it were alone. What falls does so in full. What rises shares
  what was left as the step began: when all rises of an allocation together would take more than that, each is multiplied by the same
  factor, so that they just fit. A channel in several allocations gets the smallest of their factors. All of it is read from one snapshot,
  so no order of parts, channels or allocations ever decides anything.
- What parts start with is shared out in the same way as the body begins, from nothing. So no body has ever taken more than there is.
- A pet that grew before an allocation was there keeps all it has, also when that takes more than there is. Then nothing is left, and its competing
  channels don't rise until something falls.
- Two uses that hold each other back are the trade-off itself, and no loop that feeds itself: together they never get past what there is.

**The trade-off** is what the allocation `rulesOut`: a circumstance of which each test can pass, and never all. That is proven from `takes`
alone. No measure is above 1, so a reading that multiplies a channel comes to no more than there is of that channel in all parts together,
and one that counts parts with at least so much of it needs that much in each. So each reading that is asked for needs a least amount of
each channel. A ratio over the very parts that an allocation is shared among needs that for each of them. One measure can serve several
readings, so of each channel only the largest need counts. If that takes more than there is, with one part, with endlessly many and with any
number between, no body can be like that, whatever its parts. This goes for every rule that asks for such readings together, not only for the trade-off.
- A ratio over anything else proves nothing: for its size, a small body has a lot of surface with little skin. And where every part brings some,
  a reading that adds up all parts proves nothing either: enough of them can have any amount. Rule out shares.
- Taking out the allocation and its circumstance ends the trade-off. Besides the stories that claim it, nothing else has to change.

### Readings

A `ReadingDefinition` is worked out when asked, never saved and never pushed. Its raw amount R comes from:
- **A body** (`gathers`): a part that passes `where` gives the product of its measures in `multiplies`, 0 if it lacks one. Joined parts give
  their sum, as one. Then the Sum, the Largest, or the Count of all these. For the Longest each part counts by itself: of all lines of parts
  attached one to the next from the core outward, what the one that gives most gives in all. A part that doesn't pass `where` gives nothing
  there, and the line goes on through it. So one long tail isn't four short ones.
- **Who is there** (`includes`): Hatched, Eggs, Guests and Things in the same Place or Home, or inside the same Thing (`within`), however
  deep, each once, the reader included. Read of a box, that is what is in the box. Who lives there and has no creature that stands for it is
  in the place's `Crowd`, and that is added to Hatched and Eggs. Only a module writes it, so nobody who counts has to know which. With
  `needsAffordance` only things count that afford all of it. Of a home also Reserved, the places promised to children, and Places.
- **An age** (`ageSince`): days since Beginning or Hatching.
- **A ratio**: `portion` / `over`, raw amounts of readings and levels of anything else, or `whenNone` if `over` is 0.

- **What is between two** (`tie`): the days since they first (Known) or last (Apart) did something together, or that they have been partners
  (Partners), from `Relations`. With `caredFor` its level, and not the days, is multiplied by the good that is expected of the other in that
  dimension, firsthand, or by 0 if none is. So time brings it up, and how far it can come is how much they care. Toward somebody it has
  never done anything with, or who is no partner now, there is no such reading. Awaited is no number of days: it is how used Self is to that caretaker
  coming about now (section 9, When they come). WalkedOn is none either: it is 1 toward a caretaker who is in another place than Self by now and whom it last saw at most `walkingOnLastsSeconds` ago, by its `Sighting` of them, and 0
  toward any other. If Self began something in the second in which it last saw them it is 0 as well, because then it was Self who went. So `atLeast` 0 asks whether there is one. A tie that is
  Apart eases again: past R = fullAt its level is also multiplied by 2^(-(days - fullAt) / `easesHalfLifeDays`).

Its level is min(1, R / fullAt) x scaledBy. `atMost` looks at R. Gliding is such a reading, so two different bodies can both glide.

### Eggs

An egg is a creature that hasn't hatched: one identity throughout. Everybody begins as one, founders too, but for whoever is of a species that says
nothing in `hatchesWhen`.
- **It had lain somewhere already** for its species' `foundAtDay`, d days, when it gets here: in the grass if somebody finds it, or with a friend if two homes have agreed on it. Its `beganSecond` is that much before the second in which it
  gets here, and can be below 0. Starting gives it what it would have come to by itself. Its states and the measures of its body are as they would
  be after one single step of d days from how they begin, in which nothing pushed: x' = r + (x - r) 2^(-h/H), h being that time in
  hours, times the plasticity in the middle of it for what has a window. What has no rest stays as it begins. What a window closed on in that
  time is settled, at the first Committing. In the samples d is 2, and that is when `Window_InTheEgg` closes: whoever opens an egg at once sees somebody in the colors of their parents.
- **An egg is opened by tapping it, and in no other way.** In the samples `hatchesWhen` asks for `Incubation`, which is how far its shell is open, and for
  a signal that only a tap gives. Every tap brings it on by a twelfth, at once, and it stays as it is until the next. So an egg waits for as long
  as it has to, nothing bad comes to it, and none hatches while its player is away, whoever else sits with it. That only keeps it warm.
- **Taps are never too quick.** An action takes a second at least. Whoever taps several times within one asks for one `TapEgg`, and its
  `howWell` is how many twelfths that was.
- In `hatchesWhen` a signal counts as it reached the egg through the step that has just ended.
- What has `during` Egg or Both applies to it, and nothing else. An action reaches it only if `otherIs` names Egg.
- When `hatchesWhen` passes it hatches at the end of that step. What somebody was doing with it as an egg ends right then, at the same
  boundary and before anything more comes of it. States for one phase only are dropped, or begin at their starting level.
  Those for both go on.
- It never falls ill and never dies: Sickening and Dying aren't handed one. That is the game's rule (Game 10) and could be lifted.

## 8. Actions

`ActionDefinition`: `performedBy` (Creature or Caretaker), `during`, `shortestSeconds`, `longestSeconds`, and optionally: `involves` (which
of Other, Thing, Tool, Place it takes), `otherIs` (Egg, Hatched, Caretaker, Guest), `needsAffordance` (of the Thing), `toolNeedsAffordance`
(of the Tool), `placeNeedsAffordance` (of the Place, or else of the one the doer is in: one can swim in a pond), `leavesOpen`, `onlyWhen`
(roles allowed), `endsWhen` (tests), `exclusive` (one at a time per Thing and Tool; default true), `byHand`, `occupiesOther` (interrupts what Other
was doing), `declinedWhen` (tests, Self is Other), `moves` (part), `makes` (parts), `staysInside`, `fromAfar`, `answers` (a sign), `leavesHome`, `emits`, `effort` (Weight),
`effortScaledBy`, `durationScaledBy`, `dullsNoticing` (Level; sleep), `emergency`, and for creatures `appeal` and `hopes`.

**Life of an action:** an `Intent` (what an agent wants) is settled by Resolving into an `Activity` or an ended `Occurrence`.
- Claims on the same thing at once are ordered by who already uses it, then a seeded draw. The rest Failed. A thing is
  reserved while an exclusive activity names it; that isn't stored anywhere else.
- **A player's hand reaches whoever it is for.** When a caretaker is asked to do something, Receiving puts them in the place of its Other, or else of its Thing, and
  puts the Thing and the Tool there too, unless somebody is inside. That is as if they had come (below), if they weren't there.
  - **A call carries.** An action that works `fromAfar`, such as a call, leaves its caretaker where they are, if a way leads from there to where its Other is at that boundary, by the
    rule of Going somewhere (below). Starting then doesn't ask that the two are in one place, and being apart isn't letting go of anybody. What it emits to its Other
    reaches them there, and its Bystanders are those who are where the caretaker is. Without a way, because a door is shut or they are in another home or nowhere, they are put there as for anything else.
- Starting checks that participants are there and alive, affordance and `onlyWhen`. In reach means in the same place. What a creature's action
  `moves` DoerToOther goes to an Other anywhere in its home that a way leads to, and is there as it starts. For a thing
  remembered elsewhere, the doer first goes there. If it isn't there: Failed, and it forgets that sighting. A Tool must be with the doer or
  in the place where it is done, and is another thing than the Thing.
- **Going somewhere** takes the World's `travelSeconds` in a home without passages. In one that has any, it goes through
  passages that aren't shut, by the way that takes the least time: the `travelSeconds` of all on it together, however many they are. With no
  such way it is no candidate. How long it takes is settled as it chooses. As it arrives some way must still lead there, whichever that is:
  without any it is Failed. Nobody is ever in a place on the way, so which of two equally quick ones it took makes no difference to anything.
  What a player moves by hand goes anywhere.
- `leavesOpen`: at Completion, the passage between the place the doer is in and its Place gets this `openness`. Nobody has to go to that
  Place for it. Without such a passage: Failed.
- **Its own place** is one a creature can choose for an action that involves a Place only if that needs something of the place or hopes for something from it: one can
  sleep or look out where one is. Going somewhere for its own sake is going somewhere else.
- A creature's end is drawn between the two durations at the start. If the action has `endsWhen` it is the longest: then it goes on for as long as there is
  reason to. A caretaker's is its Stop, or the longest.
- **Letting go holds.** Everybody has one intent, and the last one asked for counts. If a caretaker's Stop is replaced by an Act in the same second, the new intent has `stopsFirst`: what they
  were doing ends as the intent is settled, whatever becomes of it. And a caretaker who is somewhere else than whoever they do something with has let go as well: Completed after
  `shortestSeconds`, else Interrupted. So holding another pet in another place is letting go of the first.
- **Completed:** its time was up, the doer chose to stop or `endsWhen` passed after `shortestSeconds`, or it used up the thing.
  **Interrupted:** any earlier or outside ending, also when its doer or Other dies or is no longer what it is for by `during` or `otherIs`.
  **Declined** and **Failed:** it never started. After-effects follow Completed only. What it emitted while going on counts either way.
- `moves`: `what` (ThingToDoer, ThingToOther, ThingIntoTool, ThingToPlace, DoerIntoThing, DoerToPlace, DoerToOther) and `at` (Start or
  Completion). ThingToPlace puts it down in the Place, or where the doer is if the action involves none. Nothing goes into itself or into
  what is inside it: Failed. An agent inside a thing gets out when it starts an activity, unless that has `staysInside` or involves that
  thing. An agent puts a held thing down when it starts an activity that doesn't involve it, as Thing or as Tool, and has no `staysInside`. Given to a creature, a
  thing is held; given to a caretaker, it is put in the caretaker's place.
- `makes`: `howMany` new things of `madeKind`, at Start or Completion, given to the Doer as a move would or put in its place. Only ever
  things. With `usesUp` it is made of its Thing, its Tool or both: at that Completion they are Gone. Broken off before that, it has used up
  nothing.
- A doer's `effort` is multiplied by `effortScaledBy`. Both durations are multiplied by `durationScaledBy` as it starts, rounded up to whole
  seconds, at least 1. `travelSeconds` is multiplied by the `travelScaledBy` of the doer's species in the same way.
- **A skill** is a trait and nothing else: what is done gives its doer a signal that pushes it, and a resting level with a half-life lets it
  fade. Genes, a body and an age scale that push. Whoever watches gets a signal too, scaled by how good the one is that does it, so there is
  more to learn from a master. Tests and factors read it like any trait, of a guest as well.
- **A sign** is an action with `answeredWithinSeconds`. As a creature decides, it looks for the latest sign it noticed, from its Other or
  anybody else, that began no longer ago than that. If there is one, its intent says so (`sign`, `signer`), and so does the activity that
  comes of it. What two do in a visit answers no sign, because the other phone knows nothing of ours.
- **Noticing a sign.** Two things are looked at as a creature decides. It is in the place where the sign was given, or was that sign's Other.
  And it wasn't doing something as the sign began that dulls noticing at all (`dullsNoticing` above 0). Where it was then isn't saved, and
  who has gone elsewhere since answers nothing there. So nobody who was asleep has noticed one: they answer nothing as they wake, and
  whoever raised a hand to a sleeping pet hasn't been ignored. That can be told afterwards, because an occurrence keeps when it began
  (`startSecond`), the sleep and the sign alike. One that never started has none.
- **What there is a sign for.** An action with `answers` names a sign. A creature can choose it only while the latest sign it noticed is that one and was given to it, as its Other, and only with
  whoever gave it as its own Other. That counts as it decides, for as long as the sign can be answered (`answeredWithinSeconds`), and nobody asks again as it is settled: the way there
  takes longer than a call. It gives no answer twice: what it has begun since that sign began is no candidate again, but another answer is. So it can look up first, and come then. All else that Starting checks it does check, such as that its Other is still somewhere that it can get to.
- **Being called** is a sign like any other, and nothing in here is made for it. What a creature knows of it from the start is the `appeal` of two things that
  `answers` it: to come, the more so the more it trusts and the better it has fared with this person, or to turn its head, which it does `fromAfar`, where it is. So one sees that it has heard, also if it has better things to do. Both are less
  for one that is tired or sulks. It comes from any place of its home, by its way there, and whoever called is waited for and not fetched. What follows is learned as an answer (section 9), one person at a time. For two minutes it expects something: to get nothing
  is a small letdown, and so is medicine, and being held, fed or praised is none. Each call wears away some `State_Attentiveness`, and with it all that
  a call does, good or bad. So nobody can wear a pet out by calling it, nor win it over.
- **A tap.** Nothing in here is made for it either. Each spot that one can tap is an action of its own, because what is learned is learned of actions and of whoever does them: so it can like having its ear tapped and not its tail, and by one person more than by another. Each is a sign
  as well. So what it does then, and whether anything good comes of it, is learned by spot and by person (section 9), and any spot can come to mean any trick. From the start there are two answers, to lean in and to draw back. Genes say how much it likes each spot; patience wears off with every tap and
  is back in minutes; one that sulks likes none, and from a feared hand none is nice. Nobody can be loved or feared for tapping alone: too much of it only makes it sulk.
- **What one touches in the country.** Stones, trees, reeds and water aren't there for life, but what they do when a player touches them is: something sounds, something falls or moves, or somebody small flees. There is an action for each of the three and for no single thing, with the place as its Place.
  Whoever is in that place and awake notices, since each is a sign, and may go and see, look up, start, or go on. `State_Wonder` is what makes a tenth time nothing. As with any sign it can learn that one of them means something, if something good came of it (section 9).
- **Going along.** Nobody is made to follow anybody. As a caretaker walks on to another place, whoever was with them and notices anything thinks again, and the reading WalkedOn is there for two minutes. Going along asks for it, as it sets off and as it gets there: whoever has turned back meanwhile needn't be followed. Else what it makes of that is in its `appeal` alone: more the more
  comfort it expects of them, less if it is tired or sulks, and nothing at all for a stranger. If they go out of the world (`GoAway`), there is nowhere to go to.
- **By hand.** Moving a thing by hand (`AddThing`, `MoveThing`, `RemoveThing`) is something a caretaker did, if there is an action for it: one whose `byHand` says so, the first by name. It is over
  in the same second: Receiving notes it as Completed, begun and ended then, and begins what its emissions with `afterSeconds` leave behind, as at any Completion. Nothing else of it goes on. That is done after all inputs of the second, in their order, so that whatever they bring has the id it would have had.
  - **TakesAway,** where the thing was: once for each creature that held it or was doing something with it, as Other, if it isn't in that one's arms now. Without any, once and with nobody, if it has come into a hand or is removed.
  - **LaysDown,** where the thing is now, after that: whenever it isn't in a caretaker's hand then. What is added counts as laid down in any case, also when it is brought straight into a hand, and its Doer is the first caretaker who is there, whoever holds it.
  - Its Doer is the caretaker who has the thing in their hand now, or had it before. Else it is the first who is there, or else the first there is. Without a caretaker there is none of this.
  - Whoever is awake in that place, or was its Other, thinks again at that second, as when a happening begins (section 6). And as long as what was laid down has an exposure from that, whoever laid it down counts among the participants
    for caution (section 10): food from a feared hand is looked at twice.
- **In somebody's hand.** A thing held by a caretaker is reserved for them. What somebody else was doing with it is Interrupted. And a creature never chooses a thing that another creature holds.
- **Worn.** What an action that `moves` ThingToOther left behind on its Other, or on its Thing, ends at the boundary at which that creature doesn't hold the thing any more, whoever took it off. So a blanket warms for as long as it is on. It stays on while its wearer
  does something that has `staysInside`, and comes off with anything else.
- `howWell` (Level) can come with an Act, from a small game the player played, and stays with the intent and the activity.
- **A contest** is an action with a `contest` part. In it are its Other, its `rivals` and, if it is a creature, its Doer. As it starts,
  whoever is in the place, isn't asleep or in an emergency and wouldn't decline it joins, up to `mostRivals`, drawn when there are more. A
  caretaker who calls one names all of them. With fewer than two in it: Failed. What it gives to its Other each rival gets too, as its
  Other.
- **Nobody is blamed for losing.** Nothing that being in a contest gives, first or last, may speak against whoever it was with, neither the one
  who called it nor the one who won. The build refuses that. A creature can sulk about it, and can come to think less of racing.
- **Who does better:** as it is Completed, each one in it comes to s = (1 - luck) x (the product of `scaledBy`, Self being that one) + luck
  x a uniform draw for that one. The highest s is first, and equals are drawn between. That is kept as `standings` with the occurrence and
  with what each who was there remembers of it. s itself isn't kept. Then Best and Rest get what goes on afterwards, and learn from that
  like from anything. One that is broken off has no standings.
- `howWell` counts in a contest only for the pet it was played for: the Other of a caretaker's, and on a visit each player's own. For
  everybody else `howWellOr` does.
- **Two players on a visit.** Each can play for their own pet, in a race as in any game. As what they played is over, and before either phone
  makes an event of it, each tells the other of its own pet, by its side: `howWell` its player did, if they played, and of a Completed contest
  `didWell`, which is the product of `scaledBy` for that pet as its own world has it then. Both go into the event as `howTheyDid`.
- **Who did better on a visit** each phone then works out for both sides, by the same formula: s = (1 - luck) x `didWell` + luck x a draw that is
  made of the `visitKey`, the event's number and the side, with luck by the visit's `commonRules`. So both come to the same `didBetter`,
  whichever of them asks and however often, and neither has to believe the other. If the two come out equal, the First did better. No phone
  ever learns more of the other's pet than these two numbers.
- **Emergencies** are for saving a life. Receiving begins one at once, wherever the creature is and whatever it is doing, and keeps it in the
  caretaker's `Emergencies`, beside their one activity. It takes its longest time, and nothing anybody does ends it sooner, also when they go. So a caretaker
  can have any number under way.
- **Care takes as long as a hand takes:** a meal, medicine, a dressing and wrapping it up are done within seconds, and what is still to be done then goes on by itself in their
  after-effects. What is done for its own sake, such as holding, playing and brushing, lasts for as long as the player goes on.
- What names `Guest` can be done with somebody from another world, and only in a visit. It involves the two alone, and at most a thing that one of
  them brought.
- **Caretakers come and go,** and that they do are inputs like all others, so a life stays the same however often it is lived again. `ComeHere` puts one into a
  place, and `cameSecond` of its `Presence` is now, unless they were there already. `GoAway` takes both away: they are nowhere, what they wanted is dropped, and what they were
  doing ends at that boundary, Completed if it has lasted for `shortestSeconds`. Nobody can choose, reach or lean against somebody who is nowhere. They are still known, missed and awaited.
  What a pet brings while nobody is looking is lying there when they come back.
- **Being there and only watching** is an action like any other, which involves nobody: the app asks for it whenever somebody is there and their hands are idle. It is
  the caretaker's action that involves nobody and that no kind of home names in `callsUp` (section 11). In the samples it is
  a little company for whoever is near and nothing more, and it never costs anything.

**Gone.** Whatever ends a thing only marks it: Wearing when it is eaten up or worn out, Receiving when the player takes it away, Resolving
when something is made of it. Resolving does the rest, always in this order: what used it up is Completed, with all that this needs of it,
so a rotten apple is still rotten as its after-effect is worked out; whoever and whatever is in it gets out; then it loses its levels and
whereabouts. It keeps its id and kind for good. It can't be found, used or moved, but memories, traces and occurrences can still name it.

## 9. Learning

`DimensionDefinition` (Comforting, Nourishing, Safe, Fun): `learnsFrom` a state, `goodWhen` it Rises or Falls, `credits` (roles, Action, or
`Partner`), `evidenceForHalf` K (above 0), `fadesHalfLifeDays`, `kindShare` g, `lastingShare` with `imprintsDuring` a window,
`watchingShare`, and optionally a `delay` part: a `signal` (none for answers), `hours`, `uneventful` (Evidence), and for answers `inVain` (Evidence). New evidence is multiplied by the
dimension's `scaledBy`, what is watched also by `watchingScaledBy`, and `hours` by the delay's `scaledBy`, all read from the learner at the
start of the step. So how quickly someone learns can be inherited, grow and tire. What it learned can't be inherited.

`Impression` (record, identified by cue + dimension + how + asPartner): a Cue, `how` it was learned (Lived or Watched), whether the cue was its
partner then, and four Evidence numbers: good and bad, each fading or lasting; `lastSecond`. Impressions of `Someone` are never dropped. A **Cue** is a Creature, Caretaker, Thing or Place, or a species, thing kind, place kind, action or
happening.

- **Expectation** of one cue: e = (good - bad) / (good + bad + K), over all its impressions of that cue and dimension together. Confidence
  c = E / (E + K), E all its evidence. `firsthand` takes only the one that was Lived as partner, and nothing of the kind.
- **Of an individual:** e(individual) + (1 - c(individual)) g e(its kind). So a kind never counts as much as the real one. A
  caretaker has no kind.
- **Partner** is one and the same everywhere, in tests, in what gets the credit, in what is `firsthand` and in who two are together with:
  whoever a creature is with (section 2). A bystander has none, and neither has a creature that does something to a caretaker who isn't
  playing. So a pet that nudges somebody comes to like nudging, and not them for it. **A creature never credits itself**: a cue that is the
  learner is left out before anything is shared, in whatever role, and so is its kind on its account. When it learns by watching, that goes
  for the watcher too.
- **Evidence.** For each push noted by Physiology, y = what it did to the state, signed so good is positive. How much of that makes somebody
  sure is in K alone. |y| is divided equally among the cues `credits` names that took part, and added to good or bad. Each individual's
  share is also added to its kind in full. Drift isn't credited to anything.
- **No proving itself.** A push that used an expectation anywhere (its tests, its factors, or its exposure's level) teaches
  nothing to that dimension, or to any other that learns from the same state. So content needs a plain push too.
- **Delayed.** With `delay`, credit goes instead to the traces of that signal from the last `hours`, weighted by
  exposure x 2^(-age / the delay's half-life), divided by the sum. No trace, no credit. An exposure with nobody and nothing that `credits`
  names leaves none: broth from a spoon has no thing to blame, and takes no blame from an apple.
- **`Trace`** (record, identified by dimension and source): one per meal, however many steps it took. Holds its cues, level x seconds so far,
  first and last second, and whether a bad outcome was credited to it. Its deadline is last second + hours, and makes a boundary. An unmarked
  trace then gives `uneventful` good evidence, once, and is removed. A delay that names no signal has traces of answers: whatever the learner
  does because of a sign leaves one, with which `action` it was, the sign and who gave it, and the seconds it took. So what came of a trick
  finds it also once nobody remembers the activity.
- **First the traces, then the credit.** In each step Learning first adds to the traces what that step gave, and then credits what it did. So
  praise in the very step in which a trick is done counts for it, and so does the bite that makes sick at once.
- **Lasting.** Of new evidence, lastingShare x plasticity of `imprintsDuring` never fades. The rest halves every
  fadesHalfLifeDays, worked out from `lastSecond` when read. New evidence can always outweigh old.
- **Answers.** Where `credits` names Answer, a share goes to what the learner did because of a sign: once for that action, sign and signer,
  and once in full for that action and sign whoever gives it, as for a kind. Both are impressions with the action as their cue. What is
  expected of an answer is e(this signer) + (1 - c(this signer)) g e(anybody). Who didn't answer a sign has learned nothing about it.
  Impressions without a sign say nothing about answers, nor the other way round.
  - **For how long.** That is the `paysOffWithinSeconds` of the sign, if it has one, instead of the delay's `hours`. In the samples a raised hand is for what somebody is glad of at once, and
    whoever is called expects something for two minutes.
  - **In vain.** A trace of an answer notes as `cameOfIt` that any credit went to it. When its hours run out without that, it gives `inVain` bad evidence, once, to that action, sign and
    signer, and to the same whoever gives the sign. So what nobody is glad of is tried less, and something else gets its turn. The hours of an answer are seconds: what comes of it
    comes at once, or a hug a minute later would speak for whatever it happened to do as the hand went up.
  - **What counts is what came of it from whom it was done for:** a push from an exposure whose Doer gave that sign, or was the partner in the
    answer. So kind words, a treat or a game right afterwards speak for the trick. That rolling about is fun by itself doesn't, and
    neither does the kindness of somebody who hadn't asked. A trick never praises itself.
  - **Only the answer gets the credit,** and nobody it was done with. So one done alone is learned like one in front of somebody, and none is
    done for praise when nobody has given a sign.
  - **Anything can become a trick,** also what is done alone, such as hopping. No action says that it could.
- **Watching.** A creature that notices another's exposure learns the same cues from what the push did to that other, times
  watchingShare, if the state is `visible` and the other's level moved that way overall in the step. `watchingScaledBy` can ask about who is
  watched, as it was at the start of the step: more may be learned from the old, or from somebody it likes. With a `delay` the cues are those
  of the other's traces, which Learning sees, and only of those it was there for: it has a Watched `Experience` of that very action by the
  other which began when the trace did. So who looks on as a trick is done and praised learns what it was an answer to: that action, on that
  sign, from that signer and a share of it from anybody. It needn't have seen the hand go up itself. Who only comes in for the praise learns
  nothing of the trick.
- **Noticing:** in the same place, and not dulled by its own activity (`dullsNoticing` scales evidence). Signals still act on a
  sleeping body.
- **Knowing** (`Acquaintance`, in `Familiarity`): how well a creature knows each individual, kind and action it has to do with. That says nothing of whether it likes them, and is no
  expectation. In each step Learning gathers, with a share s: the place it is in (1); everybody and everything that takes part in what it does, and that action (1); the same of what is done to it while that goes
  on (1); and of what it sees somebody in its place do (`watchedKnownShare`); and the kind of each of them. Of several shares the highest counts. Then
  known = 1 - (1 - known by now) x 2^(-s x (1 - its `dullsNoticing`) x seconds / `halfKnownAfterHours`). What is known halves every `newAgainHalfLifeDays`. With more than `acquaintancesKept`, those it
  knows least go.
- **Newness** of an individual is (1 - known(it)) x (1 - `kindsKnownShare` x known(its kind)), and of an action or a kind 1 - known. So a tenth butterfly is hardly new, and what somebody else has been seen to use is
  known a little. Content makes what it gives smaller by it: what is well known gives no `Signal_Novelty`, however often one sniffs at it.
- **When they come.** As a caretaker comes of whom it has a `Relation`, and it does nothing that dulls noticing, Learning writes that into `visitHours`: for the hour of the local day at
  which the step began, awaited = a + (1 - a) x `visitStep`, a being what there was, halved every `visitHalfLifeDays`. The reading Awaited toward them is the highest of: what there is for the hour it is now, for the next hour, and half of
  what there is for the hour before. It is 0 for `contentForHours` after it last had their company, and once they have been there for more than `comingLastsSeconds`. So whoever always comes in the evening is waited for toward evening.
- **`Experience`** (record): one action or happening as the creature lived or watched it, with what each push did in all, kept apart by
  influence and, when it was watched, by whose state it was (`feltBy`): two who romp don't feel the same. It goes into each list that has a
  reason for it: the first of its event, those with a partner, and everything lately. Each list has its own number in the world's rules, and
  drops the oldest. Nothing reads them yet but the diary. **What was only watched is kept lately for no longer than it can teach something:** at the end of a step it goes from that list if it isn't going on in that step and its Doer has no trace with its
  serial as the step began. Nothing but Watching (above) asks for it, and that only by such a trace. Eight in one place would otherwise keep nearly all that the others did for three days, each for itself.
- `Sighting` (record): where each thing was last noticed, so a pet can look for it, and be wrong. There is one of everybody too. At the end of
  each step Learning writes, for a creature that does nothing that dulls noticing at all: of whoever is in its place, a guest included, that
  place and now. And of whoever isn't, but whose `lastSecond` is the second at which the step began, where they are now, and `lastSecond`
  stays: that one has just gone, and was seen to. So it knows where somebody went and not where they have gone since. Who goes home from a
  visit stays where the two parted. It is there to look out to (section 15), and no action finds anybody by it.

**Between two.** `Relations` has one record for each other whose company a creature has had, here or on a visit, or with whom it began a bond.
What is saved is when: the creature's opinion of them is in its impressions.
- **Together** is time with company in it, and nothing else. A signal that says `makesUpForHours` is company. For as long as a creature gets
  one from what it does with its Partner, or that one with it, the two are together. Whatever gives none, such as medicine or a raised hand,
  is nothing they had of each other, and a meal is only as far as there is some in it. How something ended makes no difference.
- **What is written**, by Learning at the end of each step in which there was some: `togetherSecond` is now, and so is `metSecond`, with its
  `localDay`, the first time. `apartSecond` is min(now, apartSecond + level x minutes x `makesUpForHours` hours), with the highest level there
  was from that one, and begins as now. An action that Begins a bond writes the first two as well.
- **Missing somebody** is the reading Apart, `caredFor` some dimension: the days since `apartSecond`. It grows with the time, up to what they
  are to it, and goes away as the time together grows, bit by bit. So whatever somebody does first after a week, the reunion is still to
  come, and a pet that is only fed misses company, also that of whoever feeds it. A stranger is never missed.
- **Grief becomes quiet.** Once it has been full, missing somebody eases by half every `easesHalfLifeDays`, whatever they were to it. So nobody
  longs for good, neither for the dead nor for somebody elsewhere who is never seen again. What speaks for them stays as it is, also what
  never fades from early days, and the day of the loss goes by that. So it is reminded of them when that comes round, and not every day.
- **Holding it against them** is learned like anything: a push that being together gives, scaled by that reading about the Partner, moves a
  state, and a dimension that learns from the state credits the Partner. So each is blamed and forgiven alone. That push used an
  expectation, so it teaches nothing to the dimension it is `caredFor` in.
- **It can always be made up for, and no kindness is lost.** The build refuses a grudge that nothing a caretaker does works against, or for
  which the creature turns that very thing down, and any illness that can kill and that being left could bring on or keep. A push that finds
  its state at the end already teaches nothing (section 6). So in the samples what is learned from is a state of its own that nobody sees
  (reassurance). It rests in the middle and is back there within the hour, so an evening counts for the same on the sixth day as on the
  second, whoever else was there before. Any company reassures it, and the first minutes of that most. So it makes little difference what
  somebody comes for, and one long evening never does for days of visits. What shows, the sulking, follows from it. `test_days.py` plays that by
  this page and the samples' numbers, with visits of three to five minutes twice a day: after five or six days away it shows at once, no
  single act makes up for it, a few days of ordinary visits do, and whoever fed it meanwhile is blamed for nothing. One missed day is felt
  and held against nobody.
- **That somebody isn't there** a creature knows, and it may wait for them. But nothing is ever held against anybody for that: what counts there is only how long it had none of
  their company, whoever's phone was open.
- **Partners.** An action whose `bond` Begins makes its Doer and Other partners once Completed, and one that Ends parts them. The Doer wants
  it by `onlyWhen`, and the Other by not declining, so neither ever happens to one alone. What Begins one is Failed when either has as many
  partners as `partnersAtOnce` already. A creature knows that of others, so it doesn't ask whoever has one. Every bond there was stays in the record. Whether eggs need one is for the pairing to say.
- **How a bond ends.** By such an action, which writes `endedSecond`. By time: once two have had no company of each other for `bondsKeptDays` Learning
  writes that too, for each of the two by itself, whether they live here or elsewhere. So somebody whose partner never comes back is free
  again one day, and nobody had to decide it. Or by a death. That follows from `Death`, or from `Passing` of somebody elsewhere, at that very
  second and on both sides, and no system writes it: whoever asks whether two are partners asks whether both live.
- **Which turn it is.** `bondTurns` counts how often two became partners or ceased to be: odd while they are. Every beginning and end of it by an
  action or by time makes it one more.
- **No kin.** Resolving looks at that as the action is to begin: it is Failed when the two are kin within its `notWithin` generations, or when
  that isn't known, by the same method as for a pairing (Kinship, section 12). Deciding looks at the same, so nobody goes on wanting it of
  somebody with whom it can never be. On a visit each home looks at that by what it knows, and one no is enough.
- **Partners in two homes.** The action is an event of their visit like any other, and each world writes its own pet's side as it is over. The
  event says which `bondTurns` it comes to: the next number above what either home had that is odd for a beginning, or even for an end. If it is
  lost on the way to one of them, that home hears it as they next meet, whichever of their pets are on that visit: at each `Meet` a home
  says with `BondTold`, of every two of the two homes who ever were partners, what `bondTurns` is by now, and whether its own has died. One
  that gets here before the visit it was said in has begun waits like an event.
  - **The higher number counts** for what the two are to each other, and any other does nothing. So it makes no difference what was lost, came
    twice, late or in another order, nor which of the two goes on from an older save: what came later is never undone by what was forgotten.
  - **A death counts whatever the number is,** and once: most often both know of the same turn, and only the death is news. It writes `Passing`
    if there is none yet. **It never takes somebody who has come here alive since.** A `Meet` takes an earlier word of its guest's death
    back, and a word that was said on that visit, or on one that was taken in here before it, does nothing any more, however late it comes.
    Any other counts. Which visit came before which goes by their `serial`, because two can begin in one second.
  - **A higher number is written by this home's own clock.** Odd, with no bond that lasts here: one begins now, and
    their time together with it. `togetherSecond` and `apartSecond` are now, also when the two had met here before: else a bond would end by
    time in the step in which it was heard of. Even: the one that lasts ends now. Odd, and one lasts already: it goes on as it is, because that the two had parted and found each other again nobody here has lived
    through, and nothing is taken from them. Even, and none lasts: only the number is taken, also when there was never a bond here at all.
    That the two were partners once is then known from the other home alone.
  - **Told of somebody nobody here knows,** as a world that goes on from an older save can be: whoever that is gets an `Outsider` with the key
    and nothing else, and our pet a `Relation` in which `metSecond`, `togetherSecond` and `apartSecond` are now, with today's local date. So
    their time together begins anew, and nobody is missed for days nobody here remembers. That their ancestry isn't known here is no
    reason against it: both homes looked at that as the bond began.
  - **Told of a pet of our own that nobody here knows,** the home does nothing and says nothing back. If it is an egg that comes after all, it
    has the key it always had, and hears it as the homes next meet.
  - **Two at once.** When a home is told of a bond that would be one too many, or with a close relative by what it knows, then the bond its
    own pet has by now stays, and the one it was told of has ended: it writes the next number and says so at once. That is higher, so the
    other home comes to the same.
  - Somebody of whom `Passing` was told and who comes on a visit after all lives in that copy of their world. Then it is taken back.
    If its partner here has found somebody else by then, that bond stays and the old one has ended, as with Two at once: this home writes the
    next number in that second, and says so among all it says at that Meet.
  - `test_partners.py` plays this with homes that lose, repeat, delay and forget, whose pets part, find others and die.

Beliefs, tastes, attachments and relationships are all impressions. A trait such as trustfulness is a general lean, not a
relationship. Rules read expectations through Tests and Factors, so a loved blanket can calm more than an identical one.

## 10. Choosing

`DriveDefinition`: `scaledBy` factors that make its arousal a (0 to 1), and the dimension it `seeks`. Traits and genes belong here:
they decide what a creature cares about.

An action's `appeal` is a list of Factor + `weight`: reflexes and what newborns need, before anything is learned. Its `hopes` are
parts saying how it can meet a need: `seeks` a dimension, `from` roles. Asking for comfort hopes for Comforting from Thing
and Other. Nothing says which thing.

How much it is drawn to an action with particular participants, all within reach or remembered:

  appeal + sum over drives with a matching hope: a x together(v)
  + custom x how much of a custom the action is after what has just been
  - caution x the worst bad expectation, of any dimension, among its participants
  + curiosity x u  - boredom x its weariness of the action x (1 - the good it expects of it as an answer)
  - effort

**Luck is drawn once for each action,** and then among what it could be done with. Each candidate gets noise x G, drawn for the action and its participants, and of each action the
candidate with the highest sum is kept. Then each action gets another noise x G, drawn for the action alone, added to how much it is drawn to the candidate that was kept, without that one's first luck. The highest wins. So
ten things to sniff at make sniffing no likelier than one does, and distance costs nothing but time.

**Curiosity** is for what it has hardly ever done: u is the newness of the action (section 9) or, when there is a sign to answer, 1 - its confidence in the action as an answer
to that, if that is more. What it is done with makes no difference, so an unknown box is never better to hide in than one that has helped only because it is unknown. Curiosity about a thing is an action
of its own, finding out about it, whose `appeal` reads the newness of the thing.

v are the good expectations of the roles in `from`, if any, of the action itself and, if there is a sign to answer, of the action as an answer to
it. To a sign every action has a hope for each dimension that credits an Answer, whether it says so or not: if it doesn't, v is the action
as an answer alone. An answer of which nothing came speaks against itself: a x its bad expectation is taken off. together(v) = 1 - product of (1 - v), so two comforts beat one but never add past 1. Bad expectations are not multiplied by the drive,
so hunger never makes a pet refuse food harder. G is a draw keyed by the candidate (-ln(-ln u)), which makes it a weighted choice, not
always the best. These five are parts of a `TemperDefinition` named by the species, each a `weight` and `scaledBy` factors, so traits set
them. Weariness of an action goes from w to w + (1 - w) x `boredomStep` each time it ends, and halves every `boredomHalfLifeHours`. An
unlearned action still happens, from appeal and curiosity. A species without a temper has no mind: it never chooses, expects or learns, and
has no Character traits. When an action already under way is reconsidered is in section 6. Content must gate asking for comfort on some expectation of the thing.

**Customs.** What a creature does first in the morning, when it thunders or when it has been held soon has a reason in what it did then before. Some events say that customs grow after them (`breedsCustoms`). As it
decides, what it does something `firstAfter` is the latest of these that is at most `customWithinSeconds` ago, unless it has begun something since or there is a sign to answer: an action it did or that was done to it (from when that ended), or a
happening under way that is everywhere or where it is (from when that began). Of several in one second it is the one with the highest serial. The intent takes that along, and the activity after it. In the first step of such an activity its custom c (after,
action) goes to c + (1 - c) x `customStep`, and every other custom after the same event to c x (1 - `customStep`). Below 0.01 it is dropped. Nothing else changes them, so a custom doesn't fade while there is no occasion for it. With whom or what it does that isn't part
of it. So the first times are chance, taste and what a player made of them, and what came of it stays.

**Nothing much is an action too.** There has to be something that costs nothing and gives nothing, such as lying about, or a creature would always be busy. What takes strength has an `effort` that
grows as strength fails (`effortScaledBy`), and lasts less long then (`durationScaledBy`). So who is hungry, hurt, ill or old shows it in what it does.

## 11. Homes

A `HomeKindDefinition` has the places it `opensWith`, a first `policy`, and `mostInWorld`. A place belongs to one home for good. A resident's home is
that of the place it is in, so a move to a place of another home moves both at once. A creature goes only between places of its own home by
itself, and through its passages if it has any (section 8), unless it comes along with somebody (below). Guests aren't residents. A home opens with the passages its kind `opensPassages`,
and the player can join more of its places.

- **Coming to live there.** What counts is where a resident would live afterwards, whatever brings them: founding, being moved, being held by
  whoever moves, or being inside a thing that is moved, or in one inside that, however deep. Before anything is moved, all who would have
  another home by it are looked at together. If that home's `admitWhen` doesn't pass, with the readings as they would be with all of them
  there, nothing moves at all. Reserving a place for a child asks the same. Inputs of one second are settled in their order, each seeing what the one before did. So of two
  that want the last place the earlier gets it, and in a replay the same one.
- **To another country together.** A caretaker can be in any place of any home. So one goes by `ComeHere` with a place there; a home that isn't there yet is opened first (`EstablishHome`). Nobody is taken along and nobody is asked. Whoever was with them
  thinks again at that second, as when they walk on inside a home, and can choose an action that `leavesHome`, with them as its Other. That takes the World's `travelSeconds`, whatever passages there are. It is Failed if by then its Other is in a place of
  its own home again, or nowhere, or if that home's policy wouldn't have it there. Else it lives there from then on. Nothing it holds comes along, but by `staysInside`.
  - Whoever doesn't come, sleeps, or wasn't in that place stays where it is, and lives on there as on any other day. Going back is the same again.
  - What a country is to it follows from all else: its places are new to it (section 9, Newness), its climate is colder or warmer, and its coat takes days to follow. What it gets to know there it remembers for as long as anything.
- Never asked about: residents, a child whose place is reserved, and anyone at all when the policy changes. A child that is to come and has no
  place any more is asked about as it is claimed (section 12).
- How large a family gets is only ever said in data. A **direction** is a folder of `ontology/samples/directions` laid over the samples: what it
  declares takes the place of a sample of that name. The samples themselves are a mix of three ways, and four directions have one of them
  or none:

  | | Most in one home | A crowd wears on them | Homes in other climates |
  | --- | --- | --- | --- |
  | the samples | 8 | yes, by heads for each place | the other nine |
  | `hard-limit` | 4 | no | none |
  | `crowding` | any | yes, by heads for each place | none |
  | `climates` | any | no | the other nine |
  | `plain` | any | no | none |

  In all of them there are Wind country, which is the first home there is, and up to two cottages. Of each country there is one at most.
- A direction can also leave out. Its `direction.json` names the samples it `removes`, the stories it `skips` and the Game rules it `lifts`,
  for that direction alone. Whatever only a removed sample needs goes with it: with an illness its warning sign, how that shows, and the
  germs only it gives off. `calm` is a game without illness, in which nobody dies. `home-breeding` lifts Game 8 and 9: any two grown pets of
  one home can have an egg.
- **An egg in the grass** (Game 8). Whoever has nobody finds one: `Found` works while no pet lives in the world, in whichever home, an egg
  included. Otherwise it does nothing. Whoever is no pet doesn't count, and neither does a child that is promised and hasn't come yet. It is so in a
  world's very first second, and again once the last one has died, whenever its player asks.
  - **Where it lies is drawn,** and no input can say it. Of the kinds of home that say where an egg lies in them (`eggLiesIn`), by their names, letter by
    letter, it is the one at floor(u x n), counted from 0, for n of them and a draw u. The draw is one of Receiving for the world, with the purpose `country`.
  - If there is a home of that kind, it is that one with all that is in it, and of several the one with the lowest id. If there is none it opens, as by
    an EstablishHome. What homes there are already makes no difference to the draw.
  - It lies in the place of the kind `eggLiesIn` in that home, and of several in the one with the lowest id. The home has to let it in
    like anybody else, or nothing comes of it. Its player can carry it elsewhere, like any egg.
  - Who is in it is drawn by Starting, by the home it lies in (section 7, Lines).
  - So an app begins a world with a Found and nothing else, reads where the egg lies, and brings its caretaker there in the next second.
- **A climate** is what a `HomeKindDefinition` emits. It is given `Inside` every place of the home, as if the kind of that place emitted it, with
  Self being the place. The kind of the place gives first and that of the home after it, so of two at the same level the place's is
  the `emitter`. So a winter is said once for a whole country, and each place says by its own states how much of it gets in: `Openness`
  for the cold, `OpenSky` for light and whatever falls. What the place's own kind emits comes on top, and two that give the same signal there
  are one exposure, at its highest level (section 5). Whatever place is added to a home has the climate of that home.
- **The ten countries** of the samples (`ontology/samples/countries.jsonld`) are kinds of home like any other. Each has a place to shelter, water, something that grows, somewhere
  to look out from, and something that is only there: a state of its places that a happening asks for, and a caretaker's action that asks for it too. Nothing in the vocabulary
  knows of a country.
- **What a player can call up** is an action of the caretaker that involves nobody. It reaches whoever is near, as a Bystander, so nobody gets the credit for it but the action
  itself: a gust is fun, and nobody is loved for it. It feeds nobody and is no company, so it never stands in for care. The natural one is a happening with the same
  signal. Nothing can be called up over somebody whom that would bring nearer to what kills (section 13).
- **Its word.** The kind of home says in `callsUp` which action that is, and in `callsUpWord` the word for it. Whoever shows a home shows that word, and knows no country by name.
- **Lines of its own.** Each country has some that are found nowhere else (section 7). `test_lines.py` plays every line in every country: none is
  harder to keep in any. So down keeps off the colds that staying out in the cold brings, and not only the cold.
- **They differ in what becomes of whoever grows up there, and not in how hard the game is.** `test_countries.py` plays lives in all ten: whoever is looked after stays well in any of
  them in any season, and coats, climbing, trust and what a body gets of light, air and cold come out differently.
- **Conflict** is content: stress makes quarreling appealing, a blow pushes the other's injury, and that can set in as wounds. The player can part
  them, move one, add a room, or tend. It never writes a death by itself, and an egg or a guest can't be hit.

## 12. Friends

**A visit.** Each phone runs only its own pet. `Meet` opens a visit under a `visitKey` made of a part from each phone, and brings the friend's
`Introduction`: its key, looks, portraits it cares to show, and lineage, as far back as is known and a message can carry (the app tells eight
generations, and takes no more than 600 people). Whoever has no Outsider with that key yet gets
one. It also says of which world and which copy of that the friend comes (`theirWorldKey`, `theirBranch`), because no other key says so, and which
run of our own app the visit is with (`ourRun`). A Meet for another run does nothing.

- **What crosses names nobody by id.** The two pets are the First and the Second, by whose phone drew the part that comes first in the
  `visitKey`. Each phone knows which is its own (`ourSide`), and turns sides into its own ids. The build refuses an id in anything both keep.
- While it lasts, our pet decides as always, and may want something with the guest. That isn't settled here. The app asks the other phone, and
  what both agree happened gets to each world as a `VisitEvent`. What is in `shares` is the same on both, letter for letter, and numbered. What
  only this phone saw of the guest comes beside it and goes to `LastSeen`.
- **Short, and with rests.** Whatever our pet does with a guest lasts `longestOnVisitSeconds` at most. Both ends of what its duration is drawn from are
  cut off there, after `durationScaledBy` (section 8). Once something has lasted and is over, Completed or Interrupted, our pet wants nothing with its guest by
  itself for `restsOnVisitSeconds`, counted from the visit's `startSecond` + the event's `secondsIn` + `lastedSeconds`. It joins in with the guest all the same,
  and does what its player asks for.
- **When a nest can begin.** Each home says so for its own pet, by what its `PairingDefinition` asks, and both have to: one of `play` was Completed in this very visit, whoever
  began it; `liking` passes toward the guest; and so does `alsoWhen`. The first is so as soon as the event is told. Liking grows only as our pet lives through what the two did, so of two
  who have just met it comes a game's length later, and those who liked each other before can begin right after their first game. Having room is asked as a player helps, and not before.
- **Who writes it down.** The First gives all numbers, of events and of things that are brought. If both pets ask for something at once, the First's goes first, and what
  the Second's asked for has come to nothing. Each phone tells how it ended for its own pet. It was Completed if it was for both, and Interrupted otherwise, and it lasted as
  long as the shorter of the two says. The Second works out the same event by itself, and takes the First's only if it is that, letter for letter.
- **Without rules in common** two can play and not pair. Then `commonRules` is the older of the newest each of them has.
- Receiving puts what both agreed on into the visit's `events`, whenever it comes, also after the visit is over. The same number again does
  nothing. `eventsPlayed` says how many of them have been begun: the rest wait, each until those before it are here and over.
- What is played is `Visits.playing`. It names its visit and event, so a world that was saved in the middle knows what to go on with. A world
  plays one at a time, whichever visit it is of. Surrounding gives our pet what the action emits to its role, by our rules. Resolving ends it
  with the outcome that was agreed, and Learning credits the guest as its partner.
- **When it is played.** An event is told once it is over on both phones, and each world lives through it then. At a boundary, after Receiving, and as long as nothing is `playing`,
  Resolving takes the next: of the visits by their `serial`, the first whose event number `eventsPlayed` + 1 is here, with what it was done with. It is an activity from now for
  `lastedSeconds`. One that was Declined or Failed, or lasted 0 seconds, is an ended `Occurrence` at once, and the next is looked at in the same boundary. Nothing is asked again that both
  phones have asked: no `onlyWhen`, no `declinedWhen`, no chance, and no duration is drawn.
  - **What our pet is doing ends as it begins,** Interrupted as if an action with `occupiesOther` began. While something is `playing` Deciding writes no intent for it, but for an answer to a call.
  - **A call gets through,** as feeding and cuddling do. While something is `playing`, and nobody at home holds our pet, it decides when the latest sign it noticed was meant for it and is one that some action `answers`:
    at any boundary if it has neither an activity nor an intent, and otherwise only as such a sign begins. It chooses as always, among everything, and if that isn't an action with `answers` it writes nothing and goes on.
    What is `playing` goes on beside the answer and ends when it would have. The next event begins only once our pet has no intent and no activity with `answers`, so nothing that waits ever stops it on its way. In Learning what it is doing
    is its own activity if it has one, and else what is `playing` with it as the Doer.
  - **Our pet has died:** the event counts as played, and is an `Occurrence` that was Interrupted, without a `startSecond`. If it dies in the middle, it ends right there. An emergency goes on beside it.
  - **Nobody else has a part in it.** Our pet gets what the action emits to its role, and our own thing what it emits to Thing. What goes to Bystanders or a Place is given to nobody, and
    whoever else lives here notices nothing of it.
  - **The guest is nowhere.** Where the place of a participant is asked for, it is that of our pet.
- **Together on a visit** is together as at home, and is written by Learning in the same way. A bond that an event comes to (`bondTurns`) is written as the event is over, and never as it
  begins. It ends by time once `bondsKeptDays` have gone by, at the first step whose end is that second or later, in every world by the same rule,
  and never once one of the two is known to have died.
- **Sharing a toy.** `ThingBrought` tells of something that either of the two shares: a `VisitThing`, the same on both phones, with its number in
  this visit, its kind, whose it is and how it looks. Beside that the owner's phone says which thing of its own it is. An event names it by
  that number (`withThing`). Nothing changes hands, and neither phone ever hears an id of the other's:
  - **In its owner's world** it is the very thing. It stays where it is, and gets there what the action emits to its Thing. So only there it wears
    out, once for each event. If it is Gone by the time an event is played, that is played all the same and does nothing to it.
  - **In the other world** it is a `ThingAbroad`, which begins with it. That is a cue like any thing, so whoever played with it remembers it for good,
    and what is known of its kind counts. But it is no Thing: it is nowhere, nobody holds, uses, moves or counts it, and no system runs for
    it. So there is never one too many, whenever and however the visit ends.
  - The same number again does nothing. An event with something that isn't here yet waits, like one whose visit hasn't begun here.
- What is between two pets of two homes is told beside the events, as the homes meet (`BondTold`, section 9). Nothing of an old visit is ever
  played again for it.
- An event is sent on once the other phone has it. The last may be known to one phone only. Nothing is owed for it: one pet remembers a chase
  more than the other, and when it was the ball's owner who never heard, that ball is worn a little less than it was played with.
- `VisitEnds` closes it, whether they parted or lost each other. So does going on from a save (section 6). A visit is over for good: another
  one has another key, of which each phone draws its part.
- **Lost for a moment isn't lost.** When a phone is put away or out of reach, the visit goes on for two minutes, as long as both apps go on in the run they
  were in. What one tells the other in a visit is numbered, and told again once they are back, so nothing is lost in between. Only after that does the app say `VisitEnds`.

**Kinship.** From each of the two go back `notWithin` generations, itself being generation 0. If the two sets share a key or a genetic origin,
they are kin. If a parent or an origin in there is unknown, that isn't known, and counts like kin.
- Whoever is told of in two ways that contradict each other is `disputed`, for good: that is saved with the lineage and told along with it. A
  disputed one is unknown in every generation that counts, the last one too.
- What was agreed on is judged by itself: by the `lineages` both sides brought and the `terms` in it. Neither newer rules nor anything told
  later can make it wrong.

**A pairing.** Each time a player says yes, their home makes an offer under an `offerKey` that nobody ever drew before. A pairing is what comes of
two offers and of nothing else: its key is `offerKey+offerKey` in the order of its sides, and its children's keys and origins are made of
that. So another try is another pairing with other children, and whatever is said about one says nothing about another. A home approves a pairing
by saving it, for good, and only then says so to the other. That is its yes.

**What can be known.** Everything below follows from this:
- A home knows what its own player has said and what it has approved, because it saves that before it tells anybody. Of the other home it
  knows only what that told it.
- **A seal** proves a yes. With every yes a home sends its seal of that very pairing, which only that world can make and check: it takes the
  world's `secret`, that is never told to anybody and is the same in every copy. The other home can do nothing with it but keep it and give it
  back. So what a phone has forgotten since its save it can still recognize as its own, and nobody can say yes for somebody else.
- A phone that goes on from an older save knows nothing of what came after that. Nobody else can tell it what its player took back or gave up
  since. When the other home sends a yes to something it has never heard of, without its own seal, it can't know whether its own home ever
  agreed to that, or turned it down. So the other's yes alone proves nothing to it.

So a yes counts in three ways and no others: a home adds its own while its offer is open; it has approved the very same itself; or the other
gives back the seal with which it once did. Nothing asks whether a phone was ever restored, and nothing rests on a no: that only tells the
other home that it needn't keep a place any longer.

**What a player is promised.** Whatever is lost, comes twice, late or in any order, and whichever phones die or go on from older saves:

1. **Nobody gets the same egg twice.** Two phones that live on from one save are two homes with one past. Each can have its own home's egg.
2. **No child is ever told in two ways.** Both homes always mean the same one, with the same parents and genes.
3. **An egg that both homes have agreed on can be claimed by each that hasn't given it up, once there is room.** Who hasn't heard of the friend's
   yes hears it when they meet again, also when their save is older than the pet whose egg it is. For that one phone has to be left that
   remembers both yeses, or one in each home that remembers its own. When neither is, there is no egg from that, also for a player who had
   seen theirs, and both can say yes again.
4. **Nobody gets an egg they turned down.** A yes that is taken back before their own home has agreed to anything with it is over for good. Except
   that who gave up an egg to which their home had agreed already, and whose phone then goes on from a save older than the giving up, can be
   offered it again, because nobody knows of that any more. It never comes unless they ask for it.
5. **No home is ever over its limit because of an egg.** One whose place is gone waits until there is room. That happens only after a phone
   has gone on from an older save: otherwise no egg that comes ever loses its place.
6. **No place stays taken for nothing.** Except that when the friend's phone never comes back nobody can know that, and the place is kept until
   the player gives it up.
7. **Relatives never have an egg together,** as far as either home knows as it says yes. What was agreed on always shows by itself that they
   aren't.
8. **A visit brings a home one egg at most.**

**What a home can be in** about one visit:

| State | What is saved | Its place |
| --- | --- | --- |
| Open | Nothing that stands. Perhaps the other's offer, which waits for the player | none |
| Offered | Its `Offer` | kept |
| Approved | The whole `Pairing`, for good | kept, unless it was refused or the player gave it up |
| Final | The same, `Settled` as Final, with the other's seal | kept until the egg is claimed. If it was given back, the egg waits for room |

What became of an offer of its own is noted in `Settled` for good. Refused, Withdrawn and Ended say why its place is free, and Final that both
agreed, whatever else is noted. A child can be claimed when its offer is Final and not Withdrawn.

**What each message does**, and what the player asks. Each cell is all that happens, `nothing` included, and `-` is what can't be:

| What comes | Open | Offered | Approved | Final |
| --- | --- | --- | --- | --- |
| `Consent`: the player says yes | now Offered; takes a place; sends our offer | nothing | nothing | nothing |
| - and their offer is here | now Approved; takes a place; sends our yes | - | - | - |
| - and their offer is here, but the two may be kin | noted as Ended; theirs waits | - | - | - |
| - but our pet won't, or there is no room | nothing | - | - | - |
| - but the guest is from another copy of our own world | nothing | - | - | - |
| `OfferArrives`: another offer of theirs | theirs waits | now Approved; sends our yes | refuses theirs | refuses theirs |
| - but the two may be kin | theirs waits | now Open; noted as Ended; frees its place; theirs waits | refuses theirs | refuses theirs |
| - that is in something we approved | - | - | nothing | nothing |
| - that isn't the guest's own | nothing | nothing | nothing | nothing |
| `ApprovalArrives`: their yes to what we approved | - | - | now Final; noted as Final | nothing |
| - to our open offer | - | now Final; noted as Final; sends our yes, with their seal | - | - |
| - to our open offer, but the two may be kin | - | now Open; noted as Ended; frees its place; refuses theirs | - | - |
| - to our open offer, with one that isn't the guest's own | - | nothing | - | - |
| - to either of these, but not letter for letter | - | nothing | nothing | nothing |
| - to anything else, and it brings our own seal back | noted as Final | noted as Final | noted as Final | noted as Final |
| - to anything else | refuses theirs | refuses theirs | refuses theirs | refuses theirs |
| - to anything else, but damaged | nothing | nothing | nothing | nothing |
| `Refusal`: their no to our offer | nothing | now Open; noted as Refused; frees its place | noted as Refused; frees its place | nothing |
| `Withdraw`: the player gives it up | nothing | now Open; noted as Withdrawn; frees its place | noted as Withdrawn; frees its place | nothing |
| `VisitEnds` | theirs goes | now Open; noted as Ended; frees its place | nothing | nothing |
| `ClaimEgg`: the player asks for the egg | nothing | nothing | nothing | frees its place; the egg begins |
| - and its place was given back | - | - | - | the egg begins |
| - and its place was given back, and there is no room | - | - | - | nothing |
| - but the player had given it up | - | - | - | nothing |
| `Meet`: another visit from that world begins | nothing | nothing | sends our yes | sends our yes, with their seal |
| - with another run of our app, or another copy | nothing | nothing | nothing | nothing |

- **The guest's own.** An offer in a visit is for the two who are in it. So it counts for nothing unless its parent, home and world are those of the guest, and its key
  begins with the key of that home. The same goes for the other's offer in a yes to ours. Nobody can offer somebody else's pet, or under a key that looks like ours.
- **Two copies of one world** can meet and play, and never pair, whoever of them it is: both would be the same home, and nobody could say which of the two a child is for.
- **Looking at two offers.** As a home is to say its yes it asks whether the two are kin, whether every genome can be read, and whether both name
  the same rules. About kin it asks twice, and both have to say no: by what the two offers bring and nothing else, because that is what stays
  for anybody to look at, and by all it has learned up to now. From its yes on nothing it learns counts any more. The pairing is worked out
  from the two offers alone. An offer that was made when too little was known of its pet's ancestors never comes to anything. The player
  takes it back and makes another, or they meet again.
- **Letter for letter.** An offer key stands for one offer. What comes back with ours in it is compared with what we saved, and the pairing is
  worked out again. If anything differs it counts for nothing, as if it had been lost. Who has forgotten the offer goes by the seal, which
  fits that very pairing and no other. Then nothing else is asked, not even whether the parent is known: a save can be older than that pet.
  It doesn't come back by this. The child has it as a parent all the same, an Outsider with that key if nobody here has it. And as an egg is claimed, its home
  learns the lineages that are in the pairing, because of whoever lives here all of it is known.
- **The seal** is HMAC-SHA-256 with the `secret` as its key, over the pairing as canonical JSON (RFC 8785) by the names in this ontology,
  records that have no order sorted by what identifies them, and nothing written that says no more than leaving it out would. It is
  worked out from the pairing as it was saved, under its own `rulesVersion`, and never saved by who made it. The other's seal goes into the
  Settlement that notes Final. Whether it is right only the other can tell, and a wrong one harms nobody but whoever sent it. In a story of
  the ontology a seal is only a word, and counts as right.
  - Names are without `life:`. Left out is `mirrored`, `disputed` and `hasDied` when they are false, `rolled` at 0, and every list with nothing in it. This may never change,
    or homes no longer know their own yeses.
  - To compare with: the pairing in the story `lost-connection`, sealed with the secret of 32 bytes 00, 01, 02 to 1f, is
    `9036620e71a6dc871547438ee3e88dbccf3d78bf4f0e5e1dcb9c9b86a8cbe636`.
- **An offer lasts as long as its visit.** One that ended is never approved later, also when the player had never taken it back: a phone that
  went on from an older save couldn't tell that apart from one that was. When the phones lose each other just as both say yes, it can be
  that one home has approved and the other never heard. That comes to nothing as they meet again, and the players say yes again.
- **One visit, one pairing.** Once a home has approved something in a visit it makes no other offer in it, whatever became of that. To try again
  they need another visit, which the app can begin at once.
- **A visit is between two apps that run.** Each time an app starts and its world goes on from a save, whichever that is, it draws a new `run` from
  true chance. A Meet names the run it is for (`ourRun`), and does nothing in any other. So nothing of an earlier visit ever begins again,
  whatever is still on its way or waiting, also when an app never notices that its save is an older one. What was approved is told in any run.
- **Messages arrive whole.** The connection is encrypted and checks that what arrives is what was sent, so that a damaged message is as good as
  lost. What still doesn't hold together (keys, children and origins that don't follow from the two offers) gets no answer at all, because
  it isn't known what it said.
- **Not now isn't no.** When a player says yes and there is no room, the pet doesn't want to yet, or nobody can tell yet whether the two are kin,
  nothing is told. The friend's offer goes on waiting, and they can try again in the same visit. A no said too soon could arrive after both
  have agreed and take the place of an egg. So a home says no only to what can never come to anything here any more: to an offer in a visit
  in which it has approved another, and to a yes with an offer of its own that is over.
- **Said again.** Whenever two worlds `Meet`, on whatever visit and with a pet of whichever home, each says every yes again that it ever gave a home of the other, also to what
  its own player gave up, and to what was refused: that no may have come from a phone that had forgotten. So nobody ever has to ask. What is between two partners (`BondTold`)
  is told by world in the same way, because nobody saves in which home of its world somebody lives.
- **Places.** Only `Consent` takes a place, and it asks the policy. What becomes Final after its place was given back has none, and takes none. Its
  child can be claimed as soon as the policy lets it in, however late, and is never counted before that.
- An offer that gets here before its visit has begun waits in `PendingInputs`. Of several that wait for the player the one that was made last
  counts, by its `secondsIn`, whichever arrives last. Of two made in one second it is the one that arrives last.

What that comes to when things go wrong:

| What happens | What comes of it |
| --- | --- |
| Something is lost | An offer or a no ends with the visit. A yes comes again at the next meeting, and so does the answer to it |
| Something comes twice | It finds what it brought about, and does nothing |
| Something comes late, or before what it follows | A yes holds all that its offer would have brought. A `VisitEvent` or an offer whose visit hasn't begun here waits |
| The last yes is lost, and one phone never comes back | Who has both can claim. Who has only its own can't know, and keeps its place until they meet or the player gives it up |
| One home gives up | It loses its own child and nothing else. Its yes stands, and the other has its own child |
| The app dies | Before a boundary is saved nothing of it has happened, and nobody was told. After that it is said again as they meet (section 6) |
| A phone goes on from an older save | New offers have new keys. What both had agreed on comes back to it with its own seal, and it comes to the very same children |
| It meets a home that has only its own yes | It says no. That home frees the place, and both can say yes again |
| Two copies live on | Each can have its own home's child. That is one key in two histories: they can meet, but not pair |

`tools/tests/homes.py` plays this table through random stories with three homes, in which all of that happens at once, and looks for the eight
promises at every step. `test_agreement.py` leaves out one rule after another and expects each to be caught for what it is there for, and it
works out every cell above from the model. That an offer is refused at once as it arrives, and theirs goes with its visit, only spares a player
the wait and a save the clutter. No promise needs it, so those are held by their cells alone.

- **What both work out the same.** The side whose parent's key sorts first is `firstSide`, its home gets child 1, and all chance is a pure function
  of the genetic origin and what is being drawn (section 7). Siblings have one genetic origin each, twins share one. Each child has the
  species of one parent, drawn the same way.
- **By which rules.** Those of the visit's `commonRules`, which the offers name: their numbers, their mutations and their method. A phone keeps
  every version it still pairs under. Without one in common two can play but not pair.
- **What only one of them knows** counts as unknown on both. Before anything is drawn, whatever came after the common rules (`knownSince`) is
  written as `Unknown`, also by the phone that knows it. So both leave alone the same blocks and write the same pairing. If such a
  block would have to be chosen for a body to grow, a genome can't be read safely. So whoever would have to write something as `Unknown` that is in a block which bodies grow
  from makes no offer, and an `Unknown` in such a block makes a genome unreadable. A phone that lacks the whole block can't tell, and needn't: the other one can.
- With both in one home there is one offer from each parent, for each of which the player says yes, and one approval, at once, without a visit.
  Only rules Game 8 and Game 9 stand against that.
- We check form and limits. A changed app can still lie about its own pet. It can't say yes for another player.

## 13. Illness and death

`IllnessDefinition`: `setsInWhen` and `clearsWhen` tests, `emits`, `warningSign`s, `relievedBy` actions, and if fatal
`fatalAfterHours` and `rescueHours` (at least 24). Record `Ailment`: own id, illness, onset, `playerSaw`, ended. An illness
that comes back is a new ailment.

- `playerSaw` comes from the WarningSeen input, which says who is ill, by key, with what and since when. All three have to be so, or it does
  nothing. A serial alone could be given twice: by a forecast that came out otherwise, or by another copy of the world. The player had the
  warning on screen in the app, or acted on it from a widget or notification. A notification merely sent doesn't count, because iOS can't
  tell us it was seen. Only the first counts.
- An ailment can kill a pet from max(onset + fatalAfterHours, playerSaw + rescueHours). Without `playerSaw` it never can: the
  creature stays critically ill, and goes on aging and living in the world. Whoever is no pet it can kill from onset + fatalAfterHours.
- At a boundary, recovery and any help that starts there come before death. The creature can't die of an ailment from the start of an
  activity that relieves it until the last after-effect of that has ended: a dressing works for hours after it was put on. Dying reads
  both. Only then is it looked at again.
- From `playerSaw` of a fatal ailment until it clears, nobody can start on the creature what would make it worse, and what is under way of that
  ends. That is every action whose signals to its Other, or to whoever is near, can push a state in `clearsWhen` away from clearing, directly or through other
  states, in any body. It counts for the Other, and for every creature but the doer in the place where it is done, whoever it is done with.
  So nobody calls up a rain where somebody lies who is dangerously cold. Emergencies and whatever relieves the illness are exempt. It is worked out once from the definitions, and
  REFERENCE.md lists it. So no illness names an action, and a new game needs no change to any illness.
- Every fatal illness has a relief that is an emergency and works by itself. What gates a push counts like what causes it, so a cure can
  take two things at once, such as rest in the warm. But an emergency that wakes whoever would have to sleep for that isn't one, unless what
  it leaves behind goes on working. No emergency makes a fatal illness worse in anyone it reaches, whoever looks on included and whatever
  body they have, at once or by what it leaves behind. So with ten pets in danger each has its own warning and its own time, and all ten can
  be helped in the same second, in one room.
- If several can kill, the earliest deadline wins, then the lowest id. `Death` is one write-once record: second and ailment. The dead keep
  the ailments they had. So whoever reads a save can see for good that the warning was seen, and how long there was to help, whatever the
  rules have become. A pet's names an ailment or says that it was of old age. Only somebody who is no pet can have one with neither.
- Dying writes only that and the portrait. What the creature was doing, or what was being done to it, is ended by Resolving at the next
  boundary, as Interrupted at the second of its death, so there is an occurrence of it like of any other.

**Old age** is no illness. An `OldAgeDefinition` says of a species how long lives last that nothing else ends.
- **How long.** The end comes at the age E = `fullLifeDays` + the sum of `moreDays` x its `scaledBy`, in days since hatching, read as they
  are now. So genes and a good life only ever add days. Nothing can take one away, and there is no way to write that: a pet that was cared
  for badly has `fullLifeDays`, like everybody, and whatever is wrong with it is an illness with a warning of its own.
- **Only what lasts counts:** genes, and traits, which take days to weeks to develop. No mood, hunger or parting has a say, and nobody gets days for
  having less of something. So nothing that a bite or a bad day changes brings an end nearer. That somebody with a partner lives longer is said
  by what being with a partner does to such a trait.
- **It has a sign of its own.** No illness shows by the same one, so whoever sees it knows that nothing is wrong.
- **It is seen from afar.** From the age E - `nearDays` its `warningSign` shows. Aging notes that as `nearSecond`, once and for good, also
  when E moves further away afterwards. The player has seen it by a WarningSeen that names no illness, with whose it is and since when,
  under the same terms as any warning.
- **When.** Dying ends the life of a pet at the first boundary at which all of this is so: it is E days old; its player has seen that for
  `goodbyeDays` (at least three); it has no ailment that could ever kill, whether or not that was seen; it is in no visit;
  and `onlyWhen` passes, such as being asleep and at peace. Until then it goes on living, however old that makes it. So nobody finds a pet
  dead of age who didn't know, and hunger can never pass for it. Whoever is no pet needs nobody to have seen anything.
- **Never as somebody is with it.** Dying comes after Resolving, and the exposures it reads are those of the step before. So it also asks
  whether that is still so: what the creature is doing it was doing all through that step, and nobody has begun, is doing or has just asked
  for anything with it (`CurrentActivity`, `Emergencies`, `CurrentIntent`, and `Visits`). So all that `onlyWhen` may ask of a signal is one
  that a creature gives itself by what it is doing, as sleep does, and that must still go on. Whoever takes a sleeping pet in their arms in the
  very second its time has come holds it, and it goes on living until it sleeps again.
- **Gentler, and later.** Care can raise what gives more days as long as it lives. How its last days feel is made of influences like all
  else, such as what the cold does to old bones.
- **What stays:** its portraits with a last one, its genes in whoever descends from it, all it made, and what others remember of it. They
  miss it until that eases (section 9), and the day comes round. A bond with it is over. The dead keep their `LastDays`, so
  anybody can see for good that it was seen, and when.
- A life in a group has no old age of its own. That is among the perils of how the group lives.

## 14. New content and living pets

Saves are the truth; rules may change under them. Every released version of the rules has a number, and the same number always means the same
rules: the build holds each to the fingerprint it was released with. Released definition names are retired, never renamed or reused. For a
creature that already lives, a new definition gives: a gene, a block or a channel, nothing, because it isn't in its genome; a state, its
starting level; a trait, its starting level, and if its window has closed, the level its genes alone would have grown over that window; a
direction, a chance in parts that haven't decided. Whoever has no level yet for something that applies to it gets it as
soon as the world goes on under the new rules: a creature from Starting, and a thing or place, whose kind now `startsWith` more, from
Wearing. Checking retired names, addresses of founders included, starts with the first release.

**What an older version didn't save yet** is filled in as the save is read, once and before any system runs. No system does it, because most of
it is in what is written once. This is all of it, and whoever adds something that is saved adds here what an older save gets:
- a `localDay`: the day its second fell on, by the `localOffset` there is as the save is read. That can be a day off for somebody who has moved
  since. From then on it stays, like any other
- an `apartSecond`: its `togetherSecond`
- the `serial` of a visit: the next ones there are, by `startSecond` and then by `visitKey`
- a `Sighting` of somebody: none, until it sees them again
- `Presence` of a caretaker who is somewhere: now
- `Customs`: none. It gets into new ones
- `Familiarity` and `visitHours`: none. Everything is new to it once more, and nobody is waited for until they have come a few times

What a save or a friend holds that this version lacks is kept as `Unknown`: its name, the rules it was made under, and its content letter
for letter. It isn't read, changed, guessed at or counted as absent. Once a version knows the name, it reads the content where it is.
- **There is one way for all of it.** As a save is opened, whatever names something this version lacks goes whole into the `Unfamiliar` of
  whoever has it, with where it was: one level of a table, one record of a list, or a component nobody has heard of. When a version knows
  the name it goes back there. So no component needs a rule of its own, and a save that was opened by an older version has lost nothing.
- What travels between worlds, a genome or how somebody looks, holds its unknowns inside itself, so that they travel along.
- Whoever or whatever is itself of a kind this version lacks waits: no system runs for it until one knows the kind.
- What is settled for good and what is worked with never differ. If a save has them differ all the same, what is settled counts.

Whatever a genome can name says in `knownSince` which version first had it, so that a newer phone knows what an older one doesn't.

A `Portrait` keeps how a creature looked when a stage began, when it hatched and when it died: the core, measures, joins, visible states,
traits, the warning signs that showed, and its age. That can't be worked out later. An age means the same in every world, so a portrait can
be shown to a friend.

## 15. How it shows

Whoever draws a creature reads three kinds of looks, and they stay apart:
- **What its body has become:** its traits, and the measures, directions and joins of its parts. That is saved, and stays.
- **What it is doing:** its activity.
- **How it is right now:** its `ExpressionDefinition`s, worked out as it is drawn and never saved. Each `shows` one thing, by one `gesture` of all of the creature, of one `region` of its
  core, or of the parts that pass `where`.

How strong a gesture is: a state's level. For a warning sign 1, from when an illness that has it sets in until that clears. A Character trait
shows the end it is nearer to, x being its level: max(0, 2x - 1), or max(0, 1 - 2x) when `inverted`. When several expressions give one thing the
same gesture, the strongest counts. What a gesture looks like is for whoever draws it, in any style.

- **On any body.** A visible state, a warning sign and each end of a Character trait have an expression that needs no part: of all of the
  creature, or of a region where nothing can grow and hide it. A warning sign always has one of all of the creature, because the core itself
  can have a shape that leaves some region out of sight. The build asks that for the core of every species. So it also shows on bodies that
  nobody has seen yet. Expressions of parts come on top, for whoever has them. Of an egg only the whole is seen.
- **On any number of legs.** Nothing that must be seen needs one. Which foot is hurt isn't said anywhere, and is for whoever draws: always the
  same one of a body, and on somebody without legs the same stretch of it.
- **Where it looks out to.** Whoever longs for somebody looks to where the one it misses most was last seen going: of all it has a relation
  with, the one toward whom the reading Apart is highest, and of that one the `seenIn` of its `Sighting`. If that is where it is itself, or
  there is none, whoever draws it picks some way out, and always the same.
- **It changes nothing.** No definition, component or system can name an expression. Another creature notices the visible state itself
  (section 9), whatever body that is on, and learns nothing from the gesture.
- **Looks never hide it.** Whatever a part is like, clear, glowing or marked all over, whoever draws it leaves what the core shows to be seen: nothing on
  a part covers the regions that take none. The body itself can't have a `Clearness`, which the build checks, so there is always a body to see it on.
- A guest is drawn by the same expressions, from the visible states, traits and warning signs its home showed (`LastSeen`).

## 16. Components

| Component | ownedBy | Holds | Written by |
| --- | --- | --- | --- |
| Origin | World | seed, worldKey, secret, created at (seconds since 1970), rules version; write-once | the app, at creation |
| Branch | World | which copy of the world this is, and which run of its app | the app, at creation, after a restore and at each start |
| Clock | World | last boundary, local offset, next id | the stepper, Receiving |
| PendingInputs | World | list of Input, untilEnded; and how far back others are refused, which only moves forward | the app, Receiving |
| Passages | World | list by the two places, keptForGood: kind, openness | Receiving, Resolving |
| HappeningsUnderWay | World | list: id, happening, place if any, whom it is about if anybody, starts, ends | Surrounding |
| Calendar | World | list by happening, its place if it comes to each, whom it is for and with, keptForGood: the local date on which it last fell, held or passed over, which never goes back | Surrounding |
| AfterEffects | World | list: id, signal, level, receiver, action, participants, ends | Resolving, Receiving (by hand) |
| Occurrences | World | list, keepsHours: action or happening, participants, place, when it began and ended, outcome | Resolving, Surrounding |
| Visits | World | list by visitKey, keptForGood: both pets, homes and worlds, our side, common rules, events, how many were begun, what was brought and what we take that for; and what is being played, of which visit and event | Receiving, Resolving |
| Offers | World | list by offerKey, untilEnded: ours, and theirs that wait for our player | Receiving |
| Pairings | World | list by pairingKey, keptForGood: all that were approved here, or proven to have been, with terms, both sides, each child with its key, home, origin and genome; write-once | Receiving |
| Settled | World | list by offerKey of this world and what became of it, keptForGood: Final, Refused, Withdrawn or Ended; write-once | Receiving |
| HomeKind | Home | its kind; write-once | Receiving |
| HomePolicy | Home | the policy it follows, missing while that is its kind's | Receiving |
| PartOfHome | Place | its home; write-once | Receiving |
| Reservations | Home | list by offerKey, untilEnded | Receiving |
| Deliveries | Home | list by child, keptForGood: second, creature; write-once | Receiving |
| Identity | Creature, Outsider, Home | key; write-once | Receiving |
| Pethood | Creature | whether it is a pet; write-once. What that governs is in section 1 | Receiving |
| PetName | Creature | optional name | Receiving |
| Lineage | Creature, Outsider | genetic origin; founder, two parents, or missing when unknown; whether it is disputed; a founder's line; write-once | Receiving, Starting (the line) |
| LastSeen | Outsider | optional record: name, species, body, visible states and traits when last met; and when that was | Receiving |
| Passing | Outsider | optional second: when this world heard that it has died, and the local date then | Receiving |
| Portraits | Creature, Outsider | list by occasion and stage, keptForGood: age, looks; write-once | Portraying, Dying, Receiving (guests) |
| CreatureKind, ThingKind, PlaceKind | each, and ThingAbroad | its kind; write-once | Receiving; Resolving and Surrounding (things made) |
| Beginning | Creature | second; write-once | Receiving |
| Hatching | Creature | second and local date, missing while it is an egg; write-once | Starting (whoever is of a species that waits for nothing), Hatching |
| Genome | Creature | two sets of blocks; write-once | Starting |
| StateLevels | Creature, Thing, Place | table by state | Receiving, Resolving and Surrounding (things, places), Starting, Physiology, Wearing, Hatching |
| TraitLevels | Creature | table | Starting, Development |
| Scaffolds | Creature | the core it is built on; list by block, keptForGood: which of its two variants the body grows from; write-once | Starting |
| Body | Creature | list of parts by block, address and side, keptForGood: where it is, measures, evidence | Starting, Development |
| CommittedTraits | Creature | table; write-once | Committing |
| CommittedBody | Creature | lists by part: measures, directions, joins; write-once | Committing |
| Whereabouts | Creature, Caretaker, Thing | one of in, inside, held; missing for a caretaker who has gone | Receiving, Resolving, Surrounding (things made) |
| Presence | Caretaker | since when they are there, missing while they aren't | Receiving |
| Gone | Thing | second; write-once | Wearing; Receiving (RemoveThing); Resolving (what something is made of) |
| Crowd | Place | how many live there whom no creature stands for, hatched and eggs | a module, if there is one |
| Unfamiliar | every entity | list of Unknown, untilEnded: what this version lacks the words for | whatever reads a save |
| CurrentIntent | Creature, Caretaker | optional Intent | Receiving, Deciding, Resolving |
| CurrentActivity | Creature, Caretaker | optional Activity: id, action, participants, started, ends | Resolving |
| Emergencies | Caretaker | list of Activity, untilEnded | Receiving, Resolving |
| Exposures | Creature, Thing, Place | list of Exposure, replacedEachStep | Surrounding |
| PushEffects | Creature | list: state, exposure if any, influence, amount, dimensions used; replacedEachStep | Physiology |
| Impressions | Creature | list, keepsAtMost, never forgetting Someone | Learning |
| Experiences | Creature | three lists: first of each event and shared, keepsAtMost; late, keepsHours | Learning |
| Relations | Creature | list by who the other is, keptForGood: when they met and on what local date, when they last did something together, every bond, how many turns that has taken, and of a caretaker at which hours they come | Learning, Receiving (what another home tells) |
| Traces | Creature | list, untilEnded | Learning |
| Sightings | Creature | list by thing or by whom it is of, keepsAtMost, never forgetting Someone | Learning, Resolving |
| Weariness | Creature | table by action: level, last second | Learning |
| Customs | Creature | list by what it comes after and what is done then, untilEnded: how much of a custom | Learning |
| Familiarity | Creature | list by whom or what it knows, keepsAtMost: how well, last second | Learning |
| Ailments | Creature | list by illness and onset, untilEnded | Sickening, Receiving |
| LastDays | Creature | since when the end of its life is near, and when its player saw that; both missing until then | Aging, Receiving |
| Death | Creature | optional record: when, on what local date, and of which ailment or of old age; write-once | Dying |

A write-once component with several writers (Death, Gone, Hatching, Portraits, ThingKind) is allowed only when the schema says why
(`writersBecause`). In the data the systems are numbered by tens in `order`, so that a module can put its own between them.

## 17. What the build checks

- Input: exact JSON types, finite numbers, no nulls, empty lists or nested contexts, ids compared after expansion.
- Structure: every class and field explained; shape agrees with schema; units; roles only where they exist; every component has a
  writer whose scope owns it; write-once has one; source paths unique. Whatever holds records says how they are stored, and an entity of its
  own has an owner, an identity, and is in no other record.
- Samples: everything is checked with `ontology/samples`, again without, and with each direction. Nothing outside names anything in it.
- The game's rules: one that is taken out of `rules.ttl` is lifted. What held it lets everything pass, and the build reports it. One that a
  direction lifts is lifted there alone. Whatever a direction leaves out must be there to be left out.
- What systems know: each is handed all that the definitions ask it to look at, such as what may bring an illness on or keep a life from
  ending, who is related to whom, what day it is, and who of two still lives.
- Birthdays and holidays: every date is a day some years have, and a story that says when its world was created has such a day when it
  claims one, and local dates that could have been. What comes to every place is kept for each.
- Contests: what decides one is something its contestants can have, there are always two at least, only one that was Completed says who did
  better, with one first and a place for everybody in it, or on a visit how well both did; and none brings anybody nearer to what kills, unless that comes just by living, or speaks against whoever it was with.
- Homes and friends: a policy asks only what a home has, lets somebody in, and counts what is promised; what is for a guest involves the two alone, at
  most with a thing of which it asks only what shows, and brings on nothing that kills, unless that comes sooner or later just by living,
  wherever its state rests: a visit may tire; a pairing can
  come about; nothing that worlds tell each other holds an id.
- Old age: it has no way to say that a life gets shorter, or that anything but age brings its end near; only genes and traits give more days;
  it shares no warning sign with an illness; a player always has at least three days; no story has a pet that died of it unseen, too soon,
  on a visit, or ill with what can kill.
- Pets: whatever can take a creature's life knows who is a pet. In a story a pet's death is of an ailment it has, whose warning was seen,
  after the time there always is. Whoever counts heads counts those too whom nobody follows.
- Rescue: every fatal illness has an emergency that helps without what it interrupts; no emergency makes any worse in anyone, whatever body they
  have; whatever ends lives knows of all help that is under way or still at work.
- Sleep: it ends by itself wherever something sets in that can kill, if its sleeper can do anything about that.
- Illness: nobody can be in what it sets in at and what it clears at both, and whoever can have one is handed to the systems that give it.
- Surroundings: nothing reads a signal that places get only later in the same moment; what goes Next has a kind of passage that something
  opens; in a story a passage joins two places of one home, once.
- Stories of friends: kinship by key; every event and every pairing the same wherever it is told; a pairing's keys made of its offers, one
  child for each home, nothing in a child that no mutation could have made of what its parents carry, and no block missing that both sets of
  a parent have; a place for each child to come and for nobody else; nothing claimed before both homes agreed on it, and no egg of two who
  never played. The same message may come twice or late. What was brought to a visit is the same wherever it is told, is a thing of its owner's
  world alone, and is used elsewhere only in that visit.
- Saved bodies: parts attached without circles and in pairs, as the variant they grow from says; what is settled agrees with what has grown;
  only neighbors that went the same way and had something to join with have joined. Nothing of a creature is from before it began. Everybody
  and everything is in some place, and nobody in what is gone. A core that was released is as it was.
- What can come close to certain but never be so, such as an expectation, isn't taken to reach it. And whatever goes by an expectation goes
  by one that something teaches: inverted, one that nobody can ever have would always count in full.
- Inheritance: addresses unique in a block, and the same thing in every species, every line and every genome of a story; a line has the body
  itself where its species has it; sprouts attached to
  something, without circles; founders within their limits and on regions that take parts; a face for whoever hatches, of any line and after any number of
  generations as long as no mutation takes it; one window for all directions. Where a sprout's
  measures start is as it was in whatever it comes from.
- Life: Character never locks, and something can push it each way after its window; nature and nurture for body traits, channels and
  directions; eggs can hatch with only what reaches an egg; no unreachable action, circumstance, reading or signal; every relief directly
  pushes, or through states only, a state its illness tests, the right way; what can be taken for a sign teaches somebody what for;
  reinforcing loops, counting `scaledBy` and curve signs correctly, are declared.
- What is `beyondFounders`: no part gives more than 1, a founder has the sprouts of its species, and each generation adds at most
  additionsPerPassing to a block, grafts from elsewhere included. Only what has something to join with counts for a joined surface, and no graft
  gives that to a part that hasn't. So the most a body can come to is known for every generation, whatever its levels and its care. Only
  what is out of reach is proven by that. REFERENCE.md says which generation is the first with room.
- What competes: each side of a trade-off can be had by itself and never all of it, by what the uses take alone; something else reads what
  is traded; no rule asks for more than there is room for.
- How it shows: everything that must be seen has an expression that needs no part, on every core, and in an egg if an egg can have it, and
  every warning sign one of the whole creature; and none shows what isn't visible.
- It says "possible", never "balanced". Balance is for simulating many lives later.
- The body itself: one at most, attached to nothing, on no side, gone no way, never lost or made again from another, in one block for all
  species, and the only thing that ever takes after both parents at once. Nothing reckons with a measure that goes round. No copy sits
  exactly in its original.
- Between two: whatever begins or ends a bond is wanted by both; no story has kin as partners, wherever it could say so, or a bond only one of
  two in one home knows of; a bond's days and its number agree; longing eases; whoever was away can make up for it, and nobody can die of
  being left, or stay ill of it.
- `ontology/samples/stories/*.jsonld`: each story as starting facts, timed inputs, expected and forbidden results at checkpoints,
  validated against the runtime classes. They become the simulation's acceptance tests.

## 18. Groups

Many lives that are counted and not followed one by one: a herd, a thicket. This is a module, in the folders called `population`. A game
without groups leaves those out with the directions that use them, and nothing else in this document changes. Everything a group shares with
a creature is worked out as in the sections above: what is inherited, how a body grows, what is read from it, what pushes what.

Two things hold it together, and `tools/tests/valley.py` plays both through random lives:
- **A life's time is always settled before it changes hands.** So nobody lives a second twice or not at all.
- **Food is an event of one change.** So nothing is eaten twice, and nobody who wasn't there.

### What is saved

- **A `Cohort`** is so many lives that nobody could tell apart: the same in every component a creature has for what it is, how it has grown
  and how it is, and `Lives` says how many. That is the one test for being of one cohort, wherever lives come together. Whoever differs in
  anything is another, so putting lives together never changes any of them. Its body is that of each of its lives, so every body in the
  world is one that somebody has. Nothing is ever worked out for the mean of a group: a herd of climbers and gliders isn't a herd of animals
  that are fair at both.
- **A `Population`** is a group: where it lives, how (`LivesBy`), how far its time has been lived and what it has felt since (`LivedUntil`),
  and its `Chronicle`. Its lives are its cohorts and whoever is part of it one by one (`PartOfGroup`).
- **A `Stock`** is so many things of one kind in one place.
- **Everybody is counted once:** in the `lives` of one cohort, or as a creature. How many of the first there are in each place is in its
  `Crowd`, which every head count adds (section 7). So following somebody changes no number anywhere, and a home that lets in only so many
  counts a herd in it like anybody.
- **Whoever is followed is part of its group for as long as it is where that is.** Elsewhere it lives by itself: it isn't counted there, has
  no share and is in no peril of it. When it comes back it is part of it again. Nothing has to be written down for that.
- **Whoever isn't followed holds nothing and is inside nothing.** So a group that moves never takes anybody along.
- **A gene pool** is worked out when somebody asks, and never saved. How common an allele is: the sum over all lives of how many of their
  two sets have it, divided by twice the lives. Two groups can agree in every one of these numbers and still have different young, because a
  block is passed on whole. That is why genomes are what is saved.
- Blocks never change, so a save can hold one that many genomes share once. That is for whoever writes saves, and changes nothing here.

### Living up to now

In between, `Dwelling` gives a group at every boundary what its place gives to whoever is in it, and `Weathering` adds level x seconds of
each signal to `feltSeconds`. So a hard week counts whether or not anybody looked, and when the app was open changes nothing.

`Settling` brings a group up to date: all its cohorts, and whoever was let go and is still somebody, live from `livedUntilSecond` to now,
and that is now `livedUntilSecond`. It does so
- at every change of the groups, before anything else of that,
- and at any boundary at which somebody of it is followed or let go, or it is told to live in another way, before that is done.

Whoever is followed lives by itself, second by second. So each second of each life is lived once: with its group up to the moment it is
followed, by itself until it is let go, and with its group from then on. At a boundary that is both, the time until then is settled first,
then what was asked is done, and then the group changes. That way counts for all alike.

How a stretch of time is lived:
- States, traits and parts move as in sections 6 and 7, in one step as long as the stretch: each signal at the mean level it was felt at,
  and what the way of life emits. What it reads of a body and of how it is doing is as the stretch begins.
- **What is settled for life cuts it.** A stretch ends wherever a window of these lives closes, a stage of theirs begins or an egg is ready,
  and the next goes on from what was committed. So a part that was suppressed on its fourteenth day has grown for fourteen days and not one
  more, also when a year is crossed at once. An egg is looked at every `changesEveryDays`, however far apart changes are.
- Where lives of one cohort come out differently, which only chance can bring about, they are two cohorts from then on.

### When groups change

Groups have boundaries of their own on the one timeline: every whole multiple of `changesEveryDays` since the world was created, at the
nearest second. All of them change at the same ones. Only then is food shared out, does anybody die of a peril or have young, and does
anybody go elsewhere. Each of these is for the d days since the last change (`changedSecond`), however often the group was brought up to
date meanwhile. Everybody who is followed, pets first of all, lives on second by second and notices nothing of that.

`Turning` does all of it as one thing. It works out each part below from how it found the groups, one after another, and stores the whole at
the end. So nothing it needs is gone before it needs it, and nobody has to be told in between who was caught or who is left.

**1. Sharing.** Whatever there is of a food in a place is a whole number: what is `left` of a stock, or the lives of that species that are
part of a group there. It is shared out once, among all who want some of it there.
- **What a life wants** is `wantsPerDay` x d. It goes for that many, a part of one being a draw. Each it can get at with the chance that
  `reachScaledBy` gives. Whoever is followed out of a group is one life of it like any other. A pet goes for `petWantsPerDay` x d of every
  stock.
- **Of a stock:** if there is enough, each gets all it can get at. If not, each single one of these has a draw, and the lowest get what
  there is. So no order of cohorts, groups or pets ever decides, and never more is given than there is.
- **Of living food:** whoever goes for one meets one of those that are there and not yet caught, drawn, each as likely as the next, and
  never itself. It catches that one with the chance their two bodies give. In what order they go is drawn too, and whoever has been caught
  goes for nothing more. So each that is eaten is somebody real, who dies of it, once, and nobody is who can't be caught. Pets aren't there
  for that.
- **What it does.** Lives of one cohort that got different amounts are two cohorts first. Then the food does all it does, right there:
  whatever the way of life emits by how much was got pushes them for as many days as that food is for. More than was wanted lasts longer and
  doesn't count for more. That is only the push itself: the time has been lived already.
- What falls to a pet is taken from the stock and lies there as things. It can eat them, and it can fall ill of hunger like anybody. But it
  is a pet: see section 13.
- `Fed` says for each life what it wanted and got. It is there for that one boundary, as an exposure is, for whatever asks how much was got,
  and nobody ever takes it along.

**2. Dying.** Whoever was caught. Then each life has one draw for all its perils together: 1 - the product of (1 - `perilPerDay` x
`perilScaledBy`)^d over those whose `perilWhen` passes. That is all that selection is: some bodies, by the readings they have, are likelier
to be there afterwards. A cohort has no ailments: what hunger and cold do to it is in its perils. Whoever is followed can have both.

**3. Having young.** Each life for which `breedsWhen` passes has `youngPerDay` x `youngScaledBy` x d of them, a part of one being a draw.
The second parent is drawn from the others for which it passes, each life as likely as the next. Nobody has young alone. Each young one is
passed on, mutated and begun as in section 7, and hatches at once if it has nothing to wait for. A creature that has young is somebody from
then on (`HadYoung`), also when the young are among many and nobody could ever ask them.

**4. Bearing.** `bearsPerDay` x `bearsScaledBy` x d new things for each life go to the stock, a part of one being a draw.

**5. Roaming.** Each life that isn't followed goes with 1 - (1 - `roamsPerDay` x `roamsScaledBy` x openness)^d, to a place drawn from those
that passages lead to. If it `roamsTogether`, one life is drawn and all go if that one does. Whoever is followed goes by itself, or stays.
Then two groups in one place that live in the same way become one with the chance 1 - (1 - `mixChancePerDay`)^d. Two that live in different
ways never do.

| What happens | What becomes of the groups | Told by |
| --- | --- | --- |
| All of it goes | It goes on, elsewhere | itself: Moved |
| Some of it goes | It goes on. Those who go to one place together are a new group with the same way of life. If nobody stays, the largest of these parts is the old group | both: Parted, and Began |
| It comes to where another lives | Both go on | both: Met |
| Several become one | The largest goes on, equals by the lower id. All that are linked by such draws become one at once, and every other one of them ends | whichever ends: Merged |
| Nobody is left where it lives, but somebody who was followed is elsewhere | It goes on, where that one is | itself: Moved |
| Nobody is left anywhere | It ends | itself: DiedOut |

- **Likenesses.** With Began, Parted, Merged and DiedOut the chronicle keeps how `likenessesKept` of its lives looked, those of the largest
  cohorts first, then by what they are. Of a group that died out they are those the change found, or whoever was the last of it and died
  since the last one, followed or not. So the last of a kind can always be seen again.
- **What is gone doesn't come back.** A variant that nobody carries any more can't return but by a mutation like the first, and that has
  another address. A group that ended stays as its chronicle, and none is ever given its id.

**Chance** is a pure function, as in section 6. Whoever has no id is drawn for by its group, by all that tells its cohort from the others,
and by which of its `lives` it is. They are alike, so it makes no difference which is which. A birth is drawn for by its first parent, named
so or by key, and by which of its young in that change it is, and its genetic origin is worldKey / branch / second / those. New ids are
given in the order of these names. So nothing that is ever drawn, and no address that stays for good, depends on how anything was stored.

### Following somebody, and letting go

- **`Follow`** takes one life out of a cohort, once the group's time has been lived up to now. Its species, genome, moments, body and levels
  go to a new creature, and the cohort has one less. It gets an id and a key of its own, and `isPet` false. Its lineage is missing. Nothing
  is drawn, nobody is born, and nothing is made up for the past. It knows nobody yet.
- It is still part of its group. It gets what the way of life emits from `Dwelling`, has its share, can be eaten, is in every peril and has
  young, like any other life. When it dies so, its `Death` has no ailment. Being followed protects nobody.
- **`LetGo`** settles the group's time first too. What the creature was doing ends, and so does what others were doing with it. What it held
  is put down, and it gets out of what it was in. It is then one of the group that lives where it is: its own; or else one of its species
  there, the largest; or else one that begins with it and lives as its own does.
- Then it looks whether this is somebody: whether it has a `petName` or `HadYoung`, whether any impression, trace, experience or relation of
  anybody names it, and whether anybody descends from it. If not, it goes to the cohort that is the same in everything, or is a cohort of
  its own. The creature is gone then, and so is what it had learned.
- If it is somebody, it becomes `Unfollowed`. Nothing that runs for one creature at a time runs for it any more, and its group treats it as
  a cohort of one. It keeps its key, its name and its memories, and `Follow` brings it back as itself.
- For a pet neither ever does anything.

### Skipping ahead

`Skip` goes on from second s to a later second T at once. In a world where a pet lives it does nothing. Otherwise whoever is followed is let
go as above. From then on the only boundaries are changes of the groups: at s + `skipsEveryDays`, twice that and so on for as long as that
is before T, and a last one at T for whatever is left. So every day is accounted for, and each of these is for just the days since the one
before. The next change after that is at the next whole multiple of `changesEveryDays`, for the days since T.

What cycles and places gave meanwhile is felt as at any time. No happening is drawn for it. `skippedSeconds` grows by T - s, and is added to
the device's time from then on. Because a skip is an input, a replay skips the same. It is coarser than living through that time, and
doesn't come to the same.

### Without a mind

A species with no `temper`, such as a plant, never decides, expects or learns. Deciding and Learning do nothing for one, and it has no
Character traits. With `startsWith` it has only the states that mean something for it. Its genome, its body and its illnesses are like
anybody's.

### Which system does what

They run between the others, by their `order`. All but Weathering spare pets (`sparesPets`).

| After | System | runsFor | Does |
| --- | --- | --- | --- |
| Receiving | Settling | World | Living up to now, for every group that changes, or of which somebody is about to change hands |
| Settling | Following | World | Settle, Follow, LetGo, ChooseWay and Skip, after everything else that was asked in that second |
| Portraying | Turning | World | A change of the groups, all of it |
| Surrounding | Dwelling | World | What reaches each group, and what living in one gives to whoever is followed |
| Learning | Weathering | Population | Adds up what was felt in the step |

| Component | ownedBy | Holds | Written by |
| --- | --- | --- | --- |
| Lives | Cohort | how many | Settling, Following, Turning |
| PartOfGroup | Cohort, Creature | its group, if any | Settling, Following, Turning |
| Fed | Cohort, Creature | list by food, replacedEachStep: what one life wanted and got | Turning |
| HadYoung | Creature | since when, if it has; write-once | Turning |
| Unfollowed | Creature | since when, if it is | Following |
| LivesBy | Population | its way of life | Following, Turning |
| LivedUntil | Population | up to when its time has been lived; when it last changed; table of what it felt since the first | Settling, Weathering, Following, Turning |
| Chronicle | Population | list, keptForGood: when, what, with whom, where, how many, likenesses; write-once | Following, Turning |
| Supply | Stock | how many are left | Turning |
| Skipped | World | seconds | Following |

Besides these a cohort has CreatureKind, Beginning, Hatching, Genome, Scaffolds, Body, CommittedBody, TraitLevels, CommittedTraits and
StateLevels, a group has Whereabouts and Exposures, and a stock has ThingKind and Whereabouts. A system that brings an entity into the world
with all of that says so in `bringsWhole`. What is written once is written then, and that isn't a second time.

### Stories of groups

Told with `wild-valley`:
1. **Last berries.** Three want the last, one of them a pet. One gets it.
2. **Starving herd.** A herd can die out, and so can one of it that is followed. The pet beside them can't, before its player has seen that
   it is ill.
3. **Last one.** The last of a herd is followed. The herd hasn't died out.
4. **Back to the herd.** Two are let go, one after the other. One has a name and stays who it is. The other met nobody who could remember
   it, and is nobody again.
5. **Briar.** It grows and never wants anything.

Told with `behavior-first`:

6. **Same genes.** In two herds every gene is as common, and only in one can some of the young have both.
7. **Hidden carriers.** Nobody shows it, and some of the young do.
8. **Two strategies.** Some with sails and some with down in one herd, and nobody with both. The player only ever said how they live.
9. **Divided valley.** A pass opens. The two can meet without mixing, and can become one, in which the larger goes on.

### What the build checks

- A group saves nothing about genes as a whole. A pet is part of none, and no world with a pet has skipped.
- Whatever can end a life reads `Pethood`, and goes by ailments or spares pets. What brings somebody in whole brings all it can't be
  without.
- Every feeding, peril, breeding, bearing and roaming can come about in some life. Numbers for all groups are there once.
- In a story, in the order in which things are asked: no life is followed twice, and nobody who is nobody any more. Whoever is let go stays
  somebody if it has a name, had young or is known by then, and may do so if anybody with a mind was there with it. Until the groups change
  it is certain how many there are, and after that nothing is said about it. A group that is no more has no lives, and of two that become
  one, one goes on. That some of a group can come to show certain genes, or never will, is proven from the genomes its lives have, and those
  of every group that could get there.
- It never says that a group lasts, or that anything comes of selection.

## 19. Left out for now, and addable without changing the above

Nutrition detail, sleep stages, pathogen strains, weather beyond happenings (wind, puddles, how much snow lies), pathfinding, diary episodes,
species-specific traits, affordance-level generalizing, sharing out among some parts of a body only, showing what a creature
expects of whom it looks at. Of groups: sexes and who chooses whom, what a herd is to a pet that sees it, illnesses that spread through
one, a reading of how common a gene is or how far two groups have drifted apart, and taming somebody wild.
