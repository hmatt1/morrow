# What living the same lives again has found

Where Python and the page say two things, Python was followed. Names such as `FINDINGS:held` in the code are those of `simulation/FINDINGS.md`,
and the ones below are from here.

## A. In Python

What was found before is settled: a pet that remembered something elsewhere couldn't go on from a save, `rolled` and where a sprout starts got lost, and rain had no words (`36a1460`); whoever was turned away from a full
home ended the world, it got weary of birthdays, what was used up at the start stayed half there, and stories said 0 where 0.0 was meant (`920c346`); whoever has no name yet was "another" in its own diary, a world forgot the line of a founder, a blanket went on
warming whoever it was taken from, and a pet ate out of a player's hand and hardly noticed what that hand laid down (`13fc4c8`).

### A1. What is brought straight into a hand counts as laid down (`brought-into-a-hand`)

The page says of LaysDown: "whenever it isn't in a caretaker's hand then, also as it is added". Python does it for every `AddThing`, also for one with `heldBy` a caretaker. Here it is as in Python. The app never asks for that.

### A2. Whoever is told of loses the line they were founded of (`line-lost`)

`Friends.learn` in `friends.py` writes `Lineage` anew with `descent`, `geneticOrigin` and `disputed` and leaves `ofLine` out. Since `known` has it, `after != known` is always so, and our own pet, which is among the `lineages` of its side, has no line any more as
soon as a friend's egg comes. Section 7 says that the line is kept. **Here it stays**, other than in Python, because what is lost in a save is lost for good. In no recorded life does it make a difference. In Python it takes `after = {**known, "descent": ...}`.

## B. The export

It has everything that is needed, and nothing in it differs from what Python reads. Since `920c346` both go through every list in its order, and `orders.json` is gone.

## C. The border (`app/Core`, Life.swift)

Everything in `Seen` and `Request` is filled by `Lived`. What is still open, for whoever builds the app or decides the rules:

1. **Four and a half minutes with a finger on an egg.** That is what `Influence_BodyHeatOnIncubation` comes to (0.06 a minute, from 0.56 to 0.8), in all ten countries. One can let go and come back, and it says so. Whether it is
   too long for a first minute is for whoever decides the rules, and only takes that one number.
2. **Five actions have no words yet.** `Action_LookOut`, `Action_LieAbout`, `Action_KeepAway`, `Action_Nap` and `Action_GreetGuest` are drawn by now, and aren't in `words.json`.
3. **Places have other names now.** Wind country's water is `PlaceKind_Tarn`, and no longer `PlaceKind_StreamBank`. Added beside the old one in `Place.swift`, `pages.json` and `words.json`. The places of the other nine countries have
   spots in the app, but no words on the pages yet.
4. **A long absence is never asked about (`long-absence`).** A world asks before it crosses more than `longestTrustedAbsence`, because a clock can be wrong (section 6).
   `catchUp` goes a day at a time, so it never comes to that. Nobody dies of what nobody has seen, but a clock that was set wrong for a while makes it older for good.
5. **Rain, thunder, berries, butterflies, minnows and nests** are there in life (`Seen.level`, `Seen.happenings`, `Seen.things`), and no country shows them yet. So it "waits for a
   minnow" where nobody sees one, and gets wet under a clear sky.
6. **Two nights.** Life's daylight is brightest at noon by the phone's clock, and that of the picture goes by the sun of the time zone. In summer and winter they are
   apart by an hour or two.
7. **`close` and `tricks` need a threshold,** and no data has one: what it expects has to be above 0.35 (`Household.plain`). It is only for showing. It
   belongs into data.
8. **Its eggshell** on the page of its days takes the colors of its body as it is now. The blots on it follow what is largest on that body, and so they change while it
   grows. `Life.form(of:at:)` with the second in which it hatched would give the egg that one saw.
9. `Kin.with` and `says` are nil. They come with friends.

## D. What neither simulation has

Visits and messages, pairings and children's genomes, expressions, groups. Portraits are kept by the household and not by the world (`Looks.swift`), by what
section 13 says of them, until Python has them. What happens to a living pet under newer rules is only here
(`Unfamiliar.swift`), after section 14, and so there is nothing to compare it with but its own tests.
