# What has changed since the first simulation (69c29e3)

Newest first. Each entry says what changes in the rules (`docs/SIMULATION.md` is the specification, and has all of it), in the data (read from the
ontology, so nothing to do but read it) and in the code. Where nothing is said of code, none changed. The golden lives are for the newest entry.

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
