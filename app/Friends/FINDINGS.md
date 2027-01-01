# What building the visits found

What `docs/SIMULATION.md` leaves open, contradicts or can't do as it stands, in order of weight. Nothing outside `app/Friends` was changed. What is built
does as the page says. Where the page says nothing, what was done instead is written here, and the page should say it: two versions of the game that
read it differently would come to two different children.

## A. What the page should say

### A1. Which function chance is, and what exactly is drawn (sections 6 and 7)

Without this no two programs breed the same child. The simulation has found it as well (B2 there). Built as in `simulation/numbers.py`: the first 52 bits of the SHA-256
of all parts with U+001F between, plus a half. The parts, from `tools/tests/test_inheritance.py`:

| Drawn | Parts |
| --- | --- |
| which variant of a block | origin, set, block, `which variant` |
| everything else | origin, set, mutation, block, address, target, what is asked |
| ... target | `all of it`, or a channel for a Shift in a sprout, or a coordinate for how far |
| ... what is asked | `whether`, `how far`, `which first`, `by which`, `beside or on` |
| a child's species | origin, `species` |
| luck in a contest | visitKey, number of the event, side |

Set is `First` or `Second`, and names of definitions are without `life:`. `test_contests.py` draws luck in another way (slashes, 64 bits), which is only a model.

### A2. How numbers come out of a draw (section 7)

Each of these could be done in several ways, and the last bit counts: how far is `(2u - 1) x size`. "Between half and all of it, either way" is `size x (x ± 1) / 2` with x = 2u - 1
and its own sign. Going round is `x - floor(x)`, and 0 if that comes to 1. All that falls on one level is added up in the order of the names of the mutations, and a
gene that shows at several addresses in the order of block and address. Nothing of this is on the page.

### A3. What is added: two readings (section 7, 2.)

- "All look at the block as it was received", and a copy "is the same". As received, or as it is after Shift and Move? `breeding.py` copies what has shifted already. So does this.
- "They come in the order of a draw": are copied *genes* in that order as well? `breeding.py` adds them first and without one. `test_inheritance.py` has a draw for them. Built is
  one order for all. It only matters when a block is nearly full.
- `additionsPerPassing` counts sprouts only. The page says "one that would go past", without saying of what.

### A4. Nobody asks whether an offer is the guest's own (section 12)

By the table an offer counts if it names the visit. So a changed app could make one for somebody else's pet, in a home it doesn't live in, or under a key that looks like ours. `homes.py` has no such liar.
Built: an offer and a yes to an open offer count for nothing unless parent, home and world are those of the guest, and its key begins with that home's. The table should have a row for it.

### A5. Two copies of one world (section 12)

"They can meet, but not pair." Nothing on the page holds that: their two pets can be unrelated, and then the table pairs them. Both sides would have the same home, and who is who in it couldn't be told.
Built: two of one `worldKey` never pair.

### A6. Who writes an event down (sections 8 and 12)

"What both agree happened gets to each world", numbered. Nobody says who gives the numbers when both pets want something at once, or who says when it began. Built (`Doings.swift`): the First gives all numbers, of events and of things.
If both ask at once the First's goes first. Each says how it ended for its own pet, and it was Completed if it was for both. It lasted as long as the shorter says. The Second works out the same event by itself and takes it only if it
is the same letter for letter. No trust is needed for that, and at worst the last event is known to the First alone, as the page allows.

### A7. A visit in which the phones lose each other for a moment (section 12)

"`VisitEnds`: the players parted, or the phones lost each other." Taken by the word, a visit would be over each time somebody gets a message. Built: a visit goes on for two minutes, as long as both apps go on in the same run.
What is said has numbers, and is told again once they are back. So a message is never lost *within* a visit. When the two minutes are over, or an app ended, the page holds as it stands.

### A8. Homes, and the worlds they are in (section 12)

- A home says again "every yes that it ever gave the other *home*". A friend with a cottage and the wilds who comes with a pet from the other one doesn't hear of their egg. Built as it stands, but it should be by *world*.
- `BondTold` is said "of every two of the two homes". Nowhere is it saved in which home a partner lives, and it can move. Built: by world.

### A9. What of a genome can be read safely (section 12)

"If such a block would have to be chosen for a body to grow, a genome can't be read safely." A phone that lacks a block altogether can't know whether anything grows from it. But one of the two always knows: whoever brings it.
Built: who would have to write something as unknown in a block that bodies grow from makes no offer. And an unknown in a block we know bodies grow from makes a genome unreadable.

### A10. "As far back as is known" (section 12)

An `Introduction` brings all ancestors there are. After twenty generations in a large circle of friends that is no message any more. Built: eight generations, and nobody takes more than 600. For kinship two are enough.

### A11. What the seal is made of (section 12)

"Nothing written that says no more than leaving it out would" leaves open what that is. Here: `mirrored`, `disputed` and `hasDied` when false, `rolled` at 0, and lists with nothing in them. Names are without `life:`. For a seal it makes
no difference to anybody else, because only who made it checks it. But it may never change, or a home no longer knows its own yes: that belongs on the page, with an example to compare with.

### A12. Small things

- **No rules in common.** "Two can play but not pair." `commonRules` is required all the same. Built: the older of the two newest, and nothing is offered.
- **Which version the rules are.** No file says so. `golden.py` takes the samples for version 1, as the stories do.
- **The same `Meet` in two homes.** A `Meet` has `happensIn`, which only life can know. It isn't in `Meet` here.
- **Two offers in one second.** Of several of one home the one with the higher `secondsIn` counts. Who takes a yes back and says it again at once has two with the same. Then the one that
  arrives last counts, which over one connection is the right one. A number would be surer than a second.
- **Where an egg comes from.** A home that had forgotten its egg's parents gets the egg by its seal, and by the table learns nothing of who they are. But of whoever lives here all of it
  is known, and a grown child whose grandparents nobody knows could never have young. So claiming takes in the lineages that are in the pairing. `homes.py` doesn't have that.
- **Two of one home.** "One offer from each parent, and one approval" isn't built. Rules Game 8 and 9 stand against it.

## B. What was found out

### B1. Addresses grow without end

A new address holds the whole address it was made from, with a whole genetic origin before it. After a hundred generations some have been copied from copies twelve times, and are 850 letters long with the short keys of the tests. With
keys from true chance, which are longer, it will be two to three thousand (reckoned, not tried). A pairing goes from 68 KB to 363 KB, mostly for that, and each is kept for good. Nothing breaks. But "origin / set / mutation / print of the source's address" would be as
unique, and always be short. It can only be changed before the first release.

### B2. Swift 6.4.4 and `Codable`

`public var a: Int?, b: Int` on one line, in a type whose `Codable` is made by the compiler, doesn't compile: "return from initializer without initializing all stored properties". `let` is fine, and so is an optional as the last. In this package each optional
`var` that is saved has a line of its own. This is another one than what was seen with `UUID` on a Mac.

### B3. Tests in release on Windows

`swift test -c release` builds and then finds no test at all, and says so only in a warning. With `-Xswiftc -O` they run as fast and are found.
Either way the build leaves copies of the resources in the package's own folder. `.gitignore` keeps them out.

### B4. What the table and the model hold

Nothing was wrong in the table. 200,000 stories of `homes.py` came to the same here at every single boundary (2,000 of them are in the tests), and so did all 400 of `test_partners.py`. Over a million
`homes.py` and this count the same of everything, down to the last egg (`LIKE_THE_MODEL=1`).
