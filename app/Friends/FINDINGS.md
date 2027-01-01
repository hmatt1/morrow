# What building the visits found

What `docs/SIMULATION.md` left open, and what was decided. Everything in A is on the page by now, in sections 7 and 12, and in the models beside it (`tools/tests/homes.py`, `breeding.py`).

## A. Settled

| | What | What holds | Where |
| --- | --- | --- | --- |
| A1 | Which function chance is, and what exactly is drawn | The first 52 bits of the SHA-256 of all parts with U+001F between, plus a half. A table of the parts, and numbers to compare with | 7 |
| A2 | How numbers come out of a draw | How far, half to all of it, going round, and in which order is added up | 7 |
| A3 | What is added | A copy is of its source after Shift and Move. Copied genes are in the one order with everything else. `additionsPerPassing` counts sprouts alone | 7 |
| A4 | An offer for somebody else's pet | Counts for nothing, and so does a yes to ours with one. Two rows of the table | 12 |
| A5 | Two copies of one world | Never pair. A row of the table | 12 |
| A6 | Who writes an event down | The First gives all numbers; the Second works out the same and takes nothing else | 12 |
| A7 | Lost for a moment | The visit goes on for two minutes, as long as both apps go on in their run | 12 |
| A8 | Homes, and the worlds they are in | Every yes is said again by world, and so is what is between partners | 12 |
| A9 | What of a genome can be read | Who would have to write something as unknown in a block that bodies grow from makes no offer | 12 |
| A10 | How far back a guest is introduced | Eight generations, and at most 600 people | 12 |
| A11 | What the seal is made of | What is left out, and a seal to compare with. It may never change | 12 |
| A12 | Small things | No rules in common: the older of the two newest. Two offers in one second: the one that arrives last. Claiming an egg learns the lineages in the pairing | 12 |

Still open of A12: no file says which version the rules are (`golden.py` takes the samples for version 1), and "two of one home" isn't built, because rules Game 8 and 9 stand against it.

## B. What was found out

### B1. Addresses grew without end, and don't any more

A new address held the whole address it was made from, with a genetic origin before it. Now it is a print of the same things: 32 letters in any generation. In a circle of ten friends:

| A pairing after | 10 generations | 100 | 300 |
| --- | --- | --- | --- |
| Before | 100 KB | 367 KB | 608 KB |
| Now | 100 KB | 141 KB | 191 KB |

What growth is left is that of bodies, which have more parts by then. Nothing is lost by it: what came about separately never shares an address (128 bits of SHA-256), both phones come to the same letters, and
kinship never looked at addresses. But an address no longer says where it came from; `copiedFrom` still does, for one step. It can only be changed before the first release.

### B2. Swift 6.4.4 and `Codable`

`public var a: Int?, b: Int` on one line, in a type whose `Codable` is made by the compiler, doesn't compile: "return from initializer without initializing all stored properties". `let` is fine, and so is an optional as the last. In this package each optional
`var` that is saved has a line of its own. This is another one than what was seen with `UUID` on a Mac.

### B3. Tests in release on Windows

`swift test -c release` builds and then finds no test at all, and says so only in a warning. With `-Xswiftc -O` they run as fast and are found.
Either way the build leaves copies of the resources in the package's own folder. `.gitignore` keeps them out.

### B4. What the table and the model hold

Over a million stories `homes.py` and this count the same of everything, down to the last egg, and nothing went wrong in any: 814,772 apps died, 468,935 eggs came, 7,333 times both had agreed and then no phone was left that knew.

### B5. What only came out when the whole app side ran

- Two pets that ask at once had both "been turned down" on the Second's screen. Nobody had said no.
- After an egg the two went on playing within a second, and nobody could have read that there was one.
- `@ObservationIgnored` takes one variable a line.
- A ball that lies beside three signs is a fourth one.

### B6. What the first two simulators and the pictures showed

- **They never looked at the same time.** The second simulator took five minutes to start, and a friend is waited for for five. Nothing was wrong with the radio: on the same Mac the test over real Bonjour passed.
- **A listener or browser that fails was never begun again,** also on a phone. Now that is tried every two seconds for as long as anybody is looked for.
- **Two orders in one picture** make a creature run to and fro: whoever moves the guest gives it one.
- **A large guest beside ours hides it,** and is broader than the picture. So it stands behind, looks at us, and ours plays before it. A race with it goes away from us and back.
- **Who longs looks out over the land,** whatever else it is told to look at. So a guest who looks back doesn't long yet.
- **Two signs alike in a row** confuse whoever compares them with another phone. Now there are three different ones, and 3,360 rows instead of 4,096. In a full room with six phones to be seen at once two rows are the same once in
  224 times, before it was once in 273; then the wrong touch meets nobody. The messages have version 2 since then, so an older build hears that it is older and never shows other signs.

## C. For the page: what a visit does in a life

L1 to L5 of LIFE.md are decided. This is the text as it is to stand in `docs/SIMULATION.md`, section 12, in the first list, right after the point "What is played is `Visits.playing`". Nothing there has to go for it.

```markdown
- **When it is played.** An event is told once it is over on both phones, and each world lives through it then. At a boundary, after Receiving, and as long as nothing is `playing`,
  Resolving takes the next: of the visits by their `serial`, the first whose event number `eventsPlayed` + 1 is here, with what it was done with. It is an activity from now for
  `lastedSeconds`. One that was Declined or Failed, or lasted 0 seconds, is an ended `Occurrence` at once, and the next is looked at in the same boundary. Nothing is asked again that both
  phones have asked: no `onlyWhen`, no `declinedWhen`, no chance, and no duration is drawn.
  - **What our pet is doing ends as it begins,** Interrupted or Completed as if an action with `occupiesOther` began. While something is `playing` Deciding writes no intent for it.
  - **Our pet has died:** the event counts as played, and is an `Occurrence` that was Interrupted, without a `startSecond`. If it dies in the middle, it ends right there. An emergency goes on beside it.
  - **Nobody else has a part in it.** Our pet gets what the action emits to its role, and our own thing what it emits to Thing. What goes to Bystanders or a Place is given to nobody, and
    whoever else lives here notices nothing of it.
  - **The guest is nowhere.** Where the place of a participant is asked for, it is that of our pet.
- **Together on a visit** is together as at home, and is written by Learning in the same way. A bond that an event comes to (`bondTurns`) is written as the event is over, and never as it
  begins. It ends by time once `bondsKeptDays` have gone by, at the first step whose end is that second or later, in every world by the same rule,
  and never once one of the two is known to have died.
```

What followed from that in here: `Home` and `tools/tests/test_partners.py` ended a bond only after more than `bondsKeptDays`; now after exactly so many, as `learning.py` has it. What was L5 isn't for the page, since it says nothing
of `Home`: it goes on keeping bonds of its own until `Home.says` can read them from the world, and is told of time together (`home.together`). That stands in LIFE.md.

## D. For app/Beasts

Romp, tumble, chase and race are acted out by app/Beasts, on a visit as at home. `VisitStage` only says where the two stand as it begins, where a race ends (`Cue.spot`) and for how much longer it goes on (`Cue.left`), and how one looks at it.
Drawn with Umber, Whisk and Eddy beside Pip, one of them isn't hidden for long in any, but for this:

- **`Action_ChaseTogether` with somebody large.** Both push the same ball, each round the place where it stood. Somebody as large as Umber then stands over it, and for seconds neither ball nor the small one is to be seen. On a visit the large one is
  therefore only sent after the ball from behind (`VisitStage`, `if small`), and doesn't push it. At home two of such different size would still hide each other. What is missing: who is much larger than `other` waits until the small one has pushed,
  and comes to the ball from the side away from `spot`, where the one who looks is.
- **`Action_Race` with somebody large** runs across the picture, with ours in the nearer lane. Away from us and back, as with everybody else, somebody who needs so much room to turn comes across the other lane, and ours is behind it at the end.
- **Who wins a race** isn't known before it is over (`didBetter` is worked out then), so `Performance.won` stays nil and both come in together. Who it was one sees right after, on the stage.
