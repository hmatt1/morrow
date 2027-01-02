# Life

The simulation for the phone: no screen, and none of Apple's frameworks. It lives **the same lives** as `simulation/` in Python, to the last bit of
every number. A rule is decided in the ontology and in `docs/SIMULATION.md`, then done in Python, and then here.

It names no state, no thing, no action and no place. All of those come from `rules.json`, which `morrow-ontology export` writes. What is named in
code is what Python names as well: the systems, the components, and the kinds of definitions.

## What is where

| Where | What | In Python |
| --- | --- | --- |
| `Sources/Living/Household.swift` | **Begin here.** What the game holds in its hand: a world, its diaries, wishes and receipts, a save. `Shown` is what there is to see | `players.py`, App |
| `Answers.swift` | What one can do right now and why not, what came of it, and things moved by hand | nothing: only for showing |
| `Looks.swift` | How somebody looks, and how they looked at each age | nothing yet: Portraying isn't built |
| `Stepper.swift` | The seconds at which something can begin or end, and the order of the systems | `stepper.py` |
| `Receiving.swift`, `Acting.swift` | Inputs; Starting and Resolving | `receiving.py`, `acting.py` |
| `Friends.swift`, `Told.swift` | What comes of another phone: an egg and its family; how that is held, and the seal | `friends.py`, `sealing.py` |
| `Guesting.swift` | What our pet would do with a guest, by the rules it decides by at home. It only looks | nothing: no life goes by it until both phones have agreed |
| `Visits.swift` | A visit: who comes, what the two share and did, how it is played here, and bonds between two homes | `visiting.py`, and of `acting.py` and `feeling.py` what is played |
| `Feeling.swift` | Surrounding, Physiology, Wearing | `feeling.py` |
| `Choosing.swift` | Deciding | `choosing.py` |
| `Learning.swift` | Learning | `learning.py` |
| `Growing.swift` | Genes, bodies, Development, Committing, Hatching | `growing.py` |
| `Ailing.swift` | Sickening, Aging, Dying | `ailing.py` |
| `Look.swift` | What is asked of a world: quantities, tests, factors, expectations | `world.py`, the hand of a system |
| `World.swift`, `Memory.swift` | How a world is held in memory. This is the one thing that is built otherwise than in Python: see Speed | `world.py` |
| `Saving.swift`, `Loading.swift` | A world as text, and back | `world.py` |
| `Unfamiliar.swift` | What becomes of a pet when the rules around it change (SIMULATION.md, section 14) | nothing yet |
| `Book.swift`, `Rules.swift` | Reads the export, the only place that knows its form; and makes it ready | `book.py`, `rules.py` |
| `Diary.swift`, `Marks.swift` | The days of a pet in words, and what is only true of this one. All of them come from `texts.json` | `diary.py`, `marks.py` |
| `Numbers.swift`, `JSON.swift` | Arithmetic and chance that are the same everywhere; reading and writing | `numbers.py` |
| `Golden.swift` | Lives a recorded life again and says where it comes out otherwise | `golden.py` |
| `Sources/Definitions` | The files it is lived by, all written by `tools/export_rules.py` | |
| `Sources/lived` | The same from the command line, to compare and to measure | |
| `InGame/` | **Fills `Life` of `app/Core`** with a household (`Lived`). A package of its own, so that life itself never needs anything of the app | |
| `InGame/Sources/LivingAmongFriends` | Between a life and `app/Friends`: who meets a guest, the `Home` of this world, and what life is told of an egg | |
| `InGame/Sources/Playing` | Somebody who plays, without a screen: for tests, and for `app/tools/game.mjs <folder> life` | |

## Which Python it follows

| Commit | What of it | Here |
| --- | --- | --- |
| `69c29e3` | The first simulation, and its three golden lives | the same |
| `689cba1` | The same simulation with a later ontology | was the same. Its recorded lives have given way to those of `36a1460` |
| `36a1460` on branch `simulation` | Entry 2 of `simulation/CHANGES.md`, the ten decisions of `alive.md` | was the same, and has given way to `920c346` |
| `920c346` on branch `simulation` | Entry 3: the ten countries, lines of founders, calling, and one order of lists | was the same, and has given way to `984224a` |
| `984224a` on `main` and `simulation` | Entry 4: an egg in the grass, and another after a goodbye; the newborns of all lines | was the same, and has given way to `13fc4c8` |
| `13fc4c8` on `game` | Entries 9 and 10: customs, tastes and the diary's marks; things moved by hand, and a blanket that comes off | **the same:** every life in `Tests/LivingTests/Golden`, and the seven golden lives of that commit that need no friend |
| the same commit | Entry 5: an egg from a friend | **the same:** `egg-from-a-friend`, also as a golden life of that commit |
| after `f306c62` on `game` | Entries 12 to 14: the blanket is fetched, who is who in the diary; an egg is opened by tapping it; a friend's egg has lain somewhere, too. But for the last one, nothing of life itself had to change here, only the diary | **the same:** all 58 lives, recorded anew |
| `a7e7c46` on `main` | Entries 6, 7, 8 and 11: visits, how they are played, bonds between two homes, somebody taken for dead who comes | written after Python line by line, with `a-friend-comes` and `partners-elsewhere` to hold it to. **The same,** to the last bit, at the first try. Two who are looked after do something together in 7 of 8 visits of ten minutes in the morning (`whatComesOfAVisit`) |
| after `e29b5c7` on `game` | Entries 15 to 19: a call carries and is answered from anywhere, one goes along, also to another country; what was only watched is kept no longer than it can teach something. Entries 16 and 19 are data | **the same:** all 58 lives, recorded anew, and the eight golden lives that need no visit. The diary's `{spot}` and the marks that go by it came after that, with the life `tapped` to hold them to: **the same,** too, and so are all 71 recorded lives |
| after `4aefef2` on `main` | Entries 20 to 22: what two do on a visit is short, and then they rest; a nest only after a game on that very visit; a call gets through what a pet still lives through of one | written after Python line by line, with the life `called-on-a-visit` to hold the last to it. **Not lived yet** |

To take a change over: read what changed in `simulation/`, and do the same in the file beside it in the table above. Then

    uv run python app/Life/tools/export_rules.py        # the definitions anew
    uv run python app/Life/tools/golden.py write        # Python lives all of them anew. Takes some minutes
    uv run python app/Life/tools/golden.py diary
    swift test --package-path app/Life

If a life comes out otherwise, `golden.py steps` and `lived --steps` find the second, and `golden.py differ` finds the number.

**The files here are those of the ontology and the `simulation/` beside them.** The definitions are the export and nothing but that.

## How "the same" is known

A recorded life is what a world began with (or a save to go on from), every input, and at chosen seconds a SHA-256 of the whole save as text. That
text has everybody with all they have, and each number with all its digits, letter for letter as Python writes it. So one print that is equal says
that everything is.

- **62 lives** are in `Golden/`: an egg that somebody finds and holds, one that nobody comes for, one that is turned away from a full home, and another one after a goodbye; each of the ten countries and
  the cottage, one, two, three and eight pets, illness, hunger until death, storms, two weeks without
  anybody, a whole life of 190 days, 25 of the ontology's stories from their saves on, one with a player who teaches it something, one in which it gets to know when
  somebody comes and then waits in vain, four with somebody who calls it and asks for what there is only in that country, and one in which a player asks for everything there is to ask for, one that is tapped on two spots for nine days, three in which somebody moves things by hand as it comes, one in which the egg of a friend comes, and three with visits: a friend comes to play, partners live in two homes, and somebody calls while there is something of a visit to live through.
- Each is lived twice in the tests: in one go, and saved and opened again at up to nine seconds in between.
- **The diaries** of sixteen of them are compared word for word, also across saves.
- **The arithmetic** is compared with 2717 numbers of Python's, by their bits.

In a debug build the tests leave out the eight longest lives, unless `ALL_LIVES` is set, and on Windows a release build finds no tests at all. `lived` in
release lives all 62:

    swift run -c release --package-path app/Life lived Sources/Definitions/Resources/rules.json Tests/LivingTests/Golden/*.json

(without `numbers.json` and `*.diary.json`, which are no lives).

## Speed

On a Ryzen 9 9950X that others were using at the same time. Nothing was measured on a phone.

| | One pet | Three pets |
| --- | --- | --- |
| A second, and all there is to see then | 0.1 ms | 0.5 ms |
| A week away, after a month of life | 0.23 s (0.16 s before entries 9 and 10) | 0.76 s. Eight in the two places of the cottage: 13 s |
| Three days ahead, hour by hour, for the widget | 0.12 s | 1.2 s |

Eight take so much longer because everybody keeps what they saw everybody else do in the same place (`Experiences`). That grows with the square of how many they are: it is 16 of the 19 MB of their save, and 2.6 of 3.7 with three.

These are the best of several runs, and were measured while every core was busy. `lived rules.json <life.json> --app 30` measures them again, for a life that begins as a save. The definitions are ready in 6 to 30 ms, once. Python takes about 0.9 s for a
day of one pet.

It is fast because of how things are held and not because anything is left out: names are numbers, tests and factors are flat rows, and what is hot of
a pet is in plain memory with one owner (`Memory.swift`). **Whoever touches that memory has to free it there, and nobody may keep a pointer into a list
that can grow.** That went wrong once, and only showed after 98 days of one life. So `a-whole-life` stays among the tests.

## On a phone

Measured on this PC in processor time. A phone is some times slower, and nobody has measured there.

| | In memory | Save | Written | Read |
| --- | --- | --- | --- | --- |
| One pet, day 10 / 60 / 160 | 0.5 / 2.4 / 5.7 MB | 0.4 / 0.9 / 1.4 MB | 3 / 10 / 19 ms | 6 / 22 / 44 ms |
| Four pets, day 10 / 60 / 160 | 5.8 / 8.1 / 12.3 MB | 6.2 / 6.7 / 6.5 MB | 55 / 63 / 66 ms | 97 / 111 / 123 ms |

- **Stack.** Threads beside the main one have 512 KB on a phone. Living, looking ahead, saving, loading and a whole year need 16 to 56 KB, in debug and optimized. All tests here pass with 128 KB, and one of them always
  lives in a thread with 256 KB.
- **The app's own core needs more than that in debug.** A scene with a grown creature takes 532 KB there, so its tests overflow the stack of such a thread (`c00000fd` here with 512 KB, 93 of 93 with 1 MB). That is what
  crashes on the Mac. Optimized all of them pass with 320 KB and not with 256. So test `app/Core` with `-Xswiftc -O`, as the others are. The largest frames are in `app/Beasts`: `Beast.bring` has 181 KB.
- **Where a week goes.** A third of it went to those who only look on: the diary asked for the words of every trait after every step. Now they look when something can have changed, and the same week of four pets takes 0.80 s instead of 0.97. What is left is life itself: Learning
  a third, Deciding a third, and a fifth of all is Swift counting who holds what. There is more to be had there.
- **Memory** still grows by 35 KB a day, because what is gone keeps its id and kind for good (simulation/FINDINGS.md, B). It was 50.

**Not done yet,** and known from reading the code only:

- **Broken saves.** The file has a check for all of it, so a cut or a changed byte is noticed there (`Save.Trouble.notWhole`). That it never crashes has not been tried at random, neither on the file nor on a world inside of it.
- **A save of another version** is put aside, newer or older, and a new game begins (`Save.version`, app/Core). Nothing has been released, so nobody carries anything over.
- **Clocks.** Nobody asks before a long absence (FINDINGS.md, C4). So a clock that is three years ahead for a minute makes a creature three years older for good, and once it is right again life stands still for three years.
- **Summer time** begins for it when the app is opened the next time, and not in its night. And `TimeZone.current` is asked once as a life is opened: whoever flies while the app is asleep keeps the old time until it is started anew.

## Saves

`Household.saved` is one text: the world as Python writes it, diaries, looks of each age, wishes that wait, receipts, and `form`. Whoever changes how it is written raises `Household.form` and, in
app/Core, `Save.version`: a save of another one isn't read but put aside. What nobody knows here is kept whole in `Unfamiliar`, as section 14 has it.

## In the app

    Keeper(Lived(now: now))                   somebody new
    try Lived(saved: bytes)                   and again. Throws the game's own `Save.Trouble` if it can't be read

- **It begins with an egg.** `Lived(now:)` asks `Found` in a world's first second and nothing else. Life draws in which of the ten countries the egg lies and who is in it, and a second later whoever plays is there,
  with the few things of `start.json`. `Seen.goesOn(in:parted:)` says which country to open. The egg is a day old and waits for somebody to tap it: `Act.tapEgg`, twelve times. `howWell` is how many twelfths that was, so that several taps within a second are one wish. How far it is open is told by
  `State_Incubation`, which is no visible state: of an egg the household shows whatever its hatching waits for. Where its cracks are only the game knows (`Kept.cracks`).
- **And after a goodbye there is another.** `Encounter.act(.part)` asks for it (`Request.finds`) if nobody is left. It may lie in another country, and the game goes there. Whoever still has somebody finds nothing.
- **After a long absence** `Keeper.catchUp` lives it a day at a time. That comes to the very same, and others can ask something in between.
- **Ahead:** a copy lives on for three days (`Keeper.ahead`). Lives are values: whoever goes on gets a household of its own.
- **Things:** a request can name the kind (`thing`) or the very one (`which`). Without `which` life takes the one its pet loves most, one that lies where
  it is, or a new one. A new one is there one second later, and the act begins then.
- **Beforehand:** `Being.offers` has every act one could do with it at this moment, each with every kind of thing that is good for it. `end` says that it would be declined or fail, `why` for what reason, in names of the ontology. Without an `end`
  it can be done, and a `why` says that there is no use in it: it is asleep and sees no sign, it has that blanket already, it isn't cold. `makesSense` is both. It goes by the very tests by which life then decides, and a test asks for everything
  that is offered and holds it to its word. An act that isn't there, such as warming somebody who has hatched, can't be done at all.
- **Afterwards:** `Seen.answers` has every request by its ticket from its second on, and for a minute after it was over: the activity it became, how it ended and why, what it has done to somebody so far (`came`), what they have learned (`learned`:
  that an apple fills, that you calm them, that lying down when a hand goes up is praised), until when it goes on doing them good, and what anybody has done since with a thing that was laid down (`did`). `isSeen`: that state can be seen.
- **Moved by hand:** `Request.lifts`, `lays` and `gives` move any thing. In the hand it is held by `Seen.caretaker`, and nobody else can use it. One hand has one thing: what was in it is laid down where it is. A place is meant by its kind in the
  country the thing is in, and of several the nearest. Whoever was busy with the thing stops, and whoever sits in it is carried along. Whoever goes lays it down. A ball that is thrown is `lays` where it lands, or `playCatch` with `which` if they play.
- **Who has the blanket:** `Being.wrapped` says so, and `heldBy` says the same. It comes off as soon as it isn't held any more: a hand takes it, half an hour is over, or the pet begins something for which it has to get out of it. When it is warm
  enough it does `Action_PutOff` of its own accord.
- **What a hand does is noticed** in that very second (section 8, By hand). So ask for `lays` with the second in which the thing lands. What the hand did is an event in a life and in the diary, and no `Outcome`: `Seen.answers` has it.
- **How soon:** a request keeps its second. `Keeper.soon` lives that second at once, and `Being.next` is what somebody has made up their mind to do, a second before they do it (section 6) or for as long as they take to get there.
- **What is done with it** is only its `activity` if that takes its hands. Whoever is praised, or sees a raised hand, goes on with their own.
- **Days:** one `Experience` a day, with all lines of the diary. What the diary has no words for stays out of it.
- **Coming and going.** Whoever plays is there from a world's first second. `comes` puts them where one comes into that country, `goes` takes them out of it, and whatever they were doing ends. While they are
  there with idle hands they look on, which is a little company; the household asks for that by itself. Whoever does something without having come has come. And when a save is opened in which somebody is
  still there, the app had been closed from outside, and they go in its first second. A copy (`isCopy`) goes on with them there. So ask for `goes` before looking ahead.
- **What a country needs to know:** `seen.level("Signal_Rain", in: place)` is how much of a signal there is, 0 to 1, wherever it comes from: the hour or the year (`cycles`), what goes on by itself
  (`happenings`, each with its place, when it ends, and what it `gives`), or what stands there (`heard`, by place). Without a place it is the most there is in any. Nests, berries and toys are `things`, each
  with what can be seen of it (`states`).
- **Calling and a country's own word.** `Action_Call` reaches the one it is for, wherever they are in that country, and moves nobody. It comes, or turns its head, or does first the one and then the other. Who comes from another place has that as its `next` from the moment it makes up its mind; the game lets it set off then. What a country `callsUp` is granted only where that is the country they live in:
  the player stands where the pet is, or else in the nearest place that has it, because there is no wind in a den. Another country's word comes back as `Failed`. `Lived.callsUp(in:)` says which it is,
  and a test holds the words of the app against it.
- `Being.line` is the name of a founder's line, such as `Line_Umber`.
- **An egg from a friend.** The app gives life one message, and everything else follows:

      let visitor = try Visitor(await keeper.introduces(pet)!)       who of ours meets the guest: `visitor.pet` is what `Hosting` asks for
      let home = visitor.home(kept?.home, at: clock)                 the `Home` of this very world. It has the world's key and secret, and nobody else may draw any
      try await keeper.tell(home.tells(of: egg)!, friends: after.line())   life has it, and `Dealings` no longer: one step

  Then save, and it lies where eggs are found in that country, and is a `Being` like any other. The same message can be told as often as one likes, also after a crash. If there is no room its key is in `Seen.awaited`, and it is asked for again as
  somebody comes. What this version can't read throws, and can be told again after an update. How it will look is there before it is: `Keeper.form(ofChild:)`. Thought out in [VISITS.md](VISITS.md), and built after app/Friends/LIFE.md.

- **A visit.** Everything that came of it is told one after the other, each once it has happened:

      await keeper.tell(all: hosting.takeTells().map(\.told), friends: kept.line())      who came, what they shared and did, and that it is over

  Nobody outside knows an id: ours is told by its key, what we share by its kind, and `Household.tell` puts in who and what that is, and where. The pet lives through it a little later than it was seen, one thing after another
  (section 12, When it is played). Meanwhile it has no `Being.activity`, and none of it is among `Seen.outcomes`: it would be shown twice. But it hears a call, and if it answers, that is its `next` and its `activity` as ever. Who comes from elsewhere is no `Being`, and `Seen.family` doesn't have them yet.

- **Its mind during a visit** is `Keeper.mind(of:with:)`, by the key of the guest, as soon as the `Meet` is lived. It goes through the same candidates as at home with the guest among them, drawn by the same needs, memories and
  luck, and wants something with them only if that comes out on top; what it lets them do goes by the same `declinedWhen`. As long as it is on its way to something, answers a call, or has only just done something with them, it wants nothing of them. What whoever plays has in their hand counts for what they can ask of the two. `LivedMind` hands that to `Hosting`. Partners at home go along in `introduces` (`bonds`), because `Home` counts them.

**To see it live, without a phone:**

    node app/tools/game.mjs <folder> life 14 5            two weeks with somebody who plays: pictures, all that is said and done, the pages
    node app/tools/game.mjs <folder> life 14 8 2-8        nobody comes from the second day to the eighth
    node app/tools/game.mjs <folder> life 185 8 3+148     somebody sees to it meanwhile, and then it is old

**Tests of `InGame`** grow real bodies. Without optimizing that takes eight minutes, and with it half of one:

    swift test --package-path app/Life/InGame -Xswiftc -O
