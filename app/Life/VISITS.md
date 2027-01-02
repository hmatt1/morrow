# An egg from a friend

What it takes until an egg from a visit is a creature here, as it was thought out before any of it was built. All of it is there by now, but for what is still to be decided at the end: see README.md, "An egg from a friend". Sections are those of `docs/SIMULATION.md`.

`app/Friends` settles everything between two phones (`Home`, section 12) and works out the finished child. Life can grow any genome, and since `770e85f` an egg waits for a day and for
somebody's hands. What is missing in between:

**1. One world and one save.** What the home keeps drew a `worldKey` and a secret of its own. Both have to be those of life's `Origin`, or keys and seals belong to somebody who doesn't exist. And
`Home` goes into the household's save: "There is never a delivery without its egg, nor an egg without its delivery" (section 6).

**2. Two inputs,** both in the ontology already. Neither lets anybody ask for a certain child.

| Input | What it does | Components of it |
| --- | --- | --- |
| `ApprovalArrives` with the pairing, their seal **and our own** | The table has a row for just that: what "brings our own seal back" is noted as Final, whatever the world knew before. So the household can tell it once everything is settled, and a replay needs no second state | writes `Pairings`, `Settled` |
| `ClaimEgg` (`claimsChild`, `location`) | The egg begins, once. `HomePolicy` is asked for room, and without any it waits | reads those two, writes `Deliveries` |

The creature gets `Identity` (the `childKey`), `Lineage` (both parents, `geneticOrigin`), `Pethood` and `Beginning` = now: a founder's egg has lain there already, a child's hasn't. Starting takes its `Genome` from the pairing
and draws nothing. From there on all is as for a founder. A parent from elsewhere becomes an `Outsider`.

**3. What Python needs for the same lives.** Those two in `receiving.py`, the seal (HMAC-SHA-256 over canonical JSON), and the genome from the pairing where `growing.starting` raises `NotImplementedError` today. Not the rest of
the table: `tools/tests/homes.py` and `app/Friends` hold that. Then one recorded life from a save without a place left: told, claimed in vain, somebody moves out, claimed, claimed again, warmed, hatched, grown.

**4. Here.** `Household` passes on both inputs, and `InGame` alone knows `MorrowFriends`. It saves once, and only then the other phone is told (`sayOnceSaved`).

**Later: being there.** `Meet`, `ThingBrought`, `VisitEvent`, `BondTold`, `VisitEnds`, with `Visits` and `Outsider`, so that our pet feels what the two do, remembers its guest and may come to like it. Then life answers
what `StandInMind` in `Hosting.swift` guesses now, also whether it would have young. Until then an egg can already hatch, but nobody's pet remembers whose it is.

**To be decided:** until `Consent` is an input too, the world doesn't know of a place that `Home` keeps. Somebody else can take it, and then the egg waits. No promise of section 12 is broken by that, so I would leave it.
