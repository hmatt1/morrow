# Less to read

A world one reads by looking. What is written while one plays is one line, or none: **of 37 moments of a visit, 18 have nothing to read any more, and of 392 words 100 are left.**
On an ordinary day there is only its name.

Buttons and screens as they should look: `morrow-game-pictures/touch/3-buttons.png`.

## Rules

1. **What one sees isn't said.** No sentence about what it does, how it feels, what has just happened, or how old it is.
2. **A word stays only for** what one can't see (the friend's phone, Wi-Fi, a full phone), what one decides (an egg, whether they die), what saves its life, and a goodbye.
3. **Then it is one line, eight words at most, in plain upright letters.** No second line, but at a goodbye. No joke, no riddle.
4. **Whoever can't see the picture hears all of it.** VoiceOver says more than is written, never less. So every moment keeps a spoken text, also where nothing stands.
5. **No notes that come and go by themselves**, apart from the lines here. They stay for as long as that is so.

## The three buttons

| | |
| --- | --- |
| Shape | 108 wide, 100 high, 14 apart, corners 26, in the middle, 44 above the lower edge. On a phone less than 375 wide: 96 wide, 10 apart. All of it can be touched |
| Look | Like thick card: face, and under it an edge that stands out 3 all round and 10 below. No gradient, no soft shadow. So it holds on snow and sand, too |
| Colors | Day: face `#fff6dc`, edge `#b8593f`. Night (from `hour` 0.75): `#f1e3c0`, `#6a3a4c`. Letters `#123f48`. The same in all ten countries, so that one always knows them |
| Picture, word | Picture 56. Word 20, heavy, upright. The things are those of `Gifts.swift`; the whistle is new, two flat tones |
| Large letters | Word up to 27, button 132 high, picture 66. Never two rows, and never shorter words |
| **Touched** | At once, on touching: down by 7, its edge is gone, face `#ffd04f`. A tick in the hand |
| **Out there** | It stays down, and its picture is only a shadow, for as long as the apple lies there or the ball is in play. Touched then, the thing itself hops once where it lies. Call stays down for 0.7 s, until the ring is there |
| **Not now** | Flat, no edge, face `#c9cfae` (night `#48727a`), picture gray. Touched, it shakes sideways twice by 6, and **the creature gives the answer**: turns its head away, or sleeps on with one ear up. No text |
| How one tells them apart without color | There: high. Touched: low. Out there: low and empty. Not now: flat and gray |

- **Nothing may lie under them.** In today's picture the ball does. What one can take stays above 690 of 852, or the camera looks a little lower.
- They no longer go away after nine seconds, so `settings.wordsStay` goes.
- There is none for an egg, while it hatches, and while it gets a name.

Life says when what is so (`Being.offers`), and nobody has to guess:

| Button | Act | Not now |
| --- | --- | --- |
| Call | `Action_Call` | `makesSense == false`, as when it sleeps |
| Feed | `Action_Feed` | `end != nil`. Picture and thing are what life would take; when it distrusts the apple and not the cheese, a cheese falls |
| Play | `Action_PlayCatch` | `end != nil` |
| **Help**, in place of Play | the first offer whose `relieves` isn't empty, the gravest first as in `Words.first` | never. It is 8 higher than the others, and has a rim of `#ffb52e`, 5 wide |

On a visit there are Feed, Play and **Goodbye**. Answers (Yes, No, Stop, Done, Later, Name it, Its days, Goodbye) are the same buttons without a picture, 60 high.

## The large leaf goes

What there was to give lies in the world, or is the third button. So the leaf, "Give", "Back" and its words are only there with **Buttons for everything**, and then as a row of these buttons in two or three rows.

## Text by text

### The first minute
| Text | Today | What one sees instead | New |
| --- | --- | --- | --- |
| `found`, `next` in beginnings.json | There is an egg in the long grass. / Nobody is with it. | It wiggles every few seconds, and knocks from the inside. If nobody has touched it for 12 s, a paper hand comes up from the lower edge, taps twice, and goes | nothing |
| `egg.cracked` | There is a crack. / It wasn’t you. | Every tap makes it jump, and a crack runs out from where the finger was | nothing |
| `egg.looks` | | With the eighth tap a piece of its shell is off, and an eye looks out | nothing |
| `egg.opens` | | With the twelfth it bursts | nothing |
| `egg.out` | There is somebody. / It has never seen anything before. You are the first. | It looks at us | nothing |

**Nobody is asked anything.** The first thing one sees is the egg. Beasts can die, as in life: of old age, or of an illness if nobody helps. That isn’t asked and can’t be chosen.

### Its name
"What is it called?", "It can't say." and "It is listening." go. One large empty field with **Name** in it, and below it Later and Done. It listens visibly: its ears turn at each letter. Then its name stands in the sky and it hops. "{name} looked up. So that is its name." goes.

### An ordinary day
Only its name, in Fraunces as before: that is its own hand. Everything else goes: all of `doing`, `here`, `feels`, `declined`, `heard`, all lines of the countries and kinds (`lines.json`, `lines` in `country-*.json`), and the age under it. The age is on its page.

### Ill
Here it is about its life, so one line stays, and the button that helps.

| Sign | What one sees | New | Third button |
| --- | --- | --- | --- |
| `WarningSign_Listless` | Lies there, its waist gone | **{name} is starving** | Broth |
| `WarningSign_Shivering` | Trembles, blue at its ends | **{name} is freezing** | Hold |
| `WarningSign_Limping` | Drags a foot with a red place | **{name} is hurt** | Bandage |
| `WarningSign_Queasy` | Green in the face, curled round its belly | **{name} feels sick** | Medicine |
| `WarningSign_Sneezing` | All of it jumps at each sneeze | **{name} has a cold** | Medicine |
| `WarningSign_Cowering` | Makes itself small | **{name} is frightened** | Blanket |

The explanations ("It has had nothing to eat for too long. Broth goes down, even now.") go. The button says it.

### Old, and a goodbye
- Very old: **{name} is very old**, without "Nothing is wrong." So that nobody takes its pale colors for an illness.
- Its last evening: nothing. It sleeps, and one may pet it.
- **A goodbye keeps its words**, and there are two lines: **{name} has died.** / It lived for a hundred and thirty-one days, and you were there. It no longer says "fell asleep, and didn't wake up": small children are afraid of falling asleep after that.
- After an illness: what it was, in one sentence, "It is all right to be sad.", and what saves the next one. That stays, shorter.
- "Flowers have come up where it lay. They stay." goes, and so do the same lines of the other countries (`stays`). One sees them. VoiceOver says them.

### A friend's visit
**In the sky stand both names: Pip, Umber.** Nothing else, but where there is a line in the last column. What is written there is a question, or something about the phones.

| Moment | Today | What one sees | New |
| --- | --- | --- | --- |
| `calling` | Is somebody there? / Your friend has to call, too. | Ours stands tall and listens, its ears toward the edge of the picture | **Waiting for your friend** |
| `calling.long` | Nobody yet. / Wi-Fi has to be on, on both phones. It needn’t be connected to anything. | – | **Is Wi-Fi on, on both phones?** |
| `calling.forbidden` | This phone may not look around for your friend’s. / Its Settings can allow it, under Local Network. | – | **Allow Local Network in Settings** |
| `signs` | Does your friend see the same three? / Then touch them, both of you. | Three signs in the grass. They rock once when a finger comes near | **Does your friend see these, too?** |
| `signs.many` | Somebody else is near, too. / Touch the three that your friend has. | Several rows of three | **Which ones does your friend see?** |
| `signs.theirs` | Somebody has touched these three. / Was it your friend? Then touch them, too. | The three have been pushed half into the ground, from the other side | **Does your friend see these, too?** |
| `signs.ours` | Now your friend. / Both of you have to touch them. | Yours are pushed half into the ground | **Waiting for your friend** |
| `coming` | Somebody is coming through the grass. | The grass parts from far off, and horns or ears look out of it | nothing |
| `arrives` | {guest} has come. / {name} looks first, and then looks again. | It is there. Its name stands beside ours | nothing |
| `here.a` | {guest} smells how it is here. | Both do something | nothing |
| `here.b` | {name} shows {guest} the good grass. | Both do something | nothing |
| `here.c` | They look at each other for a long time. | Both do something | nothing |
| `Action_Romp` | Round and round they go. / Nobody remembers who was after whom. | They chase each other | nothing |
| `Action_ChaseTogether` | They are both after the ball. / The ball doesn’t mind. | They chase the ball | nothing |
| `Action_Race` | They run. Nobody has said where to. | They race | nothing |
| `Action_Tumble` | Look, one of them goes right over. / The other can hardly sit still. | One rolls over | nothing |
| `other` | {name} and {guest} are up to something. | They do it | nothing |
| `declines.ours` | {name} would rather not. | Turns its head away | nothing |
| `declines.theirs` | {guest} would rather not. | Turns its head away | nothing |
| `won.ours` | {name} was there first. / Wherever that was. | The winner leaps about, the other is out of breath | nothing |
| `won.theirs` | {guest} was there first. / Wherever that was. | The winner leaps about, the other is out of breath | nothing |
| `nest.begun` | {name} scrapes some straw together. / There would be room for an egg in it. | Both scrape straw together. If nobody taps it, a paper hand comes once and shows that | nothing |
| `nest.theirs` | Your friend has touched the nest. / The other half is for you. | The right half of the nest stands there, and the left side is open | nothing |
| `nest.ours` | Half a nest. / It waits for your friend. | Our straw is in it, on the left, and the right side is open | nothing |
| `nest.full` | There is no room for another at home yet. / The straw can wait. | The straw rustles, and no more of it comes. This is only said to whoever taps, and for five seconds | **No room for another yet** |
| `nest.agreed` | Both of you have said yes. / Your friend’s phone still has to tell yours. | The nest is whole | nothing |
| `nest.egg` | There is an egg in it. / And one in your friend’s grass: a brother or a sister. | An egg lies in it, in the colors of both | nothing |
| `away` | {guest} makes itself tall and looks out over the land. / Your friend’s phone is gone for the moment. | The guest looks out over the land, and does nothing else | **Your friend’s phone is gone** |
| `back` | {guest} has somebody again. | It shakes itself, and goes on | nothing |
| `over.parted` | {guest} goes home the way it came. / {name} watches until there is only grass. | It walks off and looks round once, ours looks after it | nothing |
| `over.lost` | {guest} has gone home. / The phones have lost each other. It can come again. | It walks off | **The phones have lost each other** |
| `over.owed` | {guest} has gone home. / The egg is still on its way. Meet once more. | It walks off, and the nest stays | **Meet once more for the egg** |
| `over.nobody` | Nobody has come. / {name} has stopped listening. | Ours lies down again | **Nobody has called** |
| `over.friendsIsOlder` | Your friend’s game is older than yours. / It has to catch up first. | – | **Your friend needs the newest version** |
| `over.oursIsOlder` | Your friend has a newer game than you. / This phone needs it, too. | – | **You need the newest version** |
| `over.disturbed` | Something came between them. / One can call again. | – | **That didn’t work. Call again** |

- **Nobody is asked whether they would like an egg.** When the two could have one they begin to build, and whoever taps the nest helps: straw falls on their side of it. When both players have, an egg comes up out of the straw. Whoever doesn’t tap gets none, and the visit goes on. Brother and sister never begin to build. Whoever has turned on a button for everything has **Help** there.
- For the signs to say it by themselves, two things are needed: whoever touches them pushes them **half into the ground**, and the friend's touch does the same from behind. Both: they sink, and the grass parts.
- What the phone asks by itself (`NSLocalNetworkUsageDescription`): **So that your friend's beast can come over from their phone. Nothing goes anywhere else.**

### The quiet pages
Here one comes to read, so they keep their sentences, where those say something one doesn't see. From 286 words to 115.

| Page | Goes | Stays, shorter |
| --- | --- | --- |
| Who it is | "It has stopped growing." | How old. What it is like, in up to four short sentences: "It is curious." "It trusts you." Headings: It likes, It has learned, How it grew |
| Its days | "Further down there is only stone…" Its eggshell lies there, that is enough | One short sentence under each picture |
| Family | "The youngest is nearest to the light." "Before {name} there was an egg…" "So far it is only…" | Call a friend, with one line. Who lives with whom. "Curled up: they have died." |
| Places (was Elsewhere) | "The ground goes on under everything." The line of each country: one looks into it | Its name, who lives there, Go there |
| Settings | "As you like it". "The words stay". Explanations of what is plain | One word each: Sound, Vibration, Notifications, Camera keeps still, Heavier letters. On and Off instead of Yes and No |

The words below: Pip, Days, Family, Places, Settings, Back.

**The diary** gets its sentences from life (`texts.json`), and whoever writes that should keep to: one sentence, eight words at most, what happened and nothing else.

### Widget and notification
A widget shows the picture and its name. Only when something is wrong there is a line: **Pip is freezing**, and "It needs you". A notification says what is wrong and what helps: **Pip is freezing** / Hold it.

## Letters

Two kinds, and each has its task. Fraunces italic is for names and the titles of the pages. Everything else is upright, heavy enough for the grass: the phone's own rounded letters, so there is no new file, and "Bold Text" works by itself. In `Shared/Paper.swift`, where all fonts are made (not compiled here):

```swift
static func plain(_ size: CGFloat = 20, _ w: Font.Weight = .bold) -> Font { .system(size: UIFontMetrics(forTextStyle: .title3).scaledValue(for: size), weight: w, design: .rounded) }
static func line(_ size: CGFloat = 23) -> Font { plain(size * 0.94, .medium) }
static func word(_ size: CGFloat = 21) -> Font { plain(size * 0.94, .heavy) }
```

## What changes in the code

1. **Each text of play and visit is now `[seen, spoken]`**, no longer `[first line, second line]`. So `Encounter.Line` gets `aloud`, and `small` is only used at a goodbye. `Game.tellWords` passes `aloud` to `view.speak`. `VisitWords.Line`: `small` becomes `aloud`. For `word.*` nothing changes.
2. `Encounter.line` on an ordinary day: `Line(name: n, says: "", aloud: n + " " + what it does)`. What it does comes from `doing`, `feels`, `declined` and `heard` alone. If something came to nothing, `why` in `words.json` (new) goes before `declined`, by the first name in `Answered.why`.
3. `help.*` now has the name in it: `Line(says: p.one(key, n), aloud: …)`, without `name:`.
4. `beginnings.json` may stay as it is: of `found` and `next` only the first sentence is spoken, `stays` is only spoken, `before` isn't used any more.
5. These keys go, and where they are used: `name.hint`, `name.while` (Hand.swift), `who.grown` (Chapter.swift), `days.end`, `family.line`, `elsewhere.line`, `settings.wordsStay` (Pages.swift), `egg.found`, `family.before`, `next` (nobody).
6. `lines.json`, `Lines.swift` and `lines` in the countries are read by nobody then.

Tests that hold the old texts: `BeginningTests` (`found`, `next`), `GameTests` (`says(s, "egg.…")`, broth, goodbyes, `onlyWhatLifeKnows`), `CountriesTests`, `HooksTests`, `LinesTests`, `FoundTests`, and `HostingTests.everyMomentHasItsWords`, which wants a first line everywhere. It should want a spoken one.

## To paste

### app/Friends/Sources/MorrowFriends/Resources/visit.json
```json
{
 "how": ["What is written on a visit, and what VoiceOver says. {name} is ours, {guest} is the friend’s. First what stands in the sky: nothing, wherever one can see it. Second what is spoken, always."],
 "family": ["Is a friend beside you? Both of you touch this.", "Is a friend beside you? Then their beast can come over. Both of you touch this."],
 "calling": ["Waiting for your friend", "Waiting for your friend. They have to call, too."],
 "calling.long": ["Is Wi-Fi on, on both phones?", "Nobody yet. Is Wi-Fi on, on both phones?"],
 "calling.forbidden": ["Allow Local Network in Settings", "This phone may not look for your friend’s. Allow Local Network in its settings."],
 "signs": ["Does your friend see these, too?", "Three signs lie in the grass. If your friend has the same, touch them."],
 "signs.many": ["Which ones does your friend see?", "Somebody else is near, too. Touch the three signs that your friend has."],
 "signs.theirs": ["Does your friend see these, too?", "Somebody has touched these three signs. If your friend has the same, touch them, too."],
 "signs.ours": ["Waiting for your friend", "You have touched the signs. Now your friend has to."],
 "coming": ["", "Somebody is coming through the grass."],
 "arrives": ["", "{guest} has come."],
 "here.a": ["", "{guest} sniffs about."],
 "here.b": ["", "{name} and {guest} walk through the grass."],
 "here.c": ["", "{name} and {guest} look at each other."],
 "Action_Romp": ["", "They chase each other."],
 "Action_ChaseTogether": ["", "They are both after the ball."],
 "Action_Race": ["", "They race each other."],
 "Action_Tumble": ["", "One rolls over, and the other watches."],
 "other": ["", "{name} and {guest} do something together."],
 "declines.ours": ["", "{name} doesn’t want to."],
 "declines.theirs": ["", "{guest} doesn’t want to."],
 "won.ours": ["", "{name} has won."],
 "won.theirs": ["", "{guest} has won."],
 "nest.begun": ["", "{name} and {guest} build a nest. Tap it to help, and there can be an egg."],
 "nest.theirs": ["", "Your friend has helped with the nest. Tap it to help, too, and there will be an egg."],
 "nest.ours": ["", "Your straw is in the nest. Your friend’s side is still open."],
 "nest.full": ["No room for another yet", "There is no room for another beast at home yet."],
 "nest.agreed": ["", "The nest is whole. Wait a moment."],
 "nest.egg": ["", "There is an egg in the nest. Your friend has one, too."],
 "away": ["Your friend’s phone is gone", "Your friend’s phone is gone for the moment. {guest} waits."],
 "back": ["", "Your friend’s phone is back."],
 "over.parted": ["", "{guest} goes home."],
 "over.lost": ["The phones have lost each other", "The phones have lost each other. {guest} has gone home, and can come again."],
 "over.owed": ["Meet once more for the egg", "The phones have lost each other. Meet once more, then the egg comes."],
 "over.nobody": ["Nobody has called", "Nobody has called. Try again together."],
 "over.friendsIsOlder": ["Your friend needs the newest version", "Your friend needs the newest version of the game."],
 "over.oursIsOlder": ["You need the newest version", "You need the newest version of the game."],
 "over.disturbed": ["That didn’t work. Call again", "That didn’t work. You can call again."],
 "unsaved": ["This phone can’t save. Is it full?", "This phone can’t save just now, so nobody can come. It may be full."],
 "word.call": ["Call a friend", "Call for a friend who is beside you"],
 "word.stop": ["Stop", "Stop calling for a friend"],
 "word.settings": ["Settings", "Open this phone’s settings for the game"],
 "word.goodbye": ["Goodbye", "Say goodbye, and the guest goes home"],
 "word.nest": ["Help", "Help to build the nest"],
 "somebody": ["Somebody"]
}
```

### app/Core/Sources/MorrowCore/Resources/pages.json
```json
{
 "nobody": ["Somebody"],
 "nav.days": ["Days"],
 "nav.family": ["Family"],
 "nav.elsewhere": ["Places"],
 "nav.settings": ["Settings"],
 "nav.up": ["Back"],
 "egg.cracked": ["", "It has a crack. Somebody knocks inside. Tap again."],
 "egg.looks": ["", "A piece of the shell is gone. An eye looks out at you. Tap again."],
 "egg.opens": ["", "The egg breaks open."],
 "egg.out": ["", "It has hatched, and looks at you."],
 "name.ask": ["Name", "What is it called?"],
 "name.empty": ["Name"],
 "name.done": ["", "{name} looks up. That is its name now."],
 "name.later": ["Later"],
 "name.yes": ["Done"],
 "help.WarningSign_Listless": ["{name} is starving", "{name} is starving. Give it broth."],
 "help.WarningSign_Shivering": ["{name} is freezing", "{name} is freezing. Hold it."],
 "help.WarningSign_Limping": ["{name} is hurt", "{name} is hurt. Give it a bandage."],
 "help.WarningSign_Queasy": ["{name} feels sick", "{name} feels sick. Medicine helps, and it passes by itself, too."],
 "help.WarningSign_Sneezing": ["{name} has a cold", "{name} has a cold. Medicine helps."],
 "help.WarningSign_Cowering": ["{name} is frightened", "{name} is frightened. Lay the blanket over it."],
 "who.close": ["It likes"],
 "who.can": ["It has learned"],
 "who.grew": ["How it grew"],
 "who.rename": ["Change its name"],
 "grew.before": ["Egg"],
 "grew.now": ["Now"],
 "close.You": ["You"],
 "close.ThingKind_Blanket": ["Its blanket"],
 "close.ThingKind_Ball": ["The ball"],
 "close.ThingKind_Nest": ["Its nest"],
 "close.ThingKind_CardboardBox": ["The box"],
 "close.PlaceKind_StreamBank": ["The water"],
 "close.PlaceKind_Tarn": ["The water"],
 "close.PlaceKind_Den": ["Under the tree"],
 "close.PlaceKind_Thicket": ["The bushes"],
 "close.PlaceKind_Clearing": ["The long grass"],
 "when.Happening_Thunder": ["when it thunders"],
 "when.State_Stress": ["when it is afraid"],
 "when.State_Tiredness": ["when it is tired"],
 "when.State_Longing": ["when it is alone"],
 "when.State_Delight": ["when it is happy"],
 "sign.Action_RaiseHand": ["When you raise your hand"],
 "sign.Action_Call": ["When you call"],
 "sign.Action_Praise": ["When you praise it"],
 "answer.Action_Tumble": ["it rolls over"],
 "answer.Action_Hop": ["it hops"],
 "answer.Action_ComeWhenCalled": ["it comes"],
 "answer.Action_RunToMeet": ["it comes running"],
 "answer.Action_Push": ["it pushes the ball"],
 "answer.Action_Hide": ["it hides"],
 "answer.Action_Climb": ["it climbs up"],
 "days.title": ["Its days"],
 "days.first": ["The first day"],
 "family.title": ["Family"],
 "family.first": ["The first one"],
 "family.with": ["Lives with {name}"],
 "family.lived": ["Lived with {name}"],
 "family.asleep": ["Curled up: they have died."],
 "family.alone": ["Two beasts who like each other can have an egg."],
 "elsewhere.title": ["Places"],
 "elsewhere.here": ["You are here"],
 "elsewhere.lives": ["{name}"],
 "elsewhere.live": ["{name}"],
 "elsewhere.go": ["Go there"],
 "settings.title": ["Settings"],
 "settings.sound": ["Sound"],
 "settings.touch": ["Vibration"],
 "settings.mayCall": ["Notifications", "Only when it needs help"],
 "settings.mayCall.not": ["Turned off in the phone’s own settings"],
 "settings.allWords": ["Buttons for everything", "For stroking, throwing and holding, too"],
 "settings.calm": ["Camera keeps still"],
 "settings.clear": ["Heavier letters"],
 "settings.yes": ["On"],
 "settings.no": ["Off"],
 "settings.foot": ["Nothing leaves this phone, but for your beast when it visits a friend.", "Free, and anybody may read how it is made."],
 "settings.letters": ["Letters: Fraunces, Open Font License"],
 "settings.unsaved": ["This phone can’t save. Is it full?"],
 "widget.ease": ["{name}"],
 "widget.egg": ["Somebody is in there"],
 "widget.old": ["{name} is very old"],
 "widget.gone": ["{name}"],
 "widget.starving": ["{name} is starving"],
 "widget.freezing": ["{name} is freezing"],
 "widget.hurt": ["{name} is hurt"],
 "widget.help": ["It needs you"],
 "call.WarningSign_Listless": ["{name} is starving", "Give it broth."],
 "call.WarningSign_Shivering": ["{name} is freezing", "Hold it."],
 "call.WarningSign_Limping": ["{name} is hurt", "It needs a bandage."],
 "call.WarningSign_Fading": ["{name} is very old", "It would like you near."],
 "call.knocked": ["Somebody knocks", "Inside the egg."],
 "old.near": ["{name} is very old", "{name} is very old. Nothing hurts. It likes you near."],
 "old.evening": ["", "{name} is asleep. You can stay with it."],
 "gone.old": ["{name} has died."],
 "gone.old.after": ["Flowers have come up where it lay."],
 "gone.early": ["{name} has died."],
 "gone.early.after": ["It is all right to be sad."],
 "gone.days": ["It lived for {days} days"],
 "gone.day": ["It lived for one day"],
 "gone.hours": ["It lived for a few hours"],
 "gone.there": ["and you were there"],
 "gone.Illness_Hypothermia": ["It was cold for too long."],
 "gone.Illness_Starvation": ["It had nothing to eat for too long."],
 "gone.Illness_Wounds": ["It was badly hurt."],
 "know.Illness_Hypothermia": ["When one trembles, hold it close. That saves it."],
 "know.Illness_Starvation": ["When one is too weak to get up, give it broth. That saves it."],
 "know.Illness_Wounds": ["When one drags a foot, give it a bandage. That saves it."],
 "waits": ["The phone’s clock has gone back. Time waits here."]
}
```

### app/Core/Sources/MorrowCore/Resources/words.json
```json
{
 "doing": {
  "": ["stands there and looks"],
  "Action_Wander": ["walks about"],
  "Action_Investigate": ["sniffs at something"],
  "Action_Eat": ["eats"],
  "Action_Paddle": ["splashes in the water"],
  "Action_Sleep": ["sleeps"],
  "Action_SeekShelter": ["has crept away from the weather"],
  "Action_Hop": ["hops about"],
  "Action_Climb": ["has climbed up on something"],
  "Action_Hide": ["hides"],
  "Action_ComeWhenCalled": ["comes to you"],
  "Action_GoWithTheWind": ["leaps with the wind"],
  "Action_GoAlong": ["comes along with you"],
  "Action_ComeAlong": ["has come along, all this way"],
  "Action_LeanIn": ["leans into your finger"],
  "Action_ShyAway": ["draws back from your finger"],
  "Action_GoAndSee": ["goes to see what that was"],
  "Action_Flinch": ["starts, and listens"],
  "Action_RunToMeet": ["comes running to you"],
  "Action_Tumble": ["rolls over"],
  "Action_BuildNest": ["builds a nest"],
  "Action_BringForComfort": ["brings you its blanket"],
  "Action_Cuddle": ["leans into your hand"],
  "Action_HoldClose": ["gets warm in your arms"],
  "Action_Feed": ["eats out of your hand"],
  "Action_SpoonFeed": ["drinks the broth"],
  "Action_WrapUp": ["is under the blanket"],
  "Action_BrushCoat": ["holds still for the brush"],
  "Action_PlayCatch": ["runs after the ball"],
  "Action_GiveMedicine": ["has swallowed the medicine, and makes a face"],
  "Action_DressWounds": ["holds still for the bandage"]
 },
 "here": {},
 "feels": {
  "WarningSign_Listless": "lies there, too weak to get up",
  "WarningSign_Shivering": "trembles with cold",
  "WarningSign_Limping": "drags a foot",
  "WarningSign_Queasy": "lies curled round its belly",
  "WarningSign_Sneezing": "sneezes",
  "WarningSign_Cowering": "makes itself small, and is afraid",
  "WarningSign_Fading": "is very old, and likes you near",
  "State_Injury": "has a sore foot",
  "State_Hunger": "is hungry",
  "State_Nausea": "feels sick",
  "State_Stress": "is upset",
  "State_Sulking": "sulks, and looks the other way",
  "State_Longing": "misses somebody",
  "State_Wetness": "is wet",
  "State_Tiredness": "is tired"
 },
 "declined": {
  "": "doesn’t want to",
  "Action_Feed": "turns its head away",
  "Action_SpoonFeed": "turns its head away",
  "Action_Cuddle": "draws back from your hand",
  "Action_GiveMedicine": "doesn’t need medicine"
 },
 "why": {
  "State_Energy": "isn’t hungry",
  "Circumstance_SuspectsFood": "doesn’t trust that food",
  "Dimension_Comforting": "is afraid of your hand",
  "Action_Sleep": "is asleep",
  "Whereabouts": "has it already",
  "Ailments": "isn’t ill"
 },
 "heard": {
  "Action_Call": "has heard you",
  "Action_RaiseHand": "looks at your hand",
  "Action_Praise": "is pleased"
 },
 "become": {
  "Trait_Curiosity": ["It is careful with new things.", "It is curious."],
  "Trait_Trustfulness": ["It is shy.", "It trusts you."],
  "Trait_MuscleStrength": ["It isn’t very strong.", "It is strong."],
  "Trait_CoatThickness": ["Its coat is thin.", "Its coat is thick."]
 },
 "days": {
  "Hatched": "It hatched.",
  "Action_WrapUp": "It got its blanket.",
  "Action_Eat": "It found berries.",
  "Happening_Rain": "Its first rain.",
  "Happening_Thunder": "Its first thunder.",
  "Action_Call": "It came when you called.",
  "Action_PlayCatch": "It chased the ball.",
  "Action_Paddle": "It was in the water.",
  "Action_Tumble": "It rolled over for you."
 },
 "places": {
  "PlaceKind_Clearing": "in the long grass",
  "PlaceKind_StreamBank": "by the water",
  "PlaceKind_Tarn": "by the water",
  "PlaceKind_Thicket": "by the bushes",
  "PlaceKind_Den": "under the tree",
  "PlaceKind_TidalFlats": "on the sand",
  "PlaceKind_TidePools": "by the pools",
  "PlaceKind_DryRock": "on the dry rock",
  "PlaceKind_SeaArch": "under the arch",
  "PlaceKind_MossIsland": "on the mossy island",
  "PlaceKind_BlackWater": "by the black water",
  "PlaceKind_LanternFlowers": "by the lantern flowers",
  "PlaceKind_ReedNest": "in the reeds",
  "PlaceKind_Ledge": "on the ledge",
  "PlaceKind_SeepPool": "by the pool",
  "PlaceKind_StoneSteps": "on the stone steps",
  "PlaceKind_ThornGarden": "by the thorns",
  "PlaceKind_Overhang": "under the overhang",
  "PlaceKind_Snowfield": "in the snow",
  "PlaceKind_IceHole": "by the hole in the ice",
  "PlaceKind_Firs": "by the firs",
  "PlaceKind_SnowHollow": "in the snow hollow",
  "PlaceKind_Glade": "in the light",
  "PlaceKind_FernHall": "among the ferns",
  "PlaceKind_RootArch": "by the root arch",
  "PlaceKind_Rill": "by the little pool",
  "PlaceKind_UnderRoots": "under the roots",
  "PlaceKind_BlackPlates": "on the black plates",
  "PlaceKind_HeatherBank": "in the heather",
  "PlaceKind_WarmStones": "on the warm stones",
  "PlaceKind_SteamPool": "by the steaming pool",
  "PlaceKind_TiltedSlab": "by the tilted slab",
  "PlaceKind_Terraces": "on the terraces",
  "PlaceKind_Paddies": "in the rice",
  "PlaceKind_BigLeaf": "under the big leaf",
  "PlaceKind_DryMound": "on the dry mound",
  "PlaceKind_Dunes": "on the dunes",
  "PlaceKind_RibHall": "among the ribs",
  "PlaceKind_LastPool": "by the last pool",
  "PlaceKind_SaltThorns": "by the salt thorns",
  "PlaceKind_SkullHollow": "where the heart was",
  "PlaceKind_FlowerMeadow": "among the flowers",
  "PlaceKind_CloudPool": "by the pool",
  "PlaceKind_MeadowEdge": "at the edge",
  "PlaceKind_Crag": "by the crag"
 },
 "spots": {
  "nose": "Tap its nose",
  "cheek": "Tap its cheek",
  "crown": "Tap the top of its head",
  "ear": "Tap its ear",
  "back": "Tap its back",
  "belly": "Tap its belly",
  "tail": "Tap its tail",
  "foot": "Tap its foot",
  "hard": "Tap its horn or shell"
 },
 "stages": {
  "LifeStage_FreshEgg": "an egg",
  "LifeStage_RipeEgg": "an egg",
  "LifeStage_Elder": "very old"
 },
 "words": {
  "call": "Call",
  "touch": "Pet",
  "letGo": "Stop",
  "hand": "Raise hand",
  "praise": "Praise",
  "give": "Give",
  "back": "Back",
  "knock": "Tap",
  "nameIt": "Name it",
  "days": "Its days",
  "leave": "Goodbye",
  "left": "Left",
  "right": "Right",
  "nearer": "Nearer",
  "farther": "Farther",
  "feed": "Feed",
  "play": "Play",
  "fruit": "Apple",
  "cheese": "Cheese",
  "ball": "Ball",
  "blanket": "Blanket",
  "unwrap": "Blanket off",
  "brush": "Brush",
  "medicine": "Medicine",
  "broth": "Broth",
  "dressing": "Bandage",
  "warmth": "Hold"
 },
 "aloud": {
  "unwrap": "Take the blanket off",
  "call": "Call it",
  "touch": "Pet it, and keep your hand there",
  "letGo": "Take your hand away",
  "hand": "Raise a hand, and wait for what it does",
  "praise": "Praise it",
  "give": "See what there is to give",
  "back": "Back",
  "knock": "Tap the egg",
  "nameIt": "Give it a name",
  "days": "See its days",
  "leave": "Say goodbye",
  "left": "Look to the left",
  "right": "Look to the right",
  "nearer": "Go nearer",
  "farther": "Step back",
  "feed": "Let an apple fall before it",
  "play": "Roll the ball to it",
  "ball": "Roll the ball to it",
  "warmth": "Hold it close"
 }
}
```
