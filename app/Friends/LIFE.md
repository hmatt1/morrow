# What a life gets from a visit

For whoever builds visits into the two simulations (`simulation` in Python, `app/Life` in Swift): which inputs there are, in which order, what is in them, and what each writes. Sections are those of
[docs/SIMULATION.md](../../docs/SIMULATION.md), names are those of the ontology. Where this and the page differ, the page is right.

| | |
| --- | --- |
| [`tools/life.py`](tools/life.py) | **All of this as Python that runs**, one method for each input. To be read beside this page, and to be taken over |
| `Tests/MorrowFriendsTests/Golden/life.json` | **The examples**: three histories, and after every input all that has changed. At the end is what they hold |
| `Tests/MorrowFriendsTests/LifeTests.swift` | Plays the same three with the real `Home`. Python and Swift were written apart, and keep the same |

It falls into two parts, and the first is of use without the second:

- **A. The egg:** two inputs. After that an egg of a friend's pet is a creature here.
- **B. Being there:** five more. After that our pet has lived through the visit, knows its guest again and misses it.

## Who does what

- **`Home`** (MorrowFriends) goes on speaking with the other phone, and holds the whole table of section 12. It lies in the same save as the world, and begins with the world's own `worldKey` and `secret`. The secret is a text there, and the key of the seal is that text in UTF-8:
  `Home(worldKey: origin.worldKey, secret: Array(origin.secret.utf8), run: branch.run)`. `Visitor.home` does that, and nobody else draws a key or a secret: else seals would belong to somebody who doesn't exist.
- **The world** gets what has come of that as inputs, and nothing else. It never speaks with anybody, and asks `Home` for nothing. So its life can be replayed from its inputs alone.
- **Saved once, then told.** What `Hosting` asks with `.save` is one save of both, `Home` (in `Dealings`) and the world with its new inputs: `Keeper.tell(all:friends:)` changes both in one step, and every save has both. Only after that the next `.say` goes out (section 6).
- **Not twice, whoever asks.** Each input is known by its own key and does nothing the second time. So after a crash all of them can be given again.

## A. The egg

| | Input | When the app gives it | What is in it | From `MorrowFriends` |
| --- | --- | --- | --- | --- |
| 1 | `ApprovalArrives` | `Hosting.eggs` has one more | `approves` the whole `Pairing`, `seal` the other home's, `returnsSeal` **our own** | `home.approval(of: childKey)` gives all three |
| 2 | `ClaimEgg` | In the same second, `sequence` one higher. And again when there is room, if there was none | `claimsChild` the `childKey`, `location` `{"inPlace": ...}` | `Offspring.childKey` |

**`ApprovalArrives`.** With our own seal this is the row "to anything else, and it brings our own seal back" of the table: noted as Final, whatever the world knew before. That is all a world needs of the table.

| If | Then |
| --- | --- |
| The pairing isn't here, and `returnsSeal` is the HMAC of it with our `secret` | `Pairings`: gets it, whole and for good. `Settled`: `{offerKey: ours, became: Final, second: now, seal: theirs}` |
| It is here, and the same letter for letter | `Settled`, if there is no Final yet. Otherwise nothing |
| It is here under that key, and differs | nothing |
| Anything else | nothing. (A `Home` also says no to the other phone, if it holds together. A world has nobody to say it to) |

**`ClaimEgg`** does something when all of this holds, and otherwise nothing, and nobody hears why:
the child is in a pairing we have, `forHome` is **our side's** `homeKey`; our offer is Final and not Withdrawn; it isn't in `Deliveries`; the policy of that home lets it in, unless a place is kept for it in `Reservations`. Then it writes this. The egg gets its id first, as its home is asked with it in there. After it come the Outsiders, by key:

| Writes | Of | What |
| --- | --- | --- |
| `Identity` | the new `Creature` | `childKey`. Not a key of our own with a serial |
| `Identity`, `Lineage` | a new `Outsider` for each of the `lineages` of **both** sides whom nobody here has, and for each parent named there | The key, and what is told of it. Whoever is here already learns: see `Meet` |
| `Lineage` | the egg | `firstParent`, `secondParent`: whoever has those keys here, a Creature or an Outsider. First is the parent of `firstSide`, whosever that is. `geneticOrigin` as in the pairing |
| `CreatureKind`, `Pethood`, `Beginning`, `Whereabouts` | | The `species` of the child, which can be that of either parent. True. This second less the `foundAtDay` of its species: it has lain there already, like an egg in the grass. The `location` |
| `Deliveries` | the home | `{childKey, child, claimedSecond}` |
| `Reservations` | the home | Ours goes |

**Starting**, at the same boundary, gives it its `Genome`: `firstSet` and `secondSet` of the child in the pairing, **as they are, and nothing is drawn**. From there on all is as for a founder's egg. `Hatching` stays missing, so it is
an egg, and waits for its days and for hands. A delivery and its egg are in one save, or neither is.

- A home that was full: the app gives `ClaimEgg` again after somebody has moved out. The egg never gets lost by that, and never goes off. Its day counts from when it begins.
- Until `Consent` is an input too, the world doesn't know of the place that `Home` keeps. Then somebody else can take it, and the egg waits. No promise of section 12 is broken by that.

## B. Being there

In the order in which they come on an ordinary visit. Any other order is allowed, and comes to the same.

| | Input | When the app gives it | `MorrowFriends` has it as |
| --- | --- | --- | --- |
| 0 | (the app starts) | Before anything else: a new `run` in `Branch`, and every visit without an `endedSecond` ends now | `home.goOn(run:at:)` |
| 1 | `Meet` | The friend has said who comes. Once for each visit | `Meet(ours:theirs:ourRun:)` |
| 2 | `BondTold` | Right after that, for every two who ever were partners. Rarely any | `Said.bond` |
| 3 | `ThingBrought` | Somebody has shared a toy | `Said.thing` |
| 4 | `VisitEvent` | The two have done something and **it is over** on both phones, or one of them didn't want to | `Said.event` |
| 5 | `VisitEnds` | They have parted, or lost each other for more than two minutes | `Hosting.part` is `.over`, `home.end` |
| | A, if there is an egg | At any time between 1 and 5, or at the `Meet` of a later visit | `Hosting.eggs` |

All of them come from another phone, so their `second` is the one at which they get here.

In the app: `Hosting.takeTells()` has 1 to 5 in their order. `LivingAmongFriends` in `app/Life/InGame` writes each as it stands below, with two things left to life, because only life knows them: `ourPet` is the **key** of ours and not its id,
and `ourThing` is only the **kind** of what we share. `Household.tell` puts in the ids, and where it happens.

### 1. `Meet`

| Field | |
| --- | --- |
| `visitKey` | The same on both phones |
| `ourRun` | If it isn't the one in `Branch`, **the whole input does nothing** |
| `ourPet`, `ourSide` | Who of ours, and whether it is the `First` or the `Second` in everything both agree on |
| `happensIn` | The place our pet is in. The app says it, no phone tells it |
| `theirWorldKey`, `theirBranch`, `theirHomeKey`, `commonRules` | As they say |
| `introduces` | `key`, `looks` (an `Appearance`), `lineages` (the guest itself among them), `showsPortraits` |

| Writes | What |
| --- | --- |
| `Outsider` with `Identity`, `Lineage` | One for each key in `lineages` that nobody here has |
| `Lineage` of who is here already | What was missing is filled in. What was learned first stays. Other parents, or another origin than the known one: `disputed`, for good |
| `LastSeen` of the guest | `looks`, and now. All of it anew, so a new name counts |
| `Portraits` of the guest | Each that isn't there yet, by occasion and stage |
| `Passing` of the guest | Taken back: whoever comes lives. Was it there, and is one of ours its partner that has found somebody else by now, then that old bond is over: the next `bondTurns`, now (section 9) |
| `Visits.visits` | The visit, with the next `serial` of the world, `startSecond` now, `ourHomeKey` the home of our pet, `eventsPlayed` 0 |

Then whatever waited for this visit is taken in, in the order in which it came.

### 2. `BondTold`

`bondOf` lives there, `bondWith` lives here. Two things that have nothing to do with each other:

- **`hasDied`:** `Passing` gets `heardSecond` and `localDay`, if there is none yet. Not when `bondOf` has come here on this visit or on one with a higher `serial`: then it is an old word.
- **`bondTurns`:** nothing, unless it is higher than in our pet's `Relation`. If it is, that number is written, and:

| The new number | A bond lasts here | None does |
| --- | --- | --- |
| odd | It goes on as it is | One begins now. `togetherSecond` and `apartSecond` are now, too |
| even | It ends now | Only the number |

If that makes one partner more than `partnersAtOnce`, or the two are known to be close relatives (not knowing is no reason), it ends at once with the next number, and the other home has to hear that. `Home` does both. Whoever nobody here has heard of becomes
an Outsider with a key and nothing else, and a `Relation` in which every second is now. If `bondWith` isn't here, nothing happens.

### 3. `ThingBrought`

`bringsAlong` has a `thingNumber`, and the same number again does nothing. Into `thingsBrought` of the visit goes what it is and what we take it for (`takenFor`):

- **Ours:** `ourThing`, which the app says beside it. It stays where it is.
- **Theirs:** a new `ThingAbroad` with its `ThingKind`. It is a cue, and no Thing: in no place, and no system runs for it.

### 4. `VisitEvent`

`shares` is the same on both phones, and `seenLevels` beside it is how the guest looked to this one (`Hosting.shows.levels`). Receiving only takes it down: into the visit's `events`, each `eventNumber` once, and `seenLevels` into `LastSeen`,
level by level. Also when the visit is over.

**Resolving plays it.** At every boundary, after Receiving, and as long as `Visits.playing` is empty:

1. Of the visits in the order of their `serial`, the first whose event number `eventsPlayed + 1` is here, and its thing, if it names one. Everything else waits.
2. `eventsPlayed` goes up by one, as it begins.
3. Sides become ids. `doneBy` is `ourSide`: our pet is the Doer, and the guest its Other. Otherwise the other way round. `withThing` becomes `takenFor`. `howWell` is that of **our** side in `howTheyDid`, or missing.
4. Declined, Failed, or 0 seconds long: an `Occurrence` right away, without a `startSecond`. Go on with 1, in this very boundary.
5. Otherwise `playing` is an `Activity` with its `visitKey` and `eventNumber`, from now until now + `lastedSeconds`, which makes a boundary. At that one it ends **with the outcome that was agreed**, and the next begins in the same second.

It was over on the screen already, so a life feels it a little later than one has seen it. That is meant: nobody has to take anything back.

| System | While it is played | As it is over |
| --- | --- | --- |
| Surrounding | Our pet gets what the action emits **to its role**, and our own thing what it emits to `Thing`. Nobody else gets anything, and the guest gets its own at home | |
| Resolving | | `Occurrences`. Completed with `didBetter`: `standings`, and for our pet an `AfterEffect` by `Best` or `Rest` |
| Learning | The guest is the Partner. Everything else is as at home: impressions, experiences, traces | `Relations`, if it had `bondTurns` and was Completed: that number, by the table in 2 |
| Learning | `Relations`: with company in it, they are together (below) | |
| Learning | `Sightings`: a guest under way is seen in `happensIn`. After the goodbye it stays there | |
| Wearing | Our thing, by what it gets | |

**Together.** As at home (section 9): at the end of each step in which our pet got a signal that `makesUpForHours`, `togetherSecond` is now and `apartSecond` is min(now, `apartSecond` + level x minutes x hours). The first time `metSecond` is that second, too.

**What has to be different from an action at home.** An Outsider is in no place, has no states, no genome and no `CurrentActivity`. So:

- Where somebody's place is asked for, it is that of our pet.
- A quantity of the guest is read from `LastSeen`, and only visible states and traits. What it didn't show is 0 in a factor and fails a test.
- Its kind is the `species` in `LastSeen`. Without one nothing is expected of its kind.
- Nothing is asked again that both phones have asked: no `onlyWhen`, no `declinedWhen`, no chance, no duration drawn.

### 5. `VisitEnds`

`endsVisit`: if the visit has no `endedSecond`, it is now. If it hasn't begun here, this waits like anything else that is told of it. Nothing else. What was agreed on and hasn't been played yet is played all the same.

## What the page left open

**Decided, as it is proposed here.** The text for the page is in [FINDINGS.md](FINDINGS.md), part C.

| | Question | What holds |
| --- | --- | --- |
| L1 | What becomes of what our pet is doing as an event begins? | It ends as if an action with `occupiesOther` began, and our pet decides nothing while `playing` is there but whether it comes when it is called. For the seconds it lasts |
| L2 | Our pet has died or is in an emergency when it is its turn | Dead: the event counts as played, and comes to an `Occurrence` that is Interrupted. In an emergency: both go on |
| L3 | Does somebody else who lives here see it? | No. What is emitted to Bystanders or a Place stays away, or a guest would leave traces that the page doesn't speak of |
| L4 | `bondsKeptDays`: over after exactly so many days, or after more? | After exactly so many, as `learning.py` has it. `Home` and `test_partners.py` do the same by now. Not once one of the two is known to have died: that ended the bond, and nobody writes it (section 9) |
| L5 | Does `Home` go on keeping bonds, once `Relations` does? | Yes, until `Home.says` can read them from the world. They come from the same inputs. But it has to be told of time together: `home.together(...)` with both seconds after each step with company, or its bonds end too early |

## What the examples hold

`life.json` is `{"cases": [...]}`, each with `tells`, `world` and `steps`. A step has a `second`, `why`, a `payload` as above, and `then`: **every component that is different from before, whole.** What isn't in `then` hasn't changed.

- `hasRoom: false` is a home that lets nobody in. `goesOnInRun` is the app that starts again. `says` is what `Home` tells the other phone; a world leaves it out. A step without a `payload` only looks.
- Everybody is named by key. In a world the same field holds an id.
- `waiting` is how many inputs wait for their visit. `playing.receives` is what Surrounding gives in each step.
- In the first case, `"approves": "agreed"` stands for the pairing under `pairings`. `secret` is hexadecimal.
- Serials count from 1 by themselves. In a world they come from its one counter, and only their order matters.

| Case | What it is for |
| --- | --- |
| 1. An egg | A yes without our seal, a damaged one, the right one, twice; the other home's child, no room, room, claimed twice |
| 2. Two play | An event before its visit, a visit for another run, a ball that comes too late, an event out of its order, one that nobody wanted, a goodbye in the middle, a race, a ball of theirs, a new name, a skill of the guest, a month without each other that is made up for in part, an app that ends |
| 3. A promise | A bond, one too many, a bond that had ended, a death, somebody who comes alive after that, and an old word |

**Some numbers from them,** to begin with:

- Case 1. Our world is `w0`, its secret the bytes 00 to 1f. Our seal of that pairing is `45383704d3a6314731be5ad1c70a42b344dddfca7ae847b3876a07b58d100bfb`. The egg at second 480 is `w0/1/2/1-1-0+w1/1/2/1-1-1/child/1`, and `Gene_Webbing` in its
  `firstSet` is 0.3937627073579274.
- Case 2, a romp of 600 seconds from 2592060: our pet gets Company 0.5, Exertion 0.4 and Frolic 0.6 (nobody played, so `howWellOr` counts) until 2592660.
- A chase in which our player did 0.8: Frolic 0.8, and our ball gets RoughPlay 1. With a ball of theirs no thing gets anything.
- A race, with 0.45 for the First and 0.52 for the Second: **the First did better**, by luck. Ranks 1 and 2, and Winning 1.0 for 120 seconds.
- The guest, who shows `Trait_Tumbling` 0.9, goes over: our pet gets TumblingSeen 0.9 and Frolic 0.54. Our pet itself does it: Tumbling 1.0 and Exertion 0.4.
- Case 3, a promise from 2592060 to 2592180: the bond begins at 2592180, and `togetherSecond` is 2592240, the end of the step in which Learning writes it.
- Company of 0.5 makes up for 24 hours in each minute. After thirty days a romp of three minutes, from 5184180, moves `apartSecond` by three days: from 2593155 to 2852355. `togetherSecond` is 5184360.

**As a second test, without any file:** the same action at home, with somebody of the same kind who shows the same. Our pet has to receive the same, and keep the same `Relation`. That was tried with `simulation` for a romp, a chase and a promise:
the signals are the ones in `life.json`, number for number.

The levels come from the samples, and the samples change. Then `uv run python app/Friends/tools/golden.py` writes the file anew, and `--check` says whether that is due. So test against the file, and not against the numbers on this page.
