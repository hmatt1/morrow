# What living the same lives again has found

Where Python and the page say two things, Python was followed. Names such as `FINDINGS:held` in the code are those of `simulation/FINDINGS.md`,
and the ones below are from here.

## A. In Python

What was found before is settled: a pet that remembered something elsewhere couldn't go on from a save, `rolled` and where a sprout starts got lost, and rain had no words (`36a1460`); whoever was turned away from a full
home ended the world, it got weary of birthdays, what was used up at the start stayed half there, and stories said 0 where 0.0 was meant (`920c346`).

### A1. Who has no name yet is "another" (`no-name-yet`)

Python's diary calls whoever has no name "another", also the one whose diary it is: "Another is there. It is very new." Here that one is "somebody", as on the
pages of the app. Every recorded life gives its pets names, so nothing differs there.

### A2. A story leaves out that nobody takes part

A happening that goes on already as a story begins (`giant`, `lanterns`) has no `participants` there, and Python writes it back without. A world that was lived always has the field, if empty. `tools/golden.py` fills it in. No life goes by it.

### A3. A world forgets which line a founder is of

It is drawn in the second in which somebody begins, for that second, and nothing saves it. The app wants to show it, so here the household keeps it beside the world (`lines`). It belongs into `Lineage`.

### A4. What is taken off somebody goes on warming them (`taken-off`)

`Action_WrapUp` leaves `Signal_Cover` behind for half an hour, and an after-effect only ends by its time. So with the blanket off (`MoveThing`) it stayed as warm. Here `Receiving` ends what such an act has left behind, in the second in
which its thing is moved by hand to anywhere but that one's own arms. The page would say, of `MoveThing`: "What an action that `moves` ThingToOther left behind on its Other ends when the player takes that thing from them."

### A5. What is in the player's hand can be used by others (`in-hand`)

`heldBy` a caretaker is allowed, and reserves nothing: a pet eats the apple out of the fingers of whoever carries it. Here a thing held by a caretaker is reserved for them, as one is that an exclusive activity names (section 8).
Nothing in any recorded life ever put a thing into a caretaker's hands, so nothing changes there.

Both were tried in Python as well: in `taken_by` (acting.py) a `holder` that is a Caretaker is added to what was found, and `MoveThing` (receiving.py) is followed by `taken_off`. Eight lives of a day, in which 200 and more things are
picked up, laid down, given, worn and taken off at random, are then the same to the last bit, and without the two rules they aren't:

    # acting.py, at the end of taken_by
    holder = (look.t["Whereabouts"][thing] or {}).get("heldBy") if look.h.world.classes.get(thing) == "Thing" else None
    if holder is not None and look.h.world.classes[holder] == "Caretaker":
        found.add(holder)

    # receiving.py, MoveThing: if carry(thing, where) did it, then taken_off(thing, where.get("heldBy"))
    def taken_off(self, thing: int, holder: int | None) -> None:
        def ends(one: dict[str, Any]) -> bool:
            moves, who = self.book[one["action"]]["moves"], one["participants"]
            given = moves is not None and moves["what"] == "ThingToOther" and who.get("thing") == thing
            return given and one["receiver"] == who.get("other") != holder

        every = self.h.singleton("AfterEffects")
        if any(map(ends, every.values())):
            self.h.write("AfterEffects", WORLD, {key: one for key, one in every.items() if not ends(one)})

### A6. It hardly notices what a hand does with things

For whoever writes the rules; nothing of this is built. What they give already: what lies in the same place is in reach, something new is looked at (`NewnessFactor`), and what it likes or hopes for draws it. What they lack:

- **That something is laid down before it is no event.** It decides when it is idle or when a happening, a sign or somebody's act with it begins, and not because of a thing. Of 24 pets that were hungry and had an apple laid before them, 4 to 10
  touched it within a quarter of an hour, by the hour of the day, and at most two within a minute. A thing that the player lays down in its place would have to be something noticed that begins.
- **Newness is that of the thing and never of where it is.** Its own ball or blanket in another place is nothing new, and it finds out only by looking for it where it was.
- **It doesn't mind being robbed.** Taking away what it has, or what it is just eating, ends the activity and nothing else: no signal, no stress, nothing learned about whoever did it.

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
