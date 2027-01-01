# What living the same lives again has found

Where Python and the page say two things, Python was followed. Names such as `FINDINGS:held` in the code are those of `simulation/FINDINGS.md`,
and the ones below are from here.

## A. In Python

**Mended by `36a1460`:** a pet that remembered something elsewhere couldn't go on from a save (A1), a founder's `rolled` and a sprout's own `startingLevel` got lost (A4), and the diary fell back on the
ontology's summary when it rained (A6). Lives that were closed in between are recorded without any help now. The numbers of the others stay as they were.

### A2. Whoever comes to a full home ends the world (`forget`)

Still so in `36a1460`. `receiving.py` turns somebody away with `self.h.world.forget(creature)`, and `World` has no `forget`. So the ninth pet that is founded in a home for eight is
an `AttributeError`. Here it is turned away.

### A3. It gets weary of birthdays (`weary-of-birthdays`)

Weariness is kept by `ActionDefinition`, but whoever has a birthday is the doer of it, and so `Happening_Birthday` is written into that table too. It does
nothing, because nobody chooses a birthday. Copied, or the saves would differ.

### A5. What is used up as something begins stays half there

What is used up at `Start` is gone from the world, but keeps its levels and its place, because `world.left` is cleared before anybody sees to it. No
definition uses up anything at `Start` yet. Copied.

### A6b. Who has no name yet is "another" (`no-name-yet`)

Python's diary calls whoever has no name "another", also the one whose diary it is: "Another is there. It is very new." Here that one is "somebody", as on the
pages of the app. Every recorded life gives its pets names, so nothing differs there.

### A7. The golden lives of the simulation go by the ontology of their own commit

`morrow golden` refuses them beside any other. With that of `36a1460` all three are the same in Swift.

### A8. Stories say 0 where 0.0 is meant

A save made of a story has whole numbers in fields that hold a `double`, and writes them as it got them. So the same life has another text than one that
was lived up to there. `tools/golden.py` makes them what the schema says before it records.

## B. The export

It has everything that was needed, and nothing in it differs from what Python reads.

1. **Order.** The export sorts every list, and the Python that is followed here (`36a1460`) goes through them as they were written. That gives places other ids
   (`opensWith`), and other last bits to every sum and product. In that order no life came out the same. `tools/export_rules.py` writes `orders.json`, which
   says where Python has another order. Since cea7f60 the build puts lists in order as it loads them, and Python reads through it. So with the next golden lives
   `orders.json`, `Book.ordered` and `order` in `export_rules.py` go.
2. **What was missing** (`withheld`, `goesRound`, `isA`, the fields of components and records) is in it since cea7f60.

## C. The border (`app/Core`, Life.swift)

Everything in `Seen` and `Request` is filled by `Lived`. What is still open, for whoever builds the app or decides the rules:

1. **Nobody comes after somebody.** In these rules `Found` is only possible in a world's first second. It is decided (`770e85f`): an egg can be found whenever nobody lives there any more.
   It comes with the joined state.
2. **Five new actions have no picture and no words.** `Action_LookOut`, `Action_LieAbout`, `Action_KeepAway`, `Action_Nap` and `Action_GreetGuest` came with `36a1460`. `Activity.looks` in
   `app/Beasts` doesn't know them, so each is drawn as somebody who stands and looks: also a nap, with open eyes. Nor are they in `words.json`. The nearest there is: LieAbout and Nap as `.nap`,
   GreetGuest as `.greet`, LookOut as `.watch`.
3. **`Action_Call` and a country's own act** aren't in these rules. They get a receipt and an outcome `Failed`, and it doesn't come when it is called. They come with the
   ten countries.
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
9. `Kin.country`, `with` and `says` are nil. They come with moving and with friends.

## D. What neither simulation has

Visits and messages, pairings and children's genomes, expressions, groups. Portraits are kept by the household and not by the world (`Looks.swift`), by what
section 13 says of them, until Python has them. What happens to a living pet under newer rules is only here
(`Unfamiliar.swift`), after section 14, and so there is nothing to compare it with but its own tests.
