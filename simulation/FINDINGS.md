# What the first simulation found

Two sorts of things are here: what the numbers and rules come to when a pet really lives (A), and where `docs/SIMULATION.md` is unclear,
contradicts itself or can't be built as it stands (B). Each is in order of weight. Nothing in `ontology/`, `docs/` or `tools/` was changed,
and no number was tuned. Where the page was unclear the simplest reading was taken, and the place in the code says `FINDINGS:` and the name
used here.

All of it is for commit 4893c8e. How each number was come to is at the end.

## A. How it lives

### A1. A well-kept pet is never upset, so it hardly learns who comforts it

Twenty lives each of sixty days from the middle of May, when there are most storms (13 in that time):

| | somebody gentle | a cuddler, who also wraps it up every evening |
| --- | --- | --- |
| mean stress | 0.004 | 0.004 |
| how often stress got to 0.2 or more | 11.7 times, nearly always from thunder | the same |
| what holding it took off stress in a day | 0.003 | 0.006 |
| how much comfort it expects of its player | +0.08 | +0.16 |
| ... of its box | +0.57 | +0.54 |
| ... of its blanket | nothing | +0.05 |
| how often it brought something for comfort | never | 15 times |
| mean stress of the calm half and the nervous half by genes | 0.004 and 0.004 | 0.004 and 0.004 |

So ordinary life, with its nights, storms and hours alone, **isn't enough**. In good hands a pet learns that its box comforts it, and hardly that its player does. Only whoever
wraps it up each evening gets to see the blanket brought at all. Strangers couldn't be tried: visits aren't built.

**Why.** Three steady pushes on stress are `Centered`: being full (-0.1 an hour), having company (-0.08) and trusting (-0.03, saturating). They were
meant to settle a pet that is well. But they don't stop at its rest of 0.1. With a half-life of three hours a push of -0.13 an hour moves the
rest by more than half a level, to far below nothing. So stress is pressed against 0 all day, a nervous gene (+0.02 at most) never shows, and by
the page a push that finds its state at the end already teaches nothing. Holding it then speaks for nobody in Comforting. It does speak for
them in Fun, because being held also delights.

**What is left.** Only thunder upsets such a pet, and its player is seldom there just then. What is there is the box. So it learns that the box is
what helps.

**What would help, without changing how strong anything is:** let being full, having company and trusting only work against what is above rest. In data
that is an `onlyWhen` on each of the three influences (energy and company below the middle, stress at or above its rest). Tried in the same lives, without changing the ontology: mean stress is then 0.05 to 0.06, its player is expected to comfort at
+0.63 (gentle) and +0.73 (cuddler), nervous pets are a third more upset than calm ones (0.069 and 0.053), and the cuddler's pet brings something 55 times. Stress got
to 0.35 or more 9 times in sixty days, and not 8. Whether it makes more of them ill wasn't looked at.

### A2. Two promises were tested with meals half as long as the rules allow

A meal is an emergency, and section 8 says that one "takes its longest time, and nothing anybody does ends it sooner". That is four minutes. All the visits in
`tools/tests/test_days.py` feed for one and a half to two and a half. With four minutes the small model there comes to just what the simulation does, and two
promises of NUMBERS.md aren't kept:

| | small model, 2 minutes | small model, 4 minutes | simulation |
| --- | --- | --- | --- |
| a pet that is only ever fed: longing in the morning (its test wants more than 0.4) | 0.45 | 0.38 | 0.38 |
| ... and the company it has had | 0.058 | 0.117 | 0.117 |
| a pet looked in on once a day: hunger when they come | up to 0.77 | 0.24 | 0.39 in the middle, 0.4 or more at 468 of 960 visits |

(The once-a-day player here comes at about eight in the evening and up to an hour and a half sooner or later, the one in the small model at half past seven.) Either a meal may be
stopped, or the tests should feed for as long as the rules do and the numbers be looked at again.

### A3. It looks at its own nests all day

It sniffs at something 204 times a day, and 91% of that is its own nests, of which there are 12 after five days and 34 after thirty. That is a fifth to a quarter of all its time. Three things add up:

1. **Novelty never wears off.** `Investigate` gives Novelty at 1 for the two-hundredth look at the same nest. So it delights every time, and the pet learns
   that looking into things is the best fun there is. An action can only be scaled by how *good* something is expected to be and not by how
   well it is known. The vocabulary lacks that: a factor for confidence, as the temper's curiosity has it.
2. **Each thing is a ticket of its own** (section 10). Every candidate gets its own luck G. So among equals, twelve nests are twelve chances against
   one of hopping, and the more lies about the less else it does. Say on the page: luck is drawn once for each action, and then among those and
   that it could be done with. Taking `noise x ln(how many candidates this action has)` off each of them does just that. Tried: looking into things
   falls from 26% to 6% of its time, and hopping, climbing, hiding and leaning each take about a tenth.
3. **Nothing ends nests.** `Clutter` counts one place, so a home of four places fills up with four times twelve, and a nest never falls apart.

### A4. There is no night

Between ten in the evening and six in the morning it sleeps 36% of the time, and by day 33%. That makes eight hours a day, in about five naps. Tiredness goes from 0.1 to 0.3 in about five hours whatever the light, and then sleep is allowed and about as
attractive as anything else. Daylight takes away 0.03 an hour at most and builds nothing up for the night. So a pet naps around the clock, and a player who
looks in at midnight finds it awake about as often as at noon. For a game in which one watches a creature live this is what one notices
first. Sleep needs something to do with the dark: its appeal scaled by it, or tiredness that builds up faster then.

### A5. It can't be taught a trick

In "raised-hand" its owner raises a hand every afternoon and praises what comes. In 0 of 48 lives would Pip then rather tumble for them than for the stranger. There are three reasons, one behind the other:

- **Nobody feeds it in the story.** After four days it starves and is in distress, after two weeks it trusts nobody at all, and `Drive_Praise` is scaled by trust. So what it has learned pulls at it with 0.
- **With two meals and two hugs a day it is still 0 of 32.** What it does when a hand goes up is what it does all day: of 185 answers in the last week 154 were sniffing at something and 2 were a tumble.
  Its owner is glad, and so sniffing is the trick it learns. This is A3 again.
- **A stranger is more interesting than an owner** (B5). That alone is worth about 0.1 for the stranger, as much as or more than what praise had taught it.

What it learns from praise is right as such: the answer, the sign and who gave it are all there, and its owner is ahead of anybody else in it. In "old-tricks", where the old pet knows its trick to begin with, 5 of 24 lives have it.

### A6. Wiggling all over is how it always is

Delight is 0.69 on average, and it was 0.35 or more for 83% of the time, with every player alike: 80% even with somebody who only comes at weekends. The visible state for joy says nothing when it always shows. And what comes of a player's game is cut off at the end, so a good
throw teaches little that evening. It follows from A3, and gets better with it.

### A7. A starving pet is as lively as any

The warning says "It lies still, and nothing makes it get up." The same day it leaps off boxes and tumbles. No action asks for energy, and low
energy makes nothing less attractive but hopping and paddling a little. Whoever sees both won't believe the warning. An `onlyWhen` on what takes strength would do.

### A8. What upsets the pet of the blanket story is being alone

In the story its medicine at the end adds 0.02 to its stress, since 4893c8e made that a fifth of what it was. Its stress is 0.6 before it, because nobody has
visited since the fifth day. So it does bring its blanket to its owner, but it does so because it is lonely. The story still says that it
was frightened by the medicine. Let a storm come instead, or let its owner keep visiting.

### A9. A pet alone in four places feels a little crowded

`Crowding` is pets for each place, Steep, and so never nothing: one pet in the wilds is pushed by 0.004 an hour. That is a tenth of a level a day, as much
as thunder comes to on an average day of early summer. It changes nothing for anybody at 0 stress, and it will once A1 is settled.

### A10. Whoever wants a partner who has one asks for ever

See B9. With three pets two become partners as soon as they are grown, and the third goes on asking, several times a night.

### What is good

- **Care is enough, and neglect shows.** Nobody with two visits a day, whatever they did on them, had a pet with an illness that can kill. Of ten that were forgotten now and then nine starved for a while, and none died.
  Twenty whole lives (ten with the cuddler from April, ten with somebody gentle from October) lasted 156 to 171 days, and every one ended of old age.
- **Being missed works.** Only on weekends: it longs for somebody half of the time and runs to meet them six times as often as others do.
  A weekend away makes it sulk as they come back, and that is gone on the second day. Five days away are held against them, and made up for by the fourth day of visits.
- **The blanket.** See C. Nobody wrote it, and without the wrapping it never happens. In whole lives with the cuddler 9 of 10 pets brought their blanket, 36 times on average. With somebody who never wraps them none of ten ever did.
- **The days with something in them read well:** a storm, a day without anybody, a belly that has fallen in, somebody back again. It is the good days that are all the same. In 157 days a diary had 70 to 100 different lines, and after about the third week little that is new.

## B. The page

### B1. Arithmetic that is the same everywhere (section 6, `arithmetic`)

"The same life on any machine" can't hold with what the page has: 2^x, a cosine and logarithms come from each system's own library, and these differ in the
last bit. One bit is enough for another choice. And Python's `sum()` has rounded differently since 3.12 than any plain loop. `numbers.py`
has its own three functions from + - * / alone. With them two different Pythons (CPython and PyPy) live the same life to the last bit.

The page should have: these three functions, as steps. That floats are added one by one. And in which order pushes on one state are added: here first those
that go by no signal, by the name of the influence, then exposure by exposure (by signal, then source), and for each by the name of the influence.

### B2. Which function chance is (sections 6 and 7, `chance`)

The page says what a draw depends on and not how it is worked out. Here: SHA-256 of all of it as text with U+001F between, its first 52 bits, plus one half.
So no draw is ever 0 or 1, which -ln(-ln u) couldn't take. Without this on the page no other version can match.

### B3. How a player's hand gets to a pet (sections 6 and 8, `caretakers`)

An action needs all in one place. The pet goes where it likes, and no input says where a caretaker is. Taken literally nearly every feeding in a home with four places has
Failed. Here asking for something brings the caretaker to the Other, and the thing or tool they use as well. The page should say so, or there
should be an input for it.

What follows from a caretaker being somewhere for good: a pet leans against somebody who hasn't been there for a week, and nudges them, and every visit of
the player who only looked leaves them standing there. Creatures should be able to tell whether somebody is there: a caretaker who is away is in no place.

### B4. Whoever is held can't think about hopping (sections 6 and 8, `held`)

ATLAS.md tells how Pip is cuddled and "thinks again about what it wants to do next", and an intent settles a second later. So by the page every cuddle
is over after a second, or the pet hops about in somebody's arms. Here nobody who is the Other of something that `occupiesOther` decides until that is over, and only a
caretaker can take somebody out of what another has begun with them.

### B5. What is curious about what (section 10, `curiosity`)

"curiosity x (1 - its best confidence)" doesn't say whose. Of the action? Then after a few sniffs nothing new ever draws it again, also no new toy. Of who and what takes part? Then a
blanket or a box it has never seen is worth more to a frightened pet than the one that always helped. That is what is built here, and it contradicts two
stories: in "watching" Pip must be more drawn to the box it saw used, and is so in 3 of 24. Counting the action in as
`tools/tests/lives.py` does makes it 16 of 40. In "blanket" it is the same whenever the new blanket is trusted enough to be brought at all.

So the formula is at odds with the stories and not only unclear. What is meant may be: who is in need isn't tempted by the unknown. But scaling curiosity by
what the need leaves (tried: 15 of 40) isn't enough by itself either.

### B6. Nobody would ever finish anything (sections 6 and 10, `noticing-begin`)

"When something it noticed began" it decides again. With two pets in one place each start of the one is something the other notices, and its new
start is noticed in turn: once a second, for ever. Here only what concerns it counts: something done to it, a sign, or a happening that gives something
off. The page should say that, and that going on with what it is doing is one of the things it weighs.

### B7. What ended just now doesn't bore it yet (sections 6, 9 and 10, `weariness`)

Learning writes weariness at the end of the step *after* something ended. Deciding comes before that, at the very boundary. So by the page a pet is never weary of what it
has just done, just when it chooses the next. Here Deciding adds what ended at this boundary. It can, because it reads Occurrences.

### B8. Turned away, and back in a second (section 6, `retry`)

Only after a Failed intent a creature waits. After a Declined one it asks again a second later, and again. Here both wait. Also, the page says "no sooner than
the next whole minute", and `retryAfterSeconds` in the world's rules says 60 seconds: that is not the same, and numbers live in data. Built is the latter.

### B9. What systems are handed (`contracts`)

In debug mode everything undeclared raises, and over days with several pets, illness, sleep and care **nothing was missing**. `GAPS` in `world.py` is empty. Three remarks:

- **Deciding** sees neither that another has a partner nor what another is ill with. So it goes on wanting what is Failed every time, which the page says of kin must not be.
  It needs `Relations` of others.
- **When it is** is in no component. `Clock` has the last boundary; a system of the step needs its end as well. Here the stepper hands it over.
- **Learning** reads StateLevels both as they were and as they are. For others `sees` doesn't say which. It needs both (section 9, Watching).

### B10. Going to somebody, and bringing them something (section 8, `going-to-somebody`)

SnuggleUp "goes to somebody" (`DoerToOther`), but the schema wants all who take part in the same place to start with. Here it can go to whoever is in the same home, as it can go to a
place. How it knows where they are nobody says: it has sightings of things only. Bringing is different: a blanket in the den can't be brought to somebody in the
clearing, because then the two aren't in one place. So in a real home the blanket story can only happen where its parts happen to meet.

### B11. The world's first second (section 6, `first-ids`)

`Found` is only possible in it, and has to say where: in a place that an input of the same second makes, and whose id nobody has seen yet. Here the app
counts on ids being given in order (the home, then its places, and so on). "apple" does the same with a new apple. Either the page says in which order ids are
given, or an input can name what another one brings by its `inputId`.

### B12. Everything that ever was (section 8, Gone)

What is gone "keeps its id and kind for good". Butterflies and minnows come by the dozen: after a life of 168 days there are 53 things and some 3,000 that were, in a save of 1.6 MB. Nearly nobody remembers any of them. A thing
that no memory, trace or occurrence names could go altogether.

### B13. What it remembers of butterflies (sections 8 and 9, `sightings`)

A sighting is only forgotten when a pet looks for the thing in vain. So it would go back to the clearing for each butterfly that flew away before its eyes.
Here it also forgets what it sees is gone from where it is.

### B14. Less skin for who joins (section 7, `joined-share`)

How much there is to share goes by how many parts a body has, and "is settled as the body begins". But a Count counts joined parts as one. So the day two sheets join there is
less skin for both. Here joins don't count for that.

### B15. Smaller things

- **`own-place`**: may a pet wander to where it is? Here only if the action is about what the place offers, as with shelter.
- **Distance costs nothing** in section 10. A pet crosses the home to sniff at a nest and comes back for the ball, all day long. There is no number for it.
- **No way to do nothing.** Something always wins, so a pet that is awake is always busy. A creature that just sits is half of what makes one watch.
- **`cycles`**: "smooth between 0 and 1" is (1 + cos) / 2 here, as in `living.py`, and a year has the days it has.
- **`rounding`**: `apartSecond` is a whole number, and what company makes up for isn't always. Here it is rounded to the nearest. A trace's deadline moves as its learner ages, so it is worked out anew each time.
- **Two orders in one rule.** A system "reads all its inputs before storing anything", and Learning is to credit what it has just added to the traces. For its own that is right. Of others it
  reads the traces from before the step, or the order of pets would count.
- **Thunder wakes nobody**, because sleep dulls noticing and only what is noticed makes one decide. Maybe meant so.
- **"door"** takes for granted that nobody goes anywhere. In 8 of 24 lives Pip slips through just before the door is shut, and is the warmer one.
- **"siblings"** takes that for granted as well. Linnet and Wren both spend 55 to 60% of their time in the den, so neither grows up out in the cold. Kept where they are (tried) Linnet has more
  for the air to carry in 12 of 12 lives, and not in 23 of 48. But Wren has no thick down even then: in that clearing down settles at 0.36, and it only counts from 0.4. So that half of the story can't come about.

## C. How the stories did

With 24 seeds each, the blanket with 200. `inSomeWorld` only asks for some life, so a number below all of them is no fault there.

| Story | What came of it |
| --- | --- |
| blanket | It is soothed by its own blanket more than by one just like it in 200 of 200. It would rather bring that one in 188 of 200. It did so within the hour in **59 of 200**. Never wrapped up: **0 of 200**, for all three |
| stove, touch, apple, last-apple, time-away, birthday, left-alone, well-fed, eyed-ears, race | all as told |
| two-eggs, second-pair | as told, and what some life has to show in 16 and in 18 of 24 |
| old-tricks | 5 of 24 |
| watching | it goes to the box it saw used rather than to another in only 3 of 24, and it always should (B5). All the rest as told |
| door | 16 of 24, and it always should (B15) |
| raised-hand | never, in 48 (A5) |
| siblings | never, in 48 (B15). What must never be never was |
| wing | not in 24. It needs four generations that all go the same way, and it may only be rare. What must never be never was |
| midwinter | as told, with 8 seeds: the feast comes in 8 of 8, and delights both in 5 |
| friend, stranger | not lived: meeting isn't built |
| grandchild, long-life, lost-connection, one-sided, promise, race-with-a-friend, restored-phone, shared-ball, twins | not lived: they are told in several worlds |
| faces, first-winter, no-ears, same-fear | not lived: what they leave untold of a body isn't filled in |

## D. How the promises of NUMBERS.md did

Each with 16 lives, those with two visits or one in spring and in winter. What can be seen counts from 0.4, as in `test_days.py`.

| If a player... | then | kept in |
| --- | --- | --- |
| comes twice a day, to feed and hold it or to play | healthy, and trusts them | 64 of 64 |
| comes once a day | well | 32 of 32 |
| | hungry by then | **14 of 32** (A2) |
| only ever feeds it | stays alive | 16 of 16 |
| | can be seen to look out for company | **0 of 16**: longing is never above 0.385 (A2) |
| misses a day | plainly hungry, not ill, nothing held against anybody | 16 of 16 |
| stays away for two days, with nobody there | ill, and one meal saves it | 16 of 16 |
| goes away for a weekend | sulks, and has forgotten it by the end of the second day | 16 of 16 |
| goes away for five days | blames them, and three to four days make up for it | 16 of 16 |
| sees it starve and doesn't feed it | dies two days later | 16 of 16 |
| never looks at all | it can't die | 16 of 16 |

Two of these checks were wrong at first and were put right, not the numbers: hunger was looked for at six although that player comes around eight, and sulking in the evening
although it is there as they come back in the morning. The promises about families and young aren't checked, because eggs from elsewhere aren't built.

## How this was measured

- Everything is the real thing, `App` and `Player` in `players.py`, with a different seed for each life. Nothing is averaged before it is lived.
- `uv run morrow many --players gentle playful cuddler brief forgetful trainer weekends feeder --lives 10 --days 40` for how pets spend their days, `uv run morrow many --lives 16` for the promises,
  and `uv run morrow stories --seeds 24` for the stories.
- Where it says "tried", a rule was changed for that one run from outside, in a script that isn't kept here. In the simulation nothing of it is left.
- The small model is `tools/tests/living.py`. `tests/test_sim_beside_living.py` lives four visits in both and finds the same levels and the same expectations, to a thousandth.
