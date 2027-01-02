# What has changed since the first simulation (69c29e3)

Newest first. Each entry says what changes in the rules (`docs/SIMULATION.md` is the specification, and has all of it), in the data (read from the
ontology, so nothing to do but read it) and in the code. Where nothing is said of code, none changed. The golden lives are for the newest entry.

## 22. A call gets through what it still lives through of a visit (January 2)

Needs 15, and nothing of 20 and 21. Section 12 has it under "A call gets through".

**Deciding**

- `occupied_by` can leave out the visit (`at_home`; Swift has that as `atHome`). Whoever is held by somebody at home decides nothing, as before.
- **New, right after that** (`choosing.thinks_now`): while something is `playing` with it, it thinks only if the latest sign it noticed was given to it alone and some action `answers` that sign (`is_called`), and if it has neither
  an activity nor an intent, or `is_asked_now`. So after it has only turned its head it may still come, as at home.
- It then chooses among everything, with the same draws. If what it comes to has no `answers`, nothing is written (`choosing.deciding`).

**Resolving**

- `next_to_play` passes over a visit while its pet lives and has an intent or an activity whose action has `answers` (`is_answering`). The event begins at the first boundary at which that isn't so. Before, it cut off whoever was coming.

**Learning**

- `doing` is the pet's own activity if there is one, and else what is `playing` with it as the Doer. Before it was the other way round, and there never were both.

**Swift also:** `Household.activity` shows nothing of a pet while something is `playing`. It has to ask `occupied(_:atHome: true)` there, so that one sees it come; then the line about `world.playing` isn't needed.
`Guesting.swift` needs nothing: who is on its way to a call wants nothing with its guest already. In `app/Friends/LIFE.md`, L1 should say "decides nothing but whether it comes when it is called".

**Golden lives:** the same, unless somebody is called, or on its way to a call, while there is something of a visit to live through.

## 21. When two begin a nest (January 2)

Needs 20, or else it takes long. Section 12 has it under "When a nest can begin". **No rule changes in Python.**

**Why there was none in forty minutes:** both pets of that test are two days old, and a nest asks for grown ones, which is from the fourteenth day after hatching (`LifeStage_Adult`).
They could have romped for a week.

**What it asks of each of the two:** grown; not near the end of its life; a game Completed in this visit; 0.2 of `Dimension_Fun` expected of the other, firsthand; no close relatives, as far as both homes know.
It asks for no mood, and room only as a player taps the nest. Whoever sleeps plays nothing, so there is none then.

**How likely that is** for two who are grown, awake and fresh, worked out by the formulas alone and with a rough guess of what else they could do, so rather too high than too low:

| | A nest in the first 5 min of a first visit | In the first 10 | On a later visit, of those still fond, within 4 min |
| --- | --- | --- | --- |
| Before, by the schema (a romp in this very visit) | 5 % | 23 % | 11 % |
| With 20 | 41 % | 96 % | 68 % |
| With 20 and 21 | 47 % | 97 % | 98 % |

Of two who saw each other for ten minutes about three in four are still fond two days later. The others begin anew, as on a first visit.

**Data:** `Pairing_Friends.play` is a romp, a chase or a race, and not a romp alone. How fond they have to be stays the same.

**Swift only** (`Guesting.swift`, `wouldHaveYoung`): `played` looks at the events of **this** visit alone, as the schema has always said of `play`, and not of any they ever had.
Else a nest would be there as the guest comes in.

**Tests in Swift:** in `FriendsTests.swift` let `twoWhoThinkForThemselves` and `whatComesOfAVisit` begin sixteen days later instead of two, so that both are grown. Then there should be a nest in
the first, and in most of the second where nobody sleeps, and nothing that lasted above 120 s. One pair of two days old should have none.

**Golden lives:** the same.

## 20. What two do on a visit is short (January 2)

Section 12 has it under "Short, and with rests".

**Data:** two new numbers in `WorldRules_Standard`: `longestOnVisitSeconds` 120 and `restsOnVisitSeconds` 20.

**Resolving, and what a pet would do on a visit**

- `lasts` (`acting.lasts`): as before, and then, if the doer or the Other is an Outsider, most = min(most, `longestOnVisitSeconds`) and least = min(least, most). At home nothing changes.

**Swift only.** Python has nobody who decides on a visit, so these are on the page and in `Guesting.swift`:

- `WorldRules` reads the two numbers. `Look.lasts` as above, with `world.isOutsider`. That gives `lasts` of `mind(of:with:)`; `longest` is min(`e.longest`, `longestOnVisitSeconds`).
- `wants` is nothing as long as `second` < `startSecond` of the visit + `secondsIn` + `lastedSeconds` + `restsOnVisitSeconds`, for any event of this visit with `lastedSeconds` above 0.
  `could` and `joins` don't change. The five seconds in `Hosting` (`quiet`) stay, and lie within these.

**Golden lives:** the same. What was agreed on a visit is lived for as long as it says, whoever agreed on it.

## 19. What one touches in the country (January 2)

**No rule has changed,** so there is nothing to do but read the data anew. Needs nothing of 15 to 18. Section 8 says it under "What one touches in the country".

**Data**

| Action of the player's | What happens | There is to notice | How sudden |
| --- | --- | --- | --- |
| `Action_TouchSounds` | a stone knocks, reeds rustle, water rings, ice sings | 0.7 | 0.4 |
| `Action_TouchFalls` | a cone, a leaf, sand, snow, a loose stone | 0.9 | 0.6 |
| `Action_TouchFlees` | somebody small flies up or runs off | 1 | 0.7 |

- Each has a Place and nobody as its Other, lasts up to three seconds, and is a sign for six. It reaches Bystanders: whoever is where the player stands.
- Answers: `Action_GoAndSee` (by curiosity), `Action_LookUp` (everybody a little, the wary more, and one that sleeps well in this place also more), `Action_Flinch` (by nerves). All but the last are less for one that is tired. Nobody asleep notices.
- `State_Wonder` is new: a touch takes a quarter to a third of it, and half of what is missing is back in half an hour. All that it does then goes by that.
- What `Action_LookUp` did for things laid down by hand is the same to the last bit.
- What can come to matter to it: that one of the three is a sign for something, when it was praised or played with right after answering it, by kind and by person; going to see, when that was fun; and the place that it sleeps in.

**For the app**

- Ask an `Act` with `participants` { `doer`: the player, `place`: the place the player stands in }, **at the moment one sees or hears the thing answer**, and not as the finger comes down. By what it does, and not by what it is. If it does several, by the last one in the table.
- **Many taps are one event:** ask for no other within ten seconds after the last tap on anything of the country. The picture answers every tap all the same.
- Not while the player holds, feeds or plays with somebody, because they would let go; and not for what is in the distance (sky, moon, clouds, the far shore).
- Nobody there, or nobody awake: asking does no harm.
- Two answers need a pose: see right below.

**Poses and words** for the six that are new in 15 to 19. Nothing of it is written while one plays (app/WORDS.md, 1). The words are for VoiceOver, after its name, and belong into `doing` in `app/Core/words.json`.

| Action | What one sees | What is said after its name |
| --- | --- | --- |
| `Action_GoAlong` | It sets off a step behind them and beside them, trotting, its head turned to them; at their place it stops and looks up at them once. | comes along with you |
| `Action_ComeAlong` | It gets up, shakes itself once and walks off at their side. As they arrive it stands close to them, low, ears up and turning, and smells at the ground to the left and to the right. | has come along, all this way |
| `Action_LeanIn` | The spot that was tapped comes toward the finger and stays there; its eyes go half shut. What the body does for somebody trusting now. | leans into your finger |
| `Action_ShyAway` | That spot goes back from the finger, the rest of it after that, half a step; one glance at the hand, then away. What the body does for somebody wary now. | draws back from your finger |
| `Action_GoAndSee` | It trots to where that was, stops a body length before it, neck long, sniffs, and looks up to where it went. | goes to see what that was |
| `Action_Flinch` | All of it jerks up at once, a hand high, ears and tail up, eyes wide; then it stands quite still and looks there. | starts, and listens |

- To lean in and to shrink back the body can do already, as it answers a tap by itself. As long as life hasn't answered it does that as now, by how much it trusts. As soon as life begins one of the two, that one counts, also if the body had begun the other: then it turns round in the middle of it, as anybody does.
- To start is over in under a second. The rest of its one to three seconds it stands still.
- To go and see goes to where the finger was. Life doesn't know that place, only the picture does.

**The diary** (only for whoever tells it): two lines each in `texts.json`. What the player touched is never told.

**Golden lives:** the same, but that everybody has a `State_Wonder`.

## 18. Less to remember, and a line that is kept (January 2)

Needs nothing of 15 to 17. **No life changes,** only what is saved of it.

**Receiving**

- Whoever is told of in a friend's history keeps everything else that is in its `Lineage`, so a founder keeps its `ofLine`. (`friends.learn`; A2 of app/Life/FINDINGS.md, and Swift does it already)

**Learning**

- At the end of `remember`, right before `Experiences` is written: from `lateExperiences`, and only from there, goes every one that is Watched, isn't going on in this step (`going_on`), and whose Doer has no `Trace` with that serial as `source`, by the `Traces` as they were when the step began.
  Whoever has no `Traces`, as a caretaker, has none. What is among the first ones of its event stays there, and if the same one (by its serial) is noticed again it goes on, and is among `lateExperiences` again: one serial is never two records. (`learning.remember`)
- Why no life changes: watched experiences are only ever asked for in `was_there`, and only for a trace that there is.
- Eight in one cottage kept 16 of 19 MB of these after a week.

**Golden lives:** the same lives. `Experiences` is smaller wherever two live together, and `ofLine` is there in those with a friend's egg.

## 17. To another country together (January 2)

Needs 15. Section 11 has it under "To another country together", and section 6 under "Deciding again".

**Deciding**

- **Thinking again,** for each caretaker by id, in place of what 15 says of it. `here` is its own place, `there` theirs, and "was here" means that its `Sighting` of them has `lastSecond` now and `seenIn` here. It thinks again if one of these is so (`choosing.something_began`):
  - there is here, it has a `Sighting` of them, they weren't here, and it isn't the case that what it is doing began at this second. (Somebody it last saw somewhere else is here.)
  - they were here, and there is a place of another home.
  - they were here and there is another place, or `Presence` is now; and a way leads from here to there. (As before.)
- An action with `leavesHome` has as its Other whoever is in a place of another home, and nobody else. It takes the World's `travelSeconds`, and the doer's own way of going makes no difference.

**Resolving**

- Starting, with `leavesHome`: Failed unless doer and Other are in places of two homes, and unless the other home's policy would pass with the doer already in that place. All else as for any action that moves DoerToOther. (`acting.obstacle`, `would_be_let_in`)
- It reads `HomeKind` and `HomePolicy` now.

**Data:** `Action_ComeAlong`, `Signal_Strangeness` for half an hour after it, as much as the place is new, one influence of that on stress, and a pull each for leaning on somebody and for sniffing at things. The action needs a pose (walking off beside somebody) and words.

**For the app.** To go: `EstablishHome` if that country isn't there yet, and a second later `ComeHere` with a place of it. Who comes along has an intent with `Action_ComeAlong` at that same second, so the app knows at once who walks beside one, and about 20 seconds later they are there. To go back is the same. Things stay where they are, but what one carries in the hand:
that is a thing `heldBy` the caretaker, and goes with them.

**Golden lives:** any in which a caretaker comes into the place of somebody who had seen them elsewhere can be another.

## 16. A tap is something that happens to it (January 2)

**No rule has changed,** so there is nothing to do but read the data anew. Needs nothing of 15. Section 8 says under "A tap" why each spot is an action of its own: learning goes by action and by person, and answers are learned by sign and by person. So all of it is there already.

**Data**

- Nine actions: `Action_TapNose`, `TapCheek`, `TapCrown`, `TapEar`, `TapBack`, `TapBelly`, `TapTail`, `TapFoot`, `TapHorn`. Each lasts one to two seconds and is a sign for six.
- `Signal_LightTouch` says that it was tapped at all, `Signal_PleasantTap` and `Signal_UnpleasantTap` how it likes that: the square of a gene, or of 1 - that gene. Pleasant also goes by `State_Patience` and by 1 - `State_Sulking`; unpleasant is at least the square of 1 - patience.
- `State_Patience` is new: two seconds of touch take 0.13 of it, and half of what is missing is back in six minutes.
- Two answers of its own, `Action_LeanIn` and `Action_ShyAway`. Anything else it can do can be an answer too, as to a raised hand.
- A pleasant tap delights it a little, so it comes to like whoever does that. Too many make it sulk. No tap calms or upsets anybody, so nobody is feared or loved for tapping alone.
- A tap wakes it, but not within the first twenty minutes of its sleep, as with all else that ends that.

| Spot | It likes that the more of |
| --- | --- |
| nose | `SweetTooth` |
| cheek | `Sociability` |
| top of the head | `QuickLearning` |
| ear | `CoatGrowth` |
| back | `MuscleGrowth` |
| belly | 1 - `StressReactivity` |
| tail | `Nocturnal` |
| foot | `Webbing`: in most nobody likes that |
| horn | `Mutability`: nor that |

**For the app.** A tap is an `Act` with the action of its spot, at most one a second; the body answers all others by itself, as now. What it thinks of a spot before it has been asked: the level at which the action would give `Signal_PleasantTap` less that of `Signal_UnpleasantTap`. Don't ask while it is being held, because a caretaker does one thing
at a time and would let go of it. The two answers need a pose and words.

**The diary** (only for whoever tells it): `spots` in `texts.json` has the name of each spot, and `{spot}` is that of the sign something answered, or "one spot". A mark with `answers` counts by which spot it does one of these things, as it begins. (`marks.watch`)

**Golden lives:** the same, but that everybody has a `State_Patience`.

## 15. A call carries, and it comes along (January 2)

One can walk to any place of a country by oneself now. Section 8 has all of it under "A call carries", "What there is a sign for" and "Going along". Needs nothing of 14.

**Receiving, `Act`**

- An action with `fromAfar`: if its caretaker is somewhere, and a way leads from there to the place of its Other at this second (as for Going somewhere), they stay where they are, and nothing else is moved. Else they are put there as before. (`receiving.at_hand`)

**Resolving**

- Starting: with `fromAfar` its Other can be in any place that a way leads to from its doer's. (`acting.obstacle`)
- Going on: with `fromAfar` it makes no difference where its Other is. Thing and Tool still have to be there. (`acting.verdict`)
- Nothing else: what it emits to its Other reaches them wherever they are, as before, and Bystanders are those in the doer's place.

**Deciding**

- It thinks again when something begins that is done to it, now also when that one is in another place. (`choosing.something_began`)
- It thinks again when a caretaker walks on: its `Sighting` of them has `lastSecond` now and `seenIn` its own place, they are in another one by now, and a way leads there.
- **`answers`:** an action that has it is a candidate only with one Other: whoever gave the latest sign it noticed, if that is the sign in `answers` and had this creature as its Other. Latest is by (`startSecond`, serial), as before. Nothing of that is asked again as the intent is settled. (`choosing.asks_it`)
  It is no candidate either if an occurrence of that action, done by this creature, has a `startSecond` at or after that of the sign: nobody gives the same answer twice. (`choosing.has_answered`)
- **With `fromAfar`** (now also for a creature, if the action `answers` something) its Other can be anywhere that a way leads to, and that takes 0 seconds: it stays where it is.
- **On its way:** a creature with an intent still decides nothing, but for one case: at this very second somebody else began something that has `answeredWithinSeconds` and this creature as its Other, or a caretaker has walked on as above or set off for another home (`has_just_left`), and it does nothing with `dullsNoticing`.
  Then it chooses as ever, and what it chooses replaces the intent. If that is the same action with the same participants, the intent stays as it is. (`choosing.is_asked_now`, and the end of `choose`)
- In a story, an observation with `sign` asks as if that sign had just been given to it.

**Readings**

- `tie` can be `WalkedOn` (`rules._walked_on`). Nothing toward anybody without a `Relation`, or who is no caretaker. Else 1 if all of this is so, and 0 if not: there is a `Sighting` of them; they are somewhere, and not in its place; now - `lastSecond` is at most the temper's new `walkingOnLastsSeconds`; and it is the Doer
  of nothing, neither under way nor over, whose `startSecond` is that `lastSecond`. Then `fullAt` and `caredFor` as for any tie.

**Data**

- `Action_Call` is `fromAfar`. `Action_ComeWhenCalled` `answers` it, and no longer asks for `Signal_BeingCalled`, which is over by the time it gets there. Trust pulls it twice as much (4).
- `Action_TurnItsHead` `answers` the call as well, `fromAfar`, and lasts 1 to 3 s. It pulls more, most of all for one that is tired. So one looks up first and may come then, and whoever doesn't feel like coming shows that it has heard.
- A path takes 15 s and not 30.
- Coming costs an effort of 0.8, by how new whoever calls is to it and by `Reading_KnowsItsOwn`, which is new: full three days after hatching. So in its first days it goes after anybody, and a grown one comes to a stranger about half as often as to its own.
- `Reading_WalkedOn` and `Action_GoAlong` are new. The action has the reading in its `onlyWhen`, so that is asked as it chooses and as it arrives. It needs a pose (running to somebody will do) and words in the app.

**For the app.** Walking to another place is `ComeHere` with that place. Calling is `Act` as before, and nobody is moved by it.

**Golden lives:** `called-by-the-sea` can be another, and any in which a caretaker walks from place to place.

## 14. A friend's egg has lain somewhere, too (January 1)

An egg can be opened as it comes, and its colors took two days. So somebody from a friend's egg came out pale, and only later in the colors of their parents.

- **Receiving, `ClaimEgg`:** `beganSecond` is the second minus `foundAtDay` in seconds, as for `Found` (`receiving.began`).
- **Starting and Committing:** what was so for founders only is so for everybody now, and nobody looks at `foundedIn` for that any more. An egg that begins in the world itself has lain nowhere, so for that one nothing changes.
- **Data:** `foundAtDay` of `Species_Morrow` is 2 (was 1). That is when `Window_InTheEgg` closes, so all colors are settled in the first step.

**Golden lives.** All that have an egg that is found or comes from a friend have come out anew, and those of whoever had parents before the world began.

## 13. An egg is opened by tapping it (January 1)

Nobody knew what to do with an egg that wants to be held for four and a half minutes, and nobody liked to. So twelve taps open it, whenever that is.

**Rules and data** (section 7, Eggs). Nothing to do but read the data anew.

- `Action_TapEgg` is new: a second long, on an Egg. It gives `Signal_Tapping`, as much as `howWell` says, or a twelfth. `Influence_TappingOnIncubation` makes of that the same share of `State_Incubation`, at once. Whoever taps three times within a second asks for one with `howWell` 3/12.
- `State_Incubation` is how far its shell is open. It doesn't rise by itself any more, and not by warmth: `Influence_WarmthOnIncubation` is gone, and what was `Influence_BodyHeatOnIncubation` is `Influence_BodyHeatOnWarmth`. Parents that sit with an egg keep it warm.
- `hatchesWhen` asks for `Incubation` of 0.95 and for a tap. An egg needn't be a day old.
- `Action_WarmEgg` stays, and keeps an egg warm. No app needs to ask for it.

**Golden lives.** All that have an egg in them have come out anew.

## 12. The blanket is fetched, and who it was (January 1)

Needs 10, for the blanket that stays on. **No rule has changed,** so there is nothing to do in `app/Life` but read the data anew. The golden lives are the same to the last bit, and only their `rulebook` is another: in none of them does it matter.

**Data**

- Medicine leaves a taste for five minutes (`Signal_BitterTaste`, 0.02, afterwards; at 0.3, six doses made its nurse feared more than held still calms). `Action_BringForComfort` has two more pulls: by that taste, and by thunder, each by how much this blanket has calmed it. In 30 days it is brought in 9 of 12 lives with a cuddler, in 9 of 12 with somebody gentle, and in none of 12 with somebody who never wraps it.
- Three stories took for granted what isn't so any more. In "siblings" each has a country of its own, as everybody walks where they like, and they are fed two minutes apart, because of two things asked of one person in the same second only the last is done. In "wing" the
  great-grandchild is fed. In "blanket" the "before" is half a minute earlier, before the medicine is in its mouth.

**The diary** (only for whoever tells it)

- A guest has the name that it was last seen with (`LastSeen`, `nameShown`). Without one it is "another", as before.
- What another creature does is told of that one. So far whatever somebody did with a pet was told as if the pet had done it: a guest tumbled, and the diary said that Pip had. What two do together (`both` in `texts.json`) is still told from its own side. Who says no is the
  Other. When it is about another, a text without `{pet}` isn't taken if there is one that has it, and how it felt isn't added.

## 11. Nobody has two partners (January 1)

Section 9, Partners in two homes, has one more sentence. Section 12 has **When it is played** and **Together on a visit** now, which is what 7 and 8 have built already.

- **Receiving, `Meet`:** as `Passing` of the guest is taken back, and only if there was one: for every living Creature here, by id, whose bond with the guest lasts (`bondTurns` is odd) and who has `partnersAtOnce` other partners who live as far as is known, that bond comes to the next number now. Right after `Passing`, and before `Portraits`. (`visiting.comes_back_to`)
- **Golden lives.** `partners-elsewhere` is new: the two now also part and promise themselves again on their first visit, and the last visit has a romp. Pip has found Linnet by the time Bramble comes alive, and stays with Linnet.

## 10. Things by hand (January 1)

Section 8 has it under "By hand", "In somebody's hand" and "Worn". Sixteen pets each, awake, with two days of a gentle player behind them, in four countries:

| | |
| --- | --- |
| a hungry one and an apple laid before it | 15 eat, and it is the first thing they do (before: 4 to 10 of 24 within a quarter of an hour) |
| a full one and an apple | none eats it within a minute: 11 sniff at it, 4 roll it about |
| a lively one and the ball thrown | 13 are after it within half a minute. Many look up first |
| a tired one and the ball | none goes for it. 3 look up, the others go to sleep or under cover |
| a hungry one whose apple is taken while it eats | all mind (stress rises by 0.02 to 0.035), and 12 run after whoever took it |
| wrapped up, warm or cold | 23 and 30 minutes until the blanket is off (the middle one); of the warm ones 12 get out of it by themselves |

**Receiving**

- **By hand.** `ActionDefinition` has a new field `byHand` ("LaysDown" or "TakesAway"). For each of the two it is the first caretaker's action with it, by name. None: nothing of this happens. (`receiving.MoveThing`, `by_hand`, `after_hands`)
  - H is the caretaker who holds the thing, before and after. C are the living creatures, by id, that held it before or whose activity has it as Thing or Tool.
  - `MoveThing`, if it moved: R are those of C that don't hold it now. If R isn't empty, TakesAway once for each of them as Other. Else, if H is somebody now and was nobody before, TakesAway once without Other. In both the place is where the thing was. Then, if H is nobody now, LaysDown where it is now.
  - `AddThing`: LaysDown. `RemoveThing`: TakesAway for each of C, or once without Other, before it is Gone.
  - Doer is H as it is now, else as it was, else the first caretaker by id with a `Presence`, else the first by id. None: nothing.
  - All of it is done **after every input of that second**, in the order in which it came: first what the action leaves behind (as at a Completion, with the place from above), then the occurrence: Completed, `startSecond` and `second` both now. So ids of what is brought stay as they were.
  - It writes `AfterEffects` and `Occurrences` now.

**Resolving**

- **In somebody's hand** (A5 of app/Life/FINDINGS.md): a thing held by a caretaker is taken by them, wherever it is asked who has taken something. New beside that: an activity whose Thing or Tool is held by a caretaker who isn't its doer is Interrupted. That is looked at right before whether all are in one
  place. (`acting.taken_by`, `verdict`)
- **Worn** (A4, for any way it comes off): at the very end of Resolving, each after-effect of an action that `moves` ThingToOther, whose receiver is its Other or its Thing, goes if its Other is a creature that doesn't hold the Thing now. Only for a Thing that is of this world. `takenOff` in Receiving isn't needed any more.
  (`acting.end_what_was_worn`)
- `staysInside` also keeps what its doer holds. Else that is put down as before. (`acting.leaves`)

**Deciding**

- It thinks again at the second of an occurrence whose event has `byHand`, if that was in its place or it was the Other. What dulls noticing keeps it from that, as from everything else. (`choosing.something_began`)
- A thing that another creature holds is no candidate.
- Caution: for the Thing and the Tool, the Doer of each of their exposures whose emitter has `byHand` counts among the participants.

**Data:** two such actions, `Action_LookUp` and `Action_PutOff` (both need a pose and words in the app), four signals, four influences, and pulls for eating, pushing, sniffing, running to somebody, lying about and bringing for comfort.

**For the app.** Nothing new to ask: picking up is `MoveThing` to `heldBy` the player, and throwing or laying down is `MoveThing` to `inPlace`. Ask for the second as the thing lands, because that is when it is noticed.

## 9. Lives worth watching (January 1, joined with the visits)

Sections 7 (Founders) and 10 (Customs) say all of it.

**Starting**

- `Lineage` has a new field `ofLine`, the line of a founder. Starting writes it together with the genome, if there is a line, and leaves what else is in `Lineage` as it is. (`growing.starting`)

**Deciding**

- **Customs.** `Intent` and `Activity` have a new field `firstAfter`, null when there is nothing. It is worked out once as somebody chooses, and is null when there is a sign to answer. (`choosing.first_after`)
  - s is the second it chooses in, w the temper's `customWithinSeconds`. `began` is `startSecond` of what it is doing, or s - w when it does nothing.
  - Go through the occurrences back to s - w, that one included. Look only at actions with a `startSecond` in which it is Doer or Other. Of its own, `began` is at least their `startSecond`. Those whose definition has `breedsCustoms` are candidates with (`second`, `serial`).
  - Each happening under way with `breedsCustoms` that is everywhere or in its place is a candidate with (`startSecond`, serial).
  - The highest candidate counts if its second is at least max(s - w, `began`).
- How much it is drawn to an action is, after the boredom has been taken off and before the effort is, more by the pull `custom` x `customLevel` of its custom (`firstAfter`, action), if it has one.
- The intent keeps it, and so does the activity that comes of it. (`acting.begin`)

**Learning**

- New component `Customs`, a list by `after` and `action` with `customLevel`. Right after weariness: if what it is doing has `startSecond` at the start of this step and a `firstAfter`, every custom after the same event goes to level x (1 - `customStep`), and that of this action (from 0 if there was none) has
  `customStep` added after that. Below 0.01 it is dropped. (`learning.get_into_the_way`)

**Data**

- The temper has `custom`, `customStep` and `customWithinSeconds`; actions and happenings have `breedsCustoms`. Thirteen of them have it set.
- **Tastes:** twelve actions have one more pull in `appeal`, by a gene. So two in the same place at the same time don't do the same. Order matters for the last bit: read the list as it is exported.

**The diary** (only for whoever tells it; no life goes by it)

- It tells what has become a custom, with since when that is so, and now and then that it is so again: `marks.py`, and `marks`, `does` and `since` in `texts.json`.
- What is told of a day goes by how much more of something a pet does than is usual in its country (`data/ordinary.json`, measured with `morrow ordinary`), and so does the line about its week.
- Somebody without a name yet is "somebody" in its own diary.

**Stories:** a happening that is under way as a story begins has `participants`, if empty. Both as `app/Life` had asked.

## 8. Partners in two homes (January 1)

The last piece of part B of [app/Friends/LIFE.md](../app/Friends/LIFE.md): `BondTold`, and what a promise or a parting on a visit comes to. Section 9 (Partners in two homes) has the rules, and none has changed. No older golden life has either.

**Receiving** (`visiting.BondTold`), in this order:

1. Nothing at all if no Creature here, living or dead, has the key `bondWith`, or if one has the key `bondOf`.
2. Whoever has the key `bondOf` nowhere here begins as an Outsider, also when nothing else comes of it.
3. `hasDied`: `Passing` is now with today's local date, if it is empty and that one is the guest of no visit whose `serial` is that of this visit or higher.
4. `bondTurns`, if higher than in our pet's Relation (none counts as 0). Without a Relation one begins, in which `metSecond`, `togetherSecond` and `apartSecond` are now. Odd, and none lasts: one begins now, and both seconds of being together are now. Even, and one lasts: it ends now. Else only the number is written, and a Relation
   that never had a bond has no `bonds`. (`acting.comes_to`)
5. Odd, and our pet lives: if it has `partnersAtOnce` others by now (who live, as far as is known), or the two are **known** to be kin within the highest `notWithin` of all actions that Begin a bond, it comes to the next number in the same second. That kinship isn't known is no reason. The other home hears of it from `Home`.

**Learning** (`keep_company`)

- With an Outsider it isn't the next number that counts but the one that was agreed on: the highest `bondTurns` among the events that were played with that guest, Completed, and of an action with the same `bond`, without the one that is `playing`. It is written if it is higher. Several that are over in one step go by their number.
  Else it is as at home: the bond begins or ends at the start of the step, and a beginning is time together.
- A bond ends by time for somebody elsewhere as for anybody, and not while either is known to be dead. That end is a death's.

**Whether both live** (`rules.has_died`) is asked of `Death` and of `Passing`. So whoever hears of its partner's death is free in that second, and if the partner comes after all the bond lasts as it did. **The day of a loss** is for somebody elsewhere the `localDay` in `Passing`. (`feeling.days_of`)

**Kinship** (`acting.related`) is now as in section 12 and in `tools/morrow_ontology/kinship.py`: it was too strict. Of the last generation that counts nobody asks any more who its parents are, and whoever is disputed has none that are known. Two who share somebody are kin even if something else isn't known. Among founders and their children it makes no difference.

**Golden lives.** New is `partners-elsewhere`: a promise; somebody whose home tells of one partner too many; a child of Linnet's that is told of as its partner, before that visit begins; a death; an old partner nobody here has heard of; the one who had died comes alive, with an old word of the death after it, and the two part. An older bond with
somebody else ends by time. Nobody planned that Pip and Linnet promise themselves to each other soon after Pip has heard of the death. They do by themselves, and the rules allow it then.

## 7. A visit is played, and remembered (January 1)

The second piece of part B of [app/Friends/LIFE.md](../app/Friends/LIFE.md): what is under `VisitEvent` there, with L1 to L3. Bonds are in 8. No older golden life has changed.

**When** (`stepper.next_boundary`): `endSecond` of `Visits.playing` is due like that of any activity.

**Resolving** (`acting.py`), in this order:

1. What is over ends by serial, and `playing` has its place among the rest (`end_playing`). If our pet has died, it is Interrupted at the second of the death. Else, from `endSecond` on, it ends as the event says.
2. What is gone is taken out.
3. **Then `play`, before any intent is settled,** again and again until something is `playing` or nothing can be: `eventsPlayed` goes up first. If our pet has died there is an Occurrence, Interrupted, without `startSecond`. If it was Completed or Interrupted and lasted, what our
   pet does ends first, as when somebody begins what has `occupiesOther` (`interrupt`): its intent goes, its activity is Interrupted, and so is what another creature does with it that occupies it. A caretaker goes on. After that `playing` takes its serial. Anything else is an Occurrence at once, and
   takes its serial then.
4. Intents.

- As it is over: `standings` from `didBetter`, our side first if that was ours. Then what goes on afterwards (`afterSeconds`), as at home but only for our pet and our own thing, and then the Occurrence, with the serial of the activity. `happensIn` is where our pet is by then.
- **Whoever is in `playing` is occupied** (`occupied_by`), whatever is played. So our pet decides nothing, nobody here begins anything that occupies it, and it joins no race here.

**Surrounding**: after all activities and before things, `playing` gives our pet what goes to its role, and our thing what goes to Thing if it isn't gone. Source is the serial of `playing`, Place is where our pet is. What is for anybody else, or for Bystanders or a Place, goes nowhere.

**What can be read of somebody elsewhere** (`rules.last_seen`): of a guest the traits and visible states in `LastSeen`, and of a friend's thing the visible states in its `bringsAlong`. All else is missing, signals and readings as well: 0 in a factor, and every test fails, also one with only `below` or
`atMost`. Its kind is `species` in `LastSeen`, or its `ThingKind`.

**Learning**

- What our pet is doing is `playing`, if it is the Doer there.
- **Sightings**: after everybody else, the guest of each visit of this pet without an `endedSecond` is seen in `happensIn`. Not while it sleeps.
- **Nobody else here notices anything.** From what another creature here was given, whatever comes of an action with an Outsider as Doer or Other is left out, wherever that is looked at: knowing, watching, and what one has been through. So is a push that comes of it, and what goes on after a race on a visit.
- All else is as at home, and needed nothing: the guest is the Partner, and a cue like anybody.

**Stories**: a `Meet` can bring a newcomer (`arrivals`), and `recognized` can be claimed. `friend` can be lived now. The `run` of a world is that of its first Meet if it doesn't say.

**Golden lives.** New is `a-friend-comes`: a greeting that gets here before its visit, a Meet of another run, the same Meet twice, a chase that waits for its ball, a race that is told before the event in front of it, one that nobody wanted, a goodbye, and a last chase with the friend's ball that is told after it.
Somebody else lives there, who notices nothing.

## 6. A visit is taken down (January 1)

The first piece of part B of [app/Friends/LIFE.md](../app/Friends/LIFE.md): `Meet`, `ThingBrought`, `VisitEvent` and `VisitEnds`, as Receiving has them. **Nothing of a visit is played yet,** and `BondTold` still raises. Both come next.
No rule of section 12 and no older golden life has changed.

**Receiving** (`visiting.py`)

- **What is told of a visit that hasn't begun here waits,** by its `visitKey` or `endsVisit`, and VisitEnds does, too. It stays in `PendingInputs` without an `appliedSecond`, and **it isn't due at any second**: no boundary is made for it. It is forgotten like any other input that is older than
  `inputsKeptHours`. Of all inputs that are due, always the first that can be is done next, by second, sequence and id. So as a visit begins, whatever waited for it comes before anything else of that second. (`receiving.run`, `waiting_inputs`)
- **`Meet`** does nothing for another `run`, for a `visitKey` that is here, and if `ourPet` is no creature here. Else, in this order: the Outsiders as in 5, and the guest itself; `LastSeen`, `Passing`, `Portraits`; and then the serial of the visit. `ourHomeKey` is the key of the home our pet is
  in right then.
- **The guest is always an Outsider.** If a copy of one of our own comes, it has the key of a Creature that lives here. Then an Outsider with that same key begins, after all others, and every later visit of it finds that one. As somebody's parent the key still means the Creature.
- **`ThingBrought`**: ours if `ourThing` is a Thing here, whatever has become of it. Else a `ThingAbroad` gets the next id, and a `ThingKind`.
- **`VisitEvent`**: `seenLevels` go into `LastSeen` only with an event that is new, level by level, and `seenSecond` is then now.

**Going on in another run** (`stepper.begin_run`): the app writes `run` into `Branch`, and asks `VisitEnds` with sequence 0 for every visit without an `endedSecond`. So that is in the inputs, and a replay has it.

**In a save** these lists stand in the order of what tells their records apart: `events` by number, `howTheyDid` by side, `thingsBrought` by `thingNumber`, `seenLevels` by quantity, `lineages` by key (also under a seal, as `Home` has them), `showsPortraits` by occasion and stage, `partsSeen` and
`committedDirections` by block, address and side, `committedJoins` by both of their ends, `unknowns` by where, name and content, `signsSeen` by name.

**`egg-from-a-friend` is recorded anew.** `Golden/life.json` of app/Friends still had the founders from before the countries were joined, and is made anew with its pairing, keys and seals. No rule has changed for it. The story takes all of them from there now, so it can't fall behind again.

There is no new golden life: see 7. `tests/test_sim_visits.py` goes through cases 2 and 3 of `Golden/life.json`.

## 5. An egg from a friend (January 1, on game at 6214b4b)

Part A of [app/Friends/LIFE.md](../app/Friends/LIFE.md): `ApprovalArrives` and `ClaimEgg`. What each holds and writes is there. Here is how it is built, and what that page leaves open. The rules of section 12
haven't changed, and neither have the older golden lives. Part B (visits) isn't built, and its inputs still raise.

**The seal** (`sealing.py`)

- The key of the HMAC is the `secret` of Origin **as the text it is, in UTF-8**. Nobody reads hex out of it. So `Home(secret:)` has to get `Array(secret.utf8)` of that very text, or no world knows its own yes again.
- What is sealed is the pairing without what says nothing (section 12). Whether a field was left out or written as nothing makes no difference, to the seal and to whether two pairings are the same.

**Receiving** (`friends.py`)

- **Inputs are held as a save has them** from the moment they are asked for: where the schema says double, 0 is 0.0. (`stepper.ask`)
- **`ApprovalArrives`** does nothing if neither side, or both, are of our own `worldKey`. A pairing that is here already needs no seal of ours: if it is the same, Final is noted if it wasn't.
- **`ClaimEgg`**, in this order:
  - It does nothing if the `location` isn't in the home the child is for: another home, a place, thing or somebody that doesn't exist, or a caretaker who isn't there.
  - The place kept for our own offer goes. With it the egg comes in, whatever the policy says.
  - **The egg gets the next id.** Without a kept place the policy is asked with it in there. If it isn't let in it is forgotten, as since 3: nothing is left, and its id is never given again.
  - **Then the Outsiders, by key, letter by letter:** everybody in the `lineages` of both sides, **the parents named there**, and the two parents of the child, as far as nobody here has that key. Who is only named has a key and nothing else.
  - Then what is told is learned, by key. What was known first stays, and what was missing is filled in. `disputed` for good if it is told as disputed, or if origin or parents differ from what is known. Parents the other way round are the same, and a
    founder is a founder wherever it was founded. A founder told of without an origin is its own.
  - Then `Lineage` of the egg, and `Deliveries`.

**Starting**

- Who has parents gets `firstSet` and `secondSet` from the pairing that has its key, and **nothing is drawn**, neither a line nor the genome. In `Genome` it is written out as for a founder: `mirrored` false, `rolled` 0.0 and empty `alleles` and `sprouts` are there. In `Pairings` it stays as it came.
- What a day by itself would have brought is for founders alone. A child's egg begins at 0, and hatches like any other: a day at least, and then whoever sits with it.

**Resolving, Deciding**

- Kinship (`acting.are_kin`) goes from id to id, through Creatures and Outsiders alike.

**Stories** can say the `secret` of their world. An input with `claimsChild` can bring a newcomer (`arrivals`), as `founds` does.

**Golden lives.** New is `egg-from-a-friend`, with the pairing, the secret and the seals of the first case in `Golden/life.json` of app/Friends: told without our seal, told, claimed in vain because all eight places are taken, told again, the other
home's child claimed, room made, claimed, claimed again. Somebody holds it for an evening. A day after it began its own parent snuggles up to it, and it hatches. `about.player` is null: its story asks for everything, and there is no player.

## 4. An egg in the grass (January 1, joined with main at 2739cd7)

Sections 7 (Eggs) and 11 (An egg in the grass) say all of it. Here is how it is built, and what they leave to be chosen.

**Receiving**

- **`Found`** has only `founds`. It does nothing while anybody lives there whose `Pethood` isn't false, an egg included. Else: the kinds of home with `eggLiesIn`, by name; u drawn for (System_Receiving, second, world, `country`); the one at floor(u x n). The home of that
  kind with the lowest id, or one that opens as by EstablishHome (home, places by kind, passages). In it the place of the kind `eggLiesIn` with the lowest id; a home that hasn't got one any more brings nothing. Then the egg gets the next id. If the home doesn't let it in, it is forgotten
  as before. (`receiving.Found`, `begin_founder`)
- `beganSecond` is the second minus `foundAtDay` in seconds (the nearest whole one), so it can be negative. `Hatching` stays empty. It is possible at any second, no longer only in the first.

**Starting**

- A founder is an egg like anybody, unless its species has nothing in `hatchesWhen` or `Hatching` is there already (stories, and worlds that are set up). Until now every founder had hatched.
- **What a day by itself would have brought,** with d the seconds from `beganSecond` to now, for a founder alone:
  - an egg's states: one step of d seconds of Physiology with no push. Who has hatched already has its states as they begin;
  - the body: one step of d seconds of Development with no push, sharing (section 7, What competes) and going round included. A window that counts from Hatching is shut; one from Beginning is as open as at the age d / 2. For who has hatched already d goes from `beganSecond` to
    `hatchedSecond`. Traits stay as they begin. (`growing.after_lying`, `body_after_lying`)

**Committing**

- In a founder's first step, which is the one that starts `foundAtDay` after it began, a window of Beginning that closed at any age up to then closes as well. In the samples there is none.

**Hatching** is as it was: `hatchesWhen` is looked at at the end of a step with the exposures of that step, so `Signal_BodyHeat` counts while somebody is there. What is done with the egg is Interrupted at the same boundary, because its Other is no Egg any more.

**Golden lives** have a new field `begins`. It is a save when the world was set up as those of stories are, and then the inputs go on from there; it is null when a world begins with nothing but its inputs, as in `egg-in-the-grass`. The moments are counted from the last boundary of `begins`. New are `egg-in-the-grass` (found,
held, hatched) and `goodbye-and-another-egg` (somebody very old dies, and three days later there is an egg in another country).

**For the app.** Ask `Found` in second 0, read where the egg lies, and bring somebody there in the next second. Whoever wants to hold it asks `Action_WarmEgg` and stops as it hatches, or lets it run: it ends by itself.

## 3. Ten countries (January 1, joined with main at 109a0ac)

**Every list is read in the export's order** (main's `put_in_order`, which Python's book goes through as well). So `orders.json` can go, and every golden life is new.

**Receiving**

- **Turned away.** Whoever is founded in a home that won't have them is forgotten: no entity and no component is left, and their id is never given again. (`world.forget`)
- **Letting go holds.** `Intent` has a new field `stopsFirst`. An Act (no emergency) that replaces an intent without an action, or one that has `stopsFirst`, in `CurrentIntent` gets it. (`receiving.Act`)

**Starting**

- **Lines.** As section 7 has it: the lines of its species found in the kind of its home, by name; with n of them the one at floor(u x n), u drawn for (System_Starting, second, creature, `line`). No draw
  without any. What the line has in `foundsWith` takes the place of the same block. The draws for the genome are as they were. (`growing.line_of`, `founders_genome`)

**Resolving**

- As an intent with `stopsFirst` is settled, what its agent is doing is stopped first, before it is looked at whether the new one can begin.
- A caretaker who isn't in the place of whoever or whatever an activity involves has let go: Completed after `shortestSeconds`, else Interrupted. It was always Interrupted. (`acting.verdict`)
- **Withheld counts for whoever is near,** as the export says: for the Other, and for every living creature but the doer in the place where it is done (that of the Other, or else the Place, or else the doer's).
  Failed if it is to begin, Interrupted if it goes on, for a creature's actions as well. (`acting.worsens`)
- **A way that isn't there** (`onlyWhen` of its kind) counts as shut. The cycles are worked out from the clock at the second it is, and not read from exposures, which are those of the step before. (`rules.is_there`, `cycles`)
- After-effects begin by the ids of their receivers, for a contest as well, and no longer by rank or with the Other first. This is what section 6, "What is made first", says. All else in it is as the code did it.
- What is used up at Start is taken out of the world in the same second: what is gone is looked for once more after the intents.

**Surrounding**

- **Climates.** After what the kind of a place gives, what the kind of its home gives, with the same Self, roles and source. The `emitter` is the home's kind. Of one signal the higher level stays, and of two alike the first, which is the place's.
  What is given Next goes only through ways that are there.
- **`everyHours`:** q = (createdAt + t + localOffset) / (3600 x everyHours), and the share is q - floor(q).

**Deciding**

- Who wants a partner sees whether the other has one already (`sees` Relations), and doesn't ask.

**Learning**

- **For how long something can be what came of an answer:** the `paysOffWithinSeconds` of its sign, if it has one, instead of the delay's `hours` x 3600 (x the delay's `scaledBy`, either way). It counts where traces are credited, where they close, and for the boundary
  at which they do. `Action_Call` has 120, a raised hand none. (`rules.pays_off`, `learning.back`, `stepper.due_of`)
- Nobody gets weary of a happening they are the doer of, such as a birthday. `Weariness` has actions only.

**Data.** Warmth, lights and clouds calm by how upset it is, as cover does. Gusts, the giant and the sky draw less and last longer. Loneliness shows a little sooner. `Action_Call` pays off within two minutes.

**For the app.** Being there idle is the caretaker's action that involves nobody and that no kind of home names in `callsUp`. In this ontology it is no longer the only one that involves nobody.

**Stories.** An inclination with a sign is looked at as if that had just been given, so what the sign gives its Other reaches it (`Action_Call` gives `Signal_BeingCalled`). Numbers of a story are doubles wherever the schema says double. "high-water" begins ten minutes later, when
the bar has gone under.

**What `app/Life/FINDINGS.md` found:** A1 (sightings after a save) was settled by entry 2, where sightings go by (thing, somebody) everywhere, and has a test now. A2, A3, A5 and A8 are in this entry. A4 (`rolled`, and where a sprout starts) and A6 (words for rain) came with entry 2.
A7: the golden lives are new.

## 2. Alive: the ten decisions (January 1)

In the order in which a step goes through them. Names in brackets are where it is in the Python code.

**Receiving**

- **Coming and going.** Two new requests. `ComeHere` (`comes`: a caretaker, `location`): if their `Presence` is missing it is now; their `Whereabouts` is that place. `GoAway` (`goes`): `Presence`,
  `Whereabouts` and `CurrentIntent` are taken away. A new component `Presence` of a caretaker holds `cameSecond`, missing while they are gone. `AddCaretaker` writes it as well. A caretaker without `Whereabouts` is in no place:
  whatever asks for somebody's place has to cope with none. (`receiving.ComeHere`, `GoAway`, `be_there`)
- `Act` by somebody who isn't there makes them come, to where its Other or Thing is. An Act that involves neither, by somebody who isn't there, does nothing.

**Resolving**

- An activity (no emergency) of a caretaker who is nowhere ends: Completed if it has lasted for `shortestSeconds`, else Interrupted. Where that is noted to have happened is the place of its Other, or else its Thing, or else
  its Place. An emergency goes on, and gives what it gives from the place of its Other. (`acting.verdict`, `where`; `feeling.from_activity`)
- **How long a creature does something:** if the action has `endsWhen`, always `longestSeconds` (x `durationScaledBy`), and nothing is drawn. Before, sleep ended at a random time. (`acting.begin`)

**Deciding**

- It also decides again when a caretaker's `cameSecond` is this very boundary and there is a way from where it is to where they are. (`choosing.something_began`)
- **Its own place** is a candidate for an action with a Place if that has `placeNeedsAffordance`, or a hope whose `from` names Place. Before, only the first. (`choosing.candidates`)
- **Curiosity** is weight x u and no longer goes by what takes part: u = 1 - known(the action); with a sign, u = max(u, 1 - confidence in the action as an answer to that sign and signer). (`choosing.inclination`)
- **Answers in vain:** with a sign, for each dimension that credits an Answer: + arousal x min(0, what is expected of it as an answer), besides what was there before.
- **Boredom** with a sign is multiplied by 1 - max(0, what is expected of it as an answer).
- **Luck is drawn twice** with the same function G as before. First each candidate: inclination + noise x G(chooses, action, other, thing, tool, place); of each action the highest stays (equals: the higher list
  of ids). Then each action: the inclination of the one that stayed + noise x G(chooses, action). The highest wins (equals: the later name). (`choosing.choose`)

**Learning**

- **Knowing:** a new component `Familiarity`, a list of `Acquaintance` (`familiarWith`, `known`, `lastSecond`). How it is written is in section 9, Knowing. It runs after the sightings and before the traces. Kinds are known by what somebody or something
  is, the place it is in included. (`learning.get_to_know`, `rules.knows`, `rules.newness`)
- A new factor `newness` (a role): (1 - known(it)) x (1 - `kindsKnownShare` x known(its kind)); 0 before the curve when nobody has the role. It counts as no expectation, so `dimensionsUsed` stays as it is.
- **When they come:** `Relation` has a list `visitHours` (`hour`, `awaited`, `lastSecond`), written last of all in Learning. A new `tie` of readings between two: `Awaited`. (`learning.notice_who_comes`, `rules._awaited`)
- **Answers:** a trace of an answer gets `cameOfIt` once anything was credited to it while lived. When it closes without, `inVain` x the dimension's `scaledBy` goes as bad evidence to (action, sign, signer) and (action, sign, nobody).
- **Sightings** are by (thing, somebody), one of the two missing, and there is one of everybody too, as the page has had it since d7ca10b. Nothing is written while it does anything that dulls noticing.

**Growing**

- What a sprout's own `startingLevel` says is where that measure starts, before its channel's. `rolled` goes along into the body. Both as the page has had it since d7ca10b. (`growing.begun_body`)

**Data.** New: the actions LookOn (of a caretaker), LookOut, KeepAway, LieAbout, Nap, GreetGuest; the dimensions Restful and Meeting, with the drives Rest and Company; the state Verve and seven influences on it; the state Snugness of things; the signals Frolic and Bedding; the
readings Awaited and Beds. `System_Deciding` reads `Origin` and `Familiarity` and sees `Exposures` and `Presence` as well, and Learning writes `Familiarity`. Changed: how long care takes, and what it gives in that time; Sleep altogether; what delights and how fast that passes; what calms (being full, company and cover work by how upset it is, so nothing presses stress against 0); nests, which fall apart; Comforting, which is learned a little sooner and of whose first weeks most stays for life. Five stories (apple, door,
old-tricks, raised-hand, touch) no longer take for granted what a life doesn't give. Every number of these is in the samples.

**For the app.** While somebody is there and their hands are idle it asks for the action of a caretaker that involves nobody (LookOn). It asks for `ComeHere` as it is opened and `GoAway` as it is closed.

## 1. Speed (69c29e3 itself)

Nothing a life could show. Impressions are only looked through for what to forget when there is one more than when that was last done.
