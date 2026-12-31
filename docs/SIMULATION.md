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
10. **One-sided.** Two romp. One comes to like the other, who is too tired to learn anything. No egg, and nobody is told why.
11. **Lost connection.** Both agreed, one yes got lost, and the game was updated meanwhile. The same egg comes, once.
12. **Twins.** One genome in two homes grows two bodies.
13. **Two eggs.** A warm egg and a cool one give different hatchlings, and neither can die.
14. **The wing.** Four generations for one joined surface. No founder, child or grandchild has room for it.
15. **Stove.** Two are cold, one of them near a stove. It gets warm and calm without touching it, and thinks well of that stove.
16. **Door.** In January a shut door keeps the cold out of one room, and an open one lets it into the other.
17. **Last place** (hard limit). A pairing and a move want it. One gets it, and the egg that was promised comes all the same.
18. **Crowded home** (crowding). Two fatal wounds at once, and one player saves both. The other home is untouched.

A story can be told in several worlds, each with its own clock. Each says who is in it, what gets there, what is lost on the way and when its
rules change. The last two are told with a direction (section 11) laid over the samples.

## 1. Kinds of thing

| Root | Meaning | Where |
| --- | --- | --- |
| Definition | A kind, fixed when the game is built (blanket) | `ontology/data`; what is only there to try things out, `ontology/samples` |
| Part | A piece of a definition, written inline in it (a test inside an influence) | inside its owner |
| Entity | One individual in one world (this blanket) | the save |
| Component | State owned by one entity | the save |
| Record | One fact involving several things | the save, inside a component |

**Entities:** `World` (one), `Home`, `Creature`, `Outsider`, `Caretaker`, `Thing`, `Place`. `Agent` is a Creature or Caretaker, `Individual` a
Creature (lives here) or Outsider (lives elsewhere), and `Someone` any of these three. Ids are typed, come from a counter in the world and are never reused, so a pet can
remember a lost blanket. Each has a kind: `SpeciesDefinition`, `ThingKindDefinition`, `PlaceKindDefinition` or `HomeKindDefinition` (a
Caretaker and the World need none).

**Who is who.** Ids are for use inside one save. An Individual or a Home also has a `key`, for all worlds and for good. Whatever two worlds tell
each other or agree on names everyone by key.
- `worldKey` is drawn once, and `branch` at the start and again whenever a restored copy goes on. Both come from true chance, never the
  seed.
- A founder's or home's key is its worldKey, the branch it began under and its serial, joined by `/`. A child's is its pairing's key and its
  place in that.
- Keys are compared whole. Two histories that claim one key are a conflict, and nothing is merged. The two can meet, but not pair.
- `geneticOrigin` is the one conception a genome came from: a founder's key, or what the pairing gave. Twins share one. It needn't
  be anyone's key.
- An Outsider is one record for each key. No system runs for it, and nothing done here can name it. It takes part only in what a visit agreed
  on (section 12). What isn't known of its lineage is missing, and can be filled in once. A founder is known to have no parents, which is
  something else.
- `Pethood` says that a creature is a pet, for good. The game's protections come from that and not from being followed one by one.
- `PetName` is what the player calls it. It says nothing about who it is.

**How this is built.** As an entity component system: entities are ids, components are what is saved about them, and systems are what
changes them, besides what the app or the stepper does (`alsoWrittenBy`). ATLAS.md goes through it in "How the game is built".
- A definition is never an entity. Components and records point to it by name.
- Whatever in a component holds records says how in `storedAs`. An `OwnEntity` is an entity of its own with a link to the owner of the
  component, so that it can come, change, be found and go without the others: an impression, an ailment, an activity, a part of a body.
  What is `Whole` stays in the component in one piece, because it is only read or passed on together, or is one at most that nothing refers
  to: a genome, a committed body, whereabouts. What is in a record is kept with it.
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

Cuddle: Doer caretaker, Other pet. Wrap up: Doer caretaker, Other pet, Thing blanket. Bring: Doer pet, Thing blanket, Other
caretaker. Hide: Doer pet, Thing box. Brush: Doer caretaker, Other pet, Tool brush. An entity that sees or hears it without a role is a
Bystander.

## 3. Tests and factors

A **Test** is one of these parts, recognized by its key:
- `quantity` with `atLeast` and/or `below`, and of a reading also `atMost`, which looks at its raw amount
- `duringStage`
- `expects` a Dimension of a role (`about`), with `atLeast` and/or `below` (Self's own expectation), and `firsthand` when only what it lived
  through with that very one as its partner counts
- `circumstance`: a named `CircumstanceDefinition`, whose `onlyWhen` is a list that must all pass
- `anyOf` / `noneOf`: a list of the tests above. They don't nest in each other; use a circumstance. Circumstances can't
  refer to one another in a loop.

A list called `onlyWhen` passes when every test in it passes. An empty one passes.

A **PartTest** asks something of one part of a body: `channel` with `atLeast` and/or `below`, `wentToward` a direction, or `growsFrom` a
region (it or what it is on begins there). `where` is a list of them that must all pass.

A **Factor** is a number from 0 to 1: a `quantity`, `howWellOr` (how well an action was done, or this when nobody played it as a game;
only in what that action emits), or `expects` + `about` with `side` Good or Bad (the size of a good
expectation, 0 if it is bad, or the reverse, and `firsthand` as above), through a `curve` (Linear, or Saturating 1-(1-x)^2, or Steep x^2),
optionally `inverted` (1 minus the result). A list called `scaledBy` is their product, 1 if empty.

`quantity` tests and factors may say `of` a role; the default is Self. A signal read by a test or factor is its highest
current exposure. A quantity the entity doesn't have fails its test, is 0 in a factor, and as a cause pushes nothing, not even through
a Centered curve. So having no such gene is different from having it at 0.

Of a guest only visible states can be read, as last seen (`LastSeen`), and never what it expects. What it is, for what is expected of its
kind, is there too.

**Self** is: in an influence, drive or dimension, the entity itself; in a pairing, a home's own creature; in a home's policy, that home; in an action, the Doer; in `declinedWhen`, Other; in a thing or place
kind, that thing or place; in an illness, the ill creature; in a happening, its place.

## 4. Causes

`InfluenceDefinition`: `cause` (Gene, Signal, State, Trait or Reading), `effect` (State, Trait, or a Channel or Direction of parts `where`
that passes), `during` (Egg, Hatched or Both; Hatched when left out), `strength` `strengthPer` a
Timescale (a unit, not a schedule), `responseCurve` (Linear x, Centered 2x-1, Saturating, Steep), `onlyWhen`, `scaledBy`.

- An influence stays inside one entity: cause and effect are both Self's. Only emissions cross between entities.
- Roles other than Self are allowed only when the cause is a Signal, because only an exposure knows who was involved.

**States** have `describes`: Creature, Thing or Place. A creature has every Creature state whose `during` is its phase. A thing or place
has only those its kind lists in `startsWith` (state, level). `startingLevel` is the default. `restingLevel` with `halfLifeHours` are
optional together; without them a state stays where it is put. Lifelong traits may have them too, so muscle can waste. Rule of thumb: if
it returns to rest by itself in hours or days, it is a state.

**Signals** are what an entity is exposed to. An exposure keeps its participants, so nothing is added up before rules that
ask who did it have run.

## 5. Where signals come from

An **Emission** part: `signal`, `level`, `to`, `onlyWhen`, `scaledBy` (roles allowed), and either throughout, or
`afterSeconds`: for that long after a successful end.

| Emitter | `to` | When |
| --- | --- | --- |
| Action | Doer, Other, Thing, Tool, Place, Bystanders | while it is done |
| Happening | Everyone (creatures in reach), Things, Places | while it lasts |
| ThingKind | Inside, Holder, Around | always |
| PlaceKind | Inside, Next | always |
| Illness | Bystanders | while ill |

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
read only cycle signals. `CycleDefinition` (daylight, winter): gives one signal to every place from local time: `period` Day or Year,
`peaksAt` (share of the period), smooth between 0 and 1. The local time offset is an input. Places pass their signals to who is inside
through ordinary emissions, scaled by the place's own states.

**Order:** cycles give their signals to places; happenings start and end; happenings emit; place kinds emit; everything else
emits. Only happenings and place kinds may read signals in their emissions and tests: a happening only cycle signals, a place
kind only those of cycles and happenings. So nothing waits on itself.
- Two places that are Next to each other never wait on each other, because neither of them receives what the other gives.
- A place does receive what a thing gives Around, and what an action gives to its Place, but only after it has given off its own. If that
  were a signal it reads, it would have to wait, or would read half of it. The build refuses that: such a signal needs a name of its own.
- States and `openness` are read as they are at the boundary, so what a signal does to them counts from the next one on.

**An exposure** holds: signal, level, receiver, source (the activity, happening, thing, place, ailment or after-effect), its definition,
participants, and the dimensions any expectation used in working out its level. The same signal from one source to one receiver is one
exposure, at its highest level. Participants: an action's own; a happening's Place; a thing's Thing and Place; a place's Place, also for
whoever is Next to it; an illness's ill creature as Doer. After-effects have their receiver, level and participants fixed when the
action ends, so an eaten apple can still matter.

**Whereabouts** (Creature, Caretaker, Thing): exactly one of in a Place, inside a Thing, or held by an Agent. No loops.
Being inside counts as being in the place that contains it.

**Passages** join two places of one home, one at most for each two, the same from either side. Each has a kind (a door), with its
`travelSeconds`, and an `openness` that stays as it is until an action's `leavesOpen` changes it. A home that has none is open throughout
for whoever goes, and nothing gets from one of its places to the next.

## 6. Time

Time is whole seconds since the world was created. The world is a chain of **boundaries**: every whole minute, and every
second where an input takes effect or something starts or is due: an activity, happening, after-effect, window, life stage,
trace deadline, ailment deadline, or an intent to settle. A **step** [s, t) goes from one boundary to the next, 1 to 60 seconds.

**At a boundary, at once.** The pet's answer to a touch comes from here.

| # | System | runsFor | Does |
| --- | --- | --- | --- |
| 1 | Receiving | World | Applies this second's inputs in order, one after another (sections 11 and 12) |
| 2 | Starting | Creature | One just begun: starting levels, body, a founder's genome and hatching, a child's genome from its pairing. One that lives already: what newer rules add (section 14) |
| 3 | Resolving | World | Ends what is over, also when somebody in it has died; takes out things that are gone, settles intents, starts activities, moves things |
| 4 | Dying | Creature, hatched | Section 13, and keeps a last portrait |
| 5 | Portraying | Creature | A portrait when a stage begins at t, or it hatched |
| 6 | Surrounding | World | Section 5: happenings, then every exposure for the coming step |
| 7 | Deciding | Creature | When idle, interrupted, or something it noticed began; also when `endsWhen` passes. Writes an intent |

**Across the step, once its end is reached.**

| # | System | runsFor | Does |
| --- | --- | --- | --- |
| 8 | Physiology | Creature | States; notes what each push did |
| 9 | Wearing | Thing, Place | The same for things and places, without the note; marks a thing whose kind says `goneWhen` as Gone |
| 10 | Development | Creature | Traits, and the measures and evidence of each part |
| 11 | Committing | Creature | Whatever a window has closed on by t |
| 12 | Hatching | Creature, egg | Hatches when `hatchesWhen` passes |
| 13 | Sickening | Creature, hatched | Ailments begin and end |
| 14 | Learning | Creature | Section 9, and the experiences it keeps |

- Each system finishes for every entity before the next begins, and reads all its inputs before storing anything. Rates use
  values from the start of the step: a system that needs a component another has already moved declares `readsAtStart`. Learning does, for all
  that says how readily a creature learns.
- A world that is saved or shown has finished the first half of its last boundary.
- An intent from Deciding is settled at a boundary one second later. After a Failed one, the creature decides again no sooner
  than the next whole minute, unless something new begins.
- Thresholds (tests) are looked at only when their system runs. Crossing one mid-step makes no boundary. That is the rule, not
  an approximation to be corrected. Only deadlines make boundaries.
- Windows and stages are half-open [opens, closes). Their ages are whole seconds, counted from Beginning or from Hatching as each says
  in `countsFrom`. Dead creatures are skipped by everything, and so is what they were doing: it gives nothing off any more.

**Inputs** are records: id, second, sequence number, payload. The same id twice does nothing. All inputs of one second are applied
together, so the second still being lived is never processed: advancing to now stops before it. An input for a second already done takes
effect at the earliest one that isn't. If the device clock goes back, the world waits.
- **Requests**, from the player: Act, Stop, AddThing, MoveThing, RemoveThing, AddPlace, AddPassage, AddCaretaker, EstablishHome, ChangePolicy,
  MoveCreature, NamePet, Found (only in the world's first second), Consent, Withdraw, ClaimEgg, ClockOffset, WarningSeen, ConfirmAbsence
  (needed before the world crosses a gap longer than `longestTrustedAbsence`). None can name what a creature inherits or how it is to grow.
- **Messages**, from another phone: Meet, VisitEvent, VisitEnds, OfferArrives, ProposalArrives, Refusal. No player writes one.

True chance (`worldKey`, `branch`, each phone's part of a `visitKey`, `chanceHalf`) is drawn by the app and comes in with an input, so replaying
the inputs still gives the same life.

**Advancing** never makes a boundary, so when the app was open changes nothing.

**One step for a state** with level x, rest r, half-life H, over h seconds, with f a push per second (strength / seconds in
strengthPer x response x scaledBy; every exposure is its own push) and F their sum: e = r + F H / ln 2, then
x' = clamp(e + (x - e) 2^(-h/H)). Without a half-life, x' = clamp(x + F h). The clamp comes once, last.
What one push did is that push alone: f H / ln 2 x (1 - 2^(-h/H)), or f h. If the clamp cut the result, the pushes toward
that end are scaled down equally until the total is what happened. So opposite pushes both count, even when they cancel.

**Chance** is a pure function of (world seed, system, second, entity, purpose, and the ids of whatever is being drawn for).
A part's position is never used. Unrelated draws can't shift each other. Only systems declaring `usesChance` are handed it.

**What replay promises:** the same starting world, rules version, seed and accepted inputs give the same life. A forecast,
for widgets and notifications, is a copy of the world advanced with no further inputs. It is thrown away afterwards, and is
only true if nobody does anything.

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

A genome is two sets, one from each parent. A set has blocks, at most one variant of each `BlockDefinition`. A block has occurrences:
alleles (a gene and a level) and sprouts (where a part is attached, how it is turned, and levels by channel and direction).

- **Addresses.** An occurrence's full address is its block and its address there. The same one means the same inherited thing, in any
  world and any species. It never depends on who carries it or on a place in a list. A founder's are written in its species. A new one is
  geneticOrigin / which set / mutation / address of its source, so what came about separately never shares one. Addresses are compared
  whole.
- **Showing.** Two alleles at one address give their mean (Blended), the higher (HigherWins) or the lower (LowerWins). An unmatched one
  is paired with itself (Alone) or with 0 (AgainstNothing). Over all addresses of a gene: the sum, at most 1 (Added), or the highest
  (Highest).
- **Founders.** Each of the two sets is drawn by itself: founderMean + founderSpread x t, t from a triangle on -1 to 1 peaked at 0, clamped.
- **Passing on.** For each block, one of the parent's two, whole, with equal chance. If one of its sets lacks the block, that is what is
  passed on half of the time. A block that holds an `Unknown` stops here: it is handed on as it is.
- **Mutating.** Each `MutationDefinition` gets one draw for each occurrence it fits (a Shift in sprouts one for each level), with chance
  mutationChance x scaledBy, read from the parent's genes. All look at the block as it was received. Then, in this order: Shift and Move
  add a uniform draw within +/- mutationSize, a level clamped and a turn going round; Copy adds the same at the same place; Extend adds
  one with the same levels at the far end of its source (`along` 1, not mirrored); Lose takes out what was there before, if nothing is
  attached to it by now. New sprouts beyond additionsPerPassing, chosen in a drawn order, don't happen, nor does anything past
  mostOccurrences or deepestBranching.
- All these draws are keyed by the genetic origin, the set, the mutation and the address, so twins get the same.

### Growing a body

A body is the species' core with parts on it. No mutation touches the core. A genome says nothing about minds, actions or homes.

- **Which parts.** Starting takes one variant of each block, by its `scaffoldExpression`: the one with more sprouts (Fuller) or with fewer
  (Sparer), and between equals one drawn from the genetic origin. The other stays in the genome. Each sprout gives a part, and one more on
  the other side if it or anything it is on is mirrored: never more than two. A sprout on a region the core lacks, or where that takes no
  parts, doesn't grow, nor does what is on it. If there are more than mostParts, the ones nearest the core come first, then by block and
  address. After that no part comes or goes. The saved body is the truth and is never grown again.
- **Measures.** A part has the channels its sprout names, each from startingLevel. A measure moves as a state does (section 6), with the
  sprout's level as its rest, the channel's half-life, and the pushes on it. Only the time is cut: h x plasticity instead of h.
- **Directions.** Evidence starts at leaning x `leaningCounts`; pushes x plasticity add to it, and it never falls below 0. When their
  shared window closes the highest wins, and equals are drawn between. Channels that direction doesn't favor, and that aren't committed
  yet, are committed as they are, `suppressed`.
- **Joining.** Two parts are neighbors when one is attached to the other, or both to the same part or region. Parts on opposite sides are
  not, but a part in the middle can be a neighbor of both. Once both neighbors have committed at least `joinsAt` and went the same way,
  they join. All that are linked by joins are one surface. What is attached to what doesn't change.
- `CommittedBody` holds what can't change any more, by part: measures, the way it went, joins. Bodies lock part by part.

### Readings

A `ReadingDefinition` is worked out when asked, never saved and never pushed. Its raw amount R comes from:
- **A body** (`gathers`): a part that passes `where` gives the product of its measures in `multiplies`, 0 if it lacks one. Joined parts give
  their sum, as one. Then the Sum, the Largest, or the Count of all these.
- **Who is there** (`includes`): Hatched, Eggs, Guests and Things in the same Place or Home (`within`), each once, the reader included. Of a home
  also Reserved, the places promised to children, and Places.
- **An age** (`ageSince`): days since Beginning or Hatching.
- **A ratio**: `portion` / `over`, raw amounts of readings and levels of anything else, or `whenNone` if `over` is 0.

Its level is min(1, R / fullAt) x scaledBy. `atMost` looks at R. Gliding is such a reading, so two different bodies can both glide.

### Eggs

An egg is a creature that hasn't hatched: one identity throughout. A founder has hatched as it begins. A child's egg begins when it gets
here, so nothing of its life is missed.
- What has `during` Egg or Both applies to it, and nothing else. An action reaches it only if `otherIs` names Egg.
- When `hatchesWhen` passes it hatches at the end of that step. States for one phase only are dropped, or begin at their starting level.
  Those for both go on.
- It never falls ill and never dies: Sickening and Dying aren't handed one. That is the game's rule (Game 10) and could be lifted.

## 8. Actions

`ActionDefinition`: `performedBy` (Creature or Caretaker), `during`, `shortestSeconds`, `longestSeconds`, and optionally: `involves`
(which of Other, Thing, Tool, Place it takes), `otherIs` (Egg, Hatched, Caretaker, Guest), `needsAffordance` (of the Thing),
`toolNeedsAffordance` (of the Tool), `leavesOpen`, `onlyWhen` (roles allowed), `endsWhen` (tests), `exclusive` (one at a time per Thing and
Tool; default true), `occupiesOther` (interrupts what Other was doing),
`declinedWhen` (tests, Self is Other), `moves` (part), `makes` (parts), `staysInside`, `emits`, `effort` (Weight), `effortScaledBy`,
`durationScaledBy`, `dullsNoticing` (Level; sleep), `emergency`, and for creatures `appeal` and `hopes`.

**Life of an action:** an `Intent` (what an agent wants) is settled by Resolving into an `Activity` or an ended `Occurrence`.
- Claims on the same thing at once are ordered by who already uses it, then a seeded draw. The rest Failed. A thing is
  reserved while an exclusive activity names it; that isn't stored anywhere else.
- Starting checks that participants are there and alive, affordance and `onlyWhen`. In reach means in the same place. For a thing
  remembered elsewhere, the doer first goes there. If it isn't there: Failed, and it forgets that sighting. A Tool must be with the doer or
  in the place where it is done, and is another thing than the Thing.
- **Going somewhere** takes the World's `travelSeconds` in a home without passages. In one that has any, it takes the shortest way through
  passages that aren't shut, the `travelSeconds` of all on it together. With no such way it is no candidate, and if the way was shut
  meanwhile: Failed. What a player moves by hand goes anywhere.
- `leavesOpen`: at Completion, the passage between the place the doer is in and its Place gets this `openness`. Nobody has to go to that
  Place for it. Without such a passage: Failed.
- A creature's end is drawn between the two durations at the start. A caretaker's is its Stop, or the longest.
- **Completed:** its time was up, the doer chose to stop or `endsWhen` passed after `shortestSeconds`, or it used up the thing.
  **Interrupted:** any earlier or outside ending, also when its doer or Other dies. **Declined** and **Failed:** it never started.
  After-effects follow Completed only. What it emitted while going on counts either way.
- `moves`: `what` (ThingToDoer, ThingToOther, DoerIntoThing, DoerToPlace, DoerToOther) and `at` (Start or Completion). An agent
  inside a thing gets out when it starts an activity, unless that has `staysInside` or involves that thing. An agent puts a held
  thing down when it starts an activity that doesn't involve it, as Thing or as Tool. Given to a creature, a thing is held; given to a caretaker,
  it is put in the caretaker's place.
- `makes`: `howMany` new things of `madeKind`, at Start or Completion, given to the Doer as a move would or put in its place. Only ever
  things.
- A doer's `effort` is multiplied by `effortScaledBy`. Both durations are multiplied by `durationScaledBy` as it starts, rounded up to whole
  seconds, at least 1. `travelSeconds` is multiplied by the `travelScaledBy` of the doer's species in the same way.
- `howWell` (Level) can come with an Act, from a small game the player played, and stays with the intent and the activity.
- **Emergencies** are for saving a life. Receiving begins one at once, wherever the creature is and whatever it is doing, and keeps it in the
  caretaker's `Emergencies`, beside their one activity. It takes its longest time, and nothing anybody does ends it sooner. So a caretaker
  can have any number under way.
- What names `Guest` can be done with somebody from another world, and only in a visit. It involves the two alone.
- The caretaker is always in the world, wherever the app put it. Whether the app is open is not part of the simulation. What a
  pet brings while nobody is looking is lying there when they come back.

**Gone.** A thing marked Gone keeps its id and kind for good, and loses its levels and whereabouts. It can't be found, used or
moved, but memories, traces and occurrences can still name it. The activity that used it up is Completed first.

## 9. Learning

`DimensionDefinition` (Comforting, Nourishing, Safe, Fun): `learnsFrom` a state, `goodWhen` it Rises or Falls, `fullOutcome`
(the change that counts as 1), `credits` (roles, Action, or `Partner`), `evidenceForHalf` K (above 0), `fadesHalfLifeDays`,
`kindShare` g, `lastingShare` with `imprintsDuring` a window, `watchingShare`, and optionally a `delay` part: `from` a signal,
`hours`, `uneventful` (Evidence). New evidence is multiplied by the dimension's `scaledBy`, what is watched also by `watchingScaledBy`, and
`hours` by the delay's `scaledBy`, all read from the learner at the start of the step. So how quickly someone learns can be inherited, grow and
tire. What it learned can't be inherited.

`Impression` (record, identified by cue + dimension + how + asPartner): a Cue, `how` it was learned (Lived or Watched), whether the cue was its
partner then, and four Evidence numbers: good and bad, each fading or lasting; `lastSecond`. Impressions of `Someone` are never dropped. A **Cue** is a Creature, Caretaker, Thing or Place, or a species, thing kind, place kind, action or
happening.

- **Expectation** of one cue: e = (good - bad) / (good + bad + K), over all its impressions of that cue and dimension together. Confidence
  c = E / (E + K), E all its evidence. `firsthand` takes only the one that was Lived as partner, and nothing of the kind.
- **Of an individual:** e(individual) + (1 - c(individual)) g e(its kind). So a kind never counts as much as the real one. A
  caretaker has no kind.
- **Partner** is the other of Doer and Other, as seen by the learner. A bystander has none. **A creature never credits itself**: a cue
  that is the learner is left out before anything is shared, in whatever role, and so is its kind on its account. When it learns by
  watching, that goes for the watcher too.
- **Evidence.** For each push noted by Physiology, y = what it did / fullOutcome, signed so good is positive. |y| is divided
  equally among the cues `credits` names that took part, and added to good or bad. Each individual's share is also added to its
  kind in full. Drift isn't credited to anything.
- **No proving itself.** A push that used an expectation anywhere (its tests, its factors, or its exposure's level) teaches
  nothing to that dimension, or to any other that learns from the same state. So content needs a plain push too.
- **Delayed.** With `delay`, credit goes instead to the traces of that signal from the last `hours`, weighted by
  exposure x 2^(-age / the delay's half-life), divided by the sum. No trace, no credit.
- **`Trace`** (record, identified by dimension, source and signal): one per meal, however many steps it took. Holds its cues,
  level x seconds so far, first and last second, and whether a bad outcome was credited to it. Its deadline is last second +
  hours, and makes a boundary. An unmarked trace then gives `uneventful` good evidence, once, and is removed.
- **Lasting.** Of new evidence, lastingShare x plasticity of `imprintsDuring` never fades. The rest halves every
  fadesHalfLifeDays, worked out from `lastSecond` when read. New evidence can always outweigh old.
- **Watching.** A creature that notices another's exposure learns the same cues from what the push did to that other, times
  watchingShare, if the state is `visible` and the other's level moved that way overall in the step.
- **Noticing:** in the same place, and not dulled by its own activity (`dullsNoticing` scales evidence). Signals still act on a
  sleeping body.
- **`Experience`** (record): one action or happening as the creature lived or watched it, with what each push did in all, kept apart by
  influence. It goes into each list that has a reason for it: the first of its event, those with a partner, and everything lately. Each list
  has its own number in the world's rules, and drops the oldest. Nothing reads them yet but the diary.
- `Sighting` (record): where each thing was last noticed, so a pet can look for it, and be wrong.

Beliefs, tastes, attachments and relationships are all impressions. A trait such as trustfulness is a general lean, not a
relationship. Rules read expectations through Tests and Factors, so a loved blanket can calm more than an identical one.

## 10. Choosing

`DriveDefinition`: `scaledBy` factors that make its arousal a (0 to 1), and the dimension it `seeks`. Traits and genes belong here:
they decide what a creature cares about.

An action's `appeal` is a list of Factor + `weight`: reflexes and what newborns need, before anything is learned. Its `hopes` are
parts saying how it can meet a need: `seeks` a dimension, `from` roles. Asking for comfort hopes for Comforting from Thing
and Other. Nothing says which thing.

Score of an action with particular participants, all within reach or remembered:

  appeal + sum over drives with a matching hope: a x together(v)
  - caution x the worst bad expectation, of any dimension, among its participants
  + curiosity x (1 - its best confidence)  - boredom x its weariness of the action
  - effort + noise x G

v are the good expectations of the roles in `from` and of the action itself; together(v) = 1 - product of (1 - v), so two comforts beat
one but never add past 1. Bad expectations are not multiplied by the drive, so hunger never makes a pet refuse food harder. G is a draw
keyed by the candidate (-ln(-ln u)), which makes it a weighted choice, not always the best. These four are parts of a `TemperDefinition`
named by the species, each a `weight` and `scaledBy` factors, so traits set them. Weariness of an action goes from w to w + (1 - w) x
`boredomStep` each time it ends, and halves every `boredomHalfLifeHours`. An unlearned action still happens, from appeal and curiosity.
An action already under way is only reconsidered when something noticed begins or `endsWhen` passes.

Checked with a throwaway script: comforted ten early nights in blanket 1, at day 97 and frightened, a pet picks "bring
blanket 1" 63%, "bring blanket 2" 17%, "go to caretaker" 11%. Content must gate asking on some expectation of the thing.

## 11. Homes

A `HomeKindDefinition` has the places it `opensWith`, a first `policy`, and `mostInWorld`. A place belongs to one home for good. A resident's home is
that of the place it is in, so a move to a place of another home moves both at once. A creature goes only between places of its own home by
itself, and through its passages if it has any (section 8). Guests aren't residents. A home opens with no passages: the player joins its places.

- **Coming to live there.** Founding, MoveCreature from another home, and reserving a place for a child each ask the policy's `admitWhen`, with
  the readings as they would be afterwards. Inputs of one second are settled in their order, each seeing what the one before did. So of two
  that want the last place the earlier gets it, and in a replay the same one.
- Never asked about: residents, a child whose place is reserved, and anyone at all when the policy changes.
- How large a family gets is only ever said in data. A **direction** is a folder of `ontology/samples/directions` laid over the samples: what it
  declares takes the place of a sample of that name. `hard-limit` gives the policy a limit. `crowding` lets a reading of heads for each room
  push stress. `climates` has homes with other places. `mix` has all three.
- **Conflict** is content: stress makes quarreling appealing, a blow pushes the other's injury, and that can set in as wounds. The player can part
  them, move one, add a room, or tend. It never writes a death by itself, and an egg or a guest can't be hit.

## 12. Friends

**A visit.** Each phone runs only its own pet. `Meet` opens a visit under a `visitKey` made of a part from each phone, and brings the friend's
`Introduction`: its key, looks, portraits it cares to show, and lineage as far back as is known. Whoever has no Outsider with that key yet gets
one.

- While it lasts, our pet decides as always, and may want something with the guest. That isn't settled here. The app asks the other phone, and
  what both agree happened gets to each world as a `VisitEvent`, numbered in order. The next one is applied once the one before is over.
- Receiving puts it in `Visits.playing`, from now on for as long as it lasted. Surrounding gives our pet what the action emits to its role, by our
  rules. Resolving ends it with the outcome that was agreed, and Learning credits the guest as its partner.
- An event is sent on once the other phone has it. The last may be known to one phone only. That does no harm, because nothing is owed for it.
- `VisitEnds` closes it, whether they parted or lost each other.

**Kinship.** From each of the two go back `notWithin` generations, itself being generation 0. If the two sets share a key or a genetic origin,
they are kin. If a parent or an origin in there is unknown, or was told in two ways that contradict each other, that isn't known, and counts
like kin.

**A pairing**, step by step. Each is saved before anything is sent, and each message can come late, twice or never:

| # | In each home | Then it has |
| --- | --- | --- |
| 1 | The player's `Consent` comes. Everything `PairingDefinition` asks of our own pet is looked at: play in this visit, `liking`, `alsoWhen`. The policy is asked for a place. If any says no, a `Refusal` goes out, with no reason | A `Reservation`, and our `Offer`: the parent's whole genome and our half of the chance |
| 2 | The other's `Offer` is here too. Kinship is looked at, and whether every genome can be read. If not, a `Refusal` | The whole `Pairing`, worked out from the two offers alone, and our `Proposal` approving it |
| 3 | The other's `Proposal` comes, and approves the very same | The `Pairing`, final and for good. Offers and proposals go |
| 4 | `ClaimEgg` names our child | A `Delivery`, for good. The reservation goes, and the egg begins |

- Both work out the same: the side whose parent's key sorts first is `firstSide`, its home gets child 1, and all chance is a pure function of both
  halves joined in that order, the genetic origin, and what is being drawn (section 7). Siblings have one genetic origin each, twins share one.
  Each child has the species of one parent, drawn the same way.
- **The last message can always get lost.** Whoever has both proposals is final and can claim, though the other phone is never seen again.
  Whoever has only its own can't know whether the other is final, so it keeps the proposal and the place, and asks again whenever the phones
  meet. The final side answers from its record. The wait ends with that, with a Refusal, or when the player withdraws. After withdrawing, a late
  yes does nothing here, and the other home keeps its child.
- A Refusal is sent only by a home that hasn't approved, and drops its own offer. If its player consents again, that is with a new half of the
  chance, so the pairing comes out differently and no old yes matches it. So nobody frees a place for an egg that was agreed on.
- A restored copy has only what was saved by then. If two copies live on and both claim one child, that is one key in two histories.
- What a phone doesn't know is kept in `Unknown` and handed on. If a block holding any would have to be drawn for a body to grow, a genome can't be
  read safely.
- With one home there is one offer from each parent and one approval, at once, without a visit. Only rules Game 8 and Game 9 stand against that.
- We check form and limits. A changed app can still lie about its own pet.

## 13. Illness and death

`IllnessDefinition`: `setsInWhen` and `clearsWhen` tests, `emits`, `warningSign`s, `relievedBy` actions, `sparedFrom` actions, and if fatal
`fatalAfterHours` and `rescueHours` (at least 24). Record `Ailment`: own id, illness, onset, `playerSaw`, ended. An illness that
comes back is a new ailment.

- `playerSaw` comes from the WarningSeen input, which names the ailment: the player had the warning on screen in the app, or
  acted on it from a widget or notification. A notification merely sent doesn't count, because iOS can't tell us it was seen.
  Only the first counts.
- An ailment can kill from max(onset + fatalAfterHours, playerSaw + rescueHours). Without `playerSaw` it never can: the
  creature stays critically ill, and goes on aging and living in the world.
- At a boundary, recovery and any help that starts there come before death. While a relieving activity is under way the
  creature can't die of that ailment; when it ends, that is looked at again.
- From `playerSaw` until it clears, nobody can start what the illness is `sparedFrom` on the creature, and what is under way of that ends.
- Every fatal illness has a relief that is an emergency. So with ten pets in danger each has its own warning and its own time, and all ten can be
  helped in the same second.
- If several can kill, the earliest deadline wins, then the lowest id. `Death` is one write-once record: second, ailment, others
  then active.
- Dying writes only that and the portrait. What the creature was doing, or what was being done to it, is ended by Resolving at the next
  boundary, as Interrupted at the second of its death, so there is an occurrence of it like of any other.

## 14. New content and living pets

Saves are the truth; rules may change under them. Released definition names are retired, never renamed or reused. For a
creature that already lives, a new definition gives: a gene, a block or a channel, nothing, because it isn't in its genome; a state, its
starting level; a trait, its starting level, and if its window has closed, the level its genes alone would have grown over that window; a
direction, a chance in parts that haven't decided. Whoever has no level yet for something that applies to it gets it as
soon as the world goes on under the new rules: a creature from Starting, and a thing or place, whose kind now `startsWith` more, from
Wearing. Checking retired names, addresses of founders included, starts with the first release.

What a save or a friend holds that this version lacks is kept as `Unknown`: its name, the rules it was made under, and its content letter
for letter. It isn't read, changed, guessed at or counted as absent.

A `Portrait` keeps how a creature looked when a stage began, when it hatched and when it died: measures, joins, visible states and its age. That
can't be worked out later. An age means the same in every world, so a portrait can be shown to a friend.

## 15. Components

| Component | ownedBy | Holds | Written by |
| --- | --- | --- | --- |
| Origin | World | seed, worldKey, created at (seconds since 1970), rules version; write-once | the app, at creation |
| Branch | World | which copy of the world this is | the app, at creation and after a restore |
| Clock | World | last boundary, local offset, next id | the stepper, Receiving |
| PendingInputs | World | list of Input, untilEnded | the app, Receiving |
| Passages | World | list by the two places, keptForGood: kind, openness | Receiving, Resolving |
| HappeningsUnderWay | World | list: id, happening, place if any, starts, ends | Surrounding |
| AfterEffects | World | list: id, signal, level, receiver, action, participants, ends | Resolving |
| Occurrences | World | list, keepsHours: action or happening, participants, place, second, outcome | Resolving, Surrounding |
| Visits | World | list by visitKey, keptForGood: both pets, homes, common rules, events; and what the two are doing | Receiving, Resolving |
| Proposals | World | lists, untilEnded: offers by pairing and parent; approvals by pairing and home, each with the whole pairing | Receiving |
| Pairings | World | list by pairingKey, keptForGood: both sides, each child with its key, home, origin and genome; write-once | Receiving |
| HomeKind | Home | its kind; write-once | Receiving |
| HomePolicy | Home | the policy it follows, missing while that is its kind's | Receiving |
| PartOfHome | Place | its home; write-once | Receiving |
| Reservations | Home | list by child, untilEnded: pairing | Receiving |
| Deliveries | Home | list by child, keptForGood: second, creature; write-once | Receiving |
| Identity | Creature, Outsider, Home | key; write-once | Receiving |
| Pethood | Creature | whether it is a pet; write-once | Receiving |
| PetName | Creature | optional name | Receiving |
| Lineage | Creature, Outsider | genetic origin; founder, two parents, or missing when unknown; write-once | Receiving |
| LastSeen | Outsider | optional record: name, species, body and visible states when last met; and when that was | Receiving |
| Portraits | Creature, Outsider | list by occasion and stage, keptForGood: age, looks; write-once | Portraying, Dying, Receiving (guests) |
| CreatureKind, ThingKind, PlaceKind | each | its kind; write-once | Receiving; Resolving (things made) |
| Beginning | Creature | second; write-once | Receiving |
| Hatching | Creature | second, missing while it is an egg; write-once | Starting (founders), Hatching |
| Genome | Creature | two sets of blocks; write-once | Starting |
| StateLevels | Creature, Thing, Place | table by state | Receiving and Resolving (things, places), Starting, Physiology, Wearing, Hatching |
| TraitLevels | Creature | table | Starting, Development |
| Body | Creature | list of parts by block, address and side, keptForGood: where it is, measures, evidence | Starting, Development |
| CommittedTraits | Creature | table; write-once | Committing |
| CommittedBody | Creature | lists by part: measures, directions, joins; write-once | Committing |
| Whereabouts | Creature, Caretaker, Thing | one of in, inside, held | Receiving, Resolving |
| Gone | Thing | second; write-once | Wearing; Receiving (RemoveThing) |
| CurrentIntent | Creature, Caretaker | optional Intent | Receiving, Deciding, Resolving |
| CurrentActivity | Creature, Caretaker | optional Activity: id, action, participants, started, ends | Resolving |
| Emergencies | Caretaker | list of Activity, untilEnded | Receiving, Resolving |
| Exposures | Creature, Thing, Place | list of Exposure, replacedEachStep | Surrounding |
| PushEffects | Creature | list: state, exposure if any, influence, amount, dimensions used; replacedEachStep | Physiology |
| Impressions | Creature | list, keepsAtMost, never forgetting Someone | Learning |
| Experiences | Creature | three lists: first of each event and shared, keepsAtMost; late, keepsHours | Learning |
| Traces | Creature | list, untilEnded | Learning |
| Sightings | Creature | list by thing, keepsAtMost | Learning, Resolving |
| Weariness | Creature | table by action: level, last second | Learning |
| Ailments | Creature | list, untilEnded | Sickening, Receiving |
| Death | Creature | optional record; write-once | Dying |

A write-once component with several writers (Gone, Hatching, Portraits, ThingKind) is allowed only when the schema says why (`writersBecause`).

## 16. What the build checks

- Input: exact JSON types, finite numbers, no nulls, empty lists or nested contexts, ids compared after expansion.
- Structure: every class and field explained; shape agrees with schema; units; roles only where they exist; every component has a
  writer whose scope owns it; write-once has one; source paths unique. Whatever holds records says how they are stored, and an entity of its
  own has an owner, an identity, and is in no other record.
- Samples: everything is checked with `ontology/samples`, again without, and with each direction. Nothing outside names anything in it.
- The game's rules: one that is taken out of `rules.ttl` is lifted. What held it lets everything pass, and the build reports it.
- Homes and friends: a policy asks only what a home has, lets somebody in, and counts what is promised; what is for a guest involves the two alone and
  brings on nothing that kills; a pairing can come about; every fatal illness has an emergency that helps, and names whatever makes it worse.
- Surroundings: nothing reads a signal that places get only later in the same moment; what goes Next has a kind of passage that something
  opens; in a story a passage joins two places of one home, once.
- Stories of friends: kinship by key; visits and events in order; every pairing the same in both homes, with sides in order, one child for each home
  and nothing its parents don't carry; nothing claimed that wasn't agreed on, and no pairing that some home never approved.
- Inheritance: addresses unique in a block and the same thing in every species; sprouts attached to something, without circles; founders
  within their limits and on regions that take parts; one window for all directions.
- Life: Character never locks, and something can push it each way after its window; nature and nurture for body traits, channels and
  directions; eggs can hatch with only what reaches an egg; no unreachable action, circumstance, reading or signal; every relief
  directly pushes, or through states only, a state its illness tests, the right way; reinforcing loops, counting `scaledBy` and curve
  signs correctly, are declared.
- What is `beyondFounders`: no part gives more than 1, a founder has the sprouts of its species, and each generation adds at most
  additionsPerPassing to a block. So the most a body can come to is known for every generation, whatever its levels and its care. Only
  what is out of reach is proven by that. ATLAS.md says which generation is the first with room.
- It says "possible", never "balanced". Balance is for simulating many lives later.
- `ontology/samples/stories/*.jsonld`: each story as starting facts, timed inputs, expected and forbidden results at checkpoints,
  validated against the runtime classes. They become the simulation's acceptance tests.

## 17. Left out for now, and addable without changing the above

Nutrition detail, sleep stages, pathogen strains, weather beyond happenings, pathfinding, diary episodes,
practiced skill, species-specific traits, affordance-level generalizing.
