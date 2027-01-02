# Friends

Two people in one room hold their iPhones side by side. The friend's creature walks into your world, and yours into theirs. They play, may come to
like each other, and if both players help with the nest there is an egg in each home. No account, no server, no internet: nothing leaves the two phones.

| Part | What it is | Runs on |
| --- | --- | --- |
| `Sources/MorrowFriends` | What two homes agree on, what the two do, and how two phones meet, as plain values without a screen or a radio | anything with Swift 6 |
| ... `Hosting` in there | A whole visit as the app goes through it: what comes in from the radio and the player, what is to be done, and what one sees and reads | the same |
| `Sources/MorrowNearby` | The radio: Network framework, and CryptoKit for the locks. Empty everywhere else | iOS 18, macOS 15 |
| `tools/golden.py` | Takes the rules from the ontology, and writes what the tests compare with | `uv run python app/Friends/tools/golden.py` |
| [LIFE.md](LIFE.md), `tools/life.py` | What a life gets from a visit and what it makes of it, with examples for both simulations | the same |

What was found wrong or unclear on the page is in [FINDINGS.md](FINDINGS.md).

## What a player goes through

Nobody sees a list of devices, a code to type or a dialog of ours. Everything happens in the land, and the creatures do most of the talking.

| | What one sees | What it says (if words are needed) | What the player does |
| --- | --- | --- | --- |
| 1 | The creature looks out to the edge of the land | "Is somebody there? Your friend has to call, too." | Both call for a friend, on the page of the family: **Call a friend** |
| 2 | The very first time the iPhone asks whether the game may find devices nearby | The iPhone's own question, with our line in it (below) | Touch **Allow** |
| 3 | Three signs in the grass: a moon, a snail, a leaf. The friend's phone has them, too | "Does your friend see the same three? Then touch them, both of you." | Look at both screens, and touch |
| 4 | Footprints come in from the edge, up to the signs. They are the friend's hand, if that was quicker | "Somebody has touched these three. Was it your friend? Then touch them, too." | Nothing |
| 5 | **The friend's creature walks in**, looks round and sniffs. Yours goes to meet it, or hides first | Its name, once | Watch. Everything else works as always |
| 6 | They romp, chase a ball, race. Each does what it likes, and can say no | | Throw the ball, cheer, or just look |
| 7 | When the two have come to like each other, and could have an egg, they begin to scrape together a nest. Nobody is asked anything | (only VoiceOver) "Tap it to help, and there can be an egg." | Tap the nest, or don't. After ten seconds a paper hand shows once that one can |
| 8 | Whoever taps it has helped: straw falls in, and their side of it is built. The friend's is open until they tap it, too. Meanwhile the two go on playing | (only VoiceOver) "Your friend's side is still open." | |
| 9 | The nest closes, and an egg comes up out of the straw. There is one in the other home as well: a brother or a sister | | |
| 10 | The friend's creature goes home the way it came, and looks back once. Yours looks after it | | **Goodbye**, or just put the phone away |

**Somebody else is near, too?** Then there are several rows of signs. Each pair of phones has its own, so the right ones are those on the friend's phone.

**Why the signs.** They are how both know that it is them, and nobody in between: out of 3,360 rows somebody would have to guess the right one. No sign stands twice in a row. They
are things a child has a word for, and can be told apart without colors: `Signs.all`. With VoiceOver they are read out ("moon, snail, leaf"), and
the friends can say them to each other.

**What is asked of whom.** The iPhone asks for one thing, once: the local network. Not for Bluetooth, the place, the camera, contacts or messages.
Our line for it: "Your friend sits beside you, and their beast would like to come over. For that, this phone has to look for theirs. Nothing goes anywhere else."

### When something breaks off

| At | What happens | What one sees |
| --- | --- | --- |
| 1, and nobody comes | After 20 seconds a hint, after five minutes it stops by itself (`over(.nobody)`) | "Nobody yet. Is Wi-Fi switched on, on both phones? You needn't be in a network." The creature lies down again |
| 2, and the player said no | `isNotAllowed(true)`. Only the iPhone's Settings can change that | "Your iPhone doesn't let us look for your friend. You can allow it in Settings, under Local Network." with a way there |
| 3, one touches the wrong signs | Nothing was told of anybody. That row goes and comes back with other signs | Another row |
| 3, one of them goes away | That row is gone after some seconds | The signs fade |
| 3, one has an older game | `over(.friendsIsOlder)` or `over(.oursIsOlder)` | "Your friend's game is older than yours. It has to catch up first." / "Your friend has a newer game than you." |
| 5 to 9, a call, the home button, a pocket | `away`. The visit goes on for two minutes as if nothing had been. Then `back`, and everything that was said meanwhile gets there | The guest sits down and looks out over the land. It gets up again when they are back |
| 5 to 9, for longer, or the app ended | `over(.lost)`. That visit is over for good. Another one begins with new signs | The guest goes home |
| 6, in the middle of a game | It didn't happen, unless both had agreed on it already. At worst one of the two remembers one romp more | They stop |
| 8, only one has tapped it | That ends with the visit: no tap by the goodbye is the no. Nobody has an egg, and no place stays taken | The nest is gone. Next time they can try again |
| 8, just as both have tapped | Once one home has written down that both agreed, neither loses its egg. Whoever hasn't heard yet hears it the next time the two meet, also months later, and on another phone with the old save | "The egg is still on its way. Meet once more." The nest stays as long as that stands there |
| 8, and somebody goes on tapping | Each time a little more straw lies on their side. Nothing is taken back by that, and nothing is told to the friend | It rustles, and a few more straws stick out |
| 8, and there is no room at home | Nothing is told to the friend, and their straw goes on waiting. With room again one can still help in the same visit | "No room for another yet", for five seconds |
| 9, and the home has filled up meanwhile | Only after going on from an old save. The egg waits, as long as it takes | "There is an egg for you, as soon as there is room." |
| 7, and the two are brother and sister | Both phones know that from the first moment (`couldHaveYoung`) | They play, and never begin to build |
| anywhere, somebody plays tricks | `over(.disturbed)` | "Something came between them. One can call again." |

What is really said is in `Sources/MorrowFriends/Resources/visit.json`; the sentences in these tables say what it is about. `Rehearsal` can play a visit up to each of these
moments without a friend: `-visit romp` in the app, and `node app/tools/visit.mjs` for pictures of the land on a PC.

## Where it is in the app

| | |
| --- | --- |
| `Hosting` | Decides. A value without a screen: news and touches go in, and out come `Ask`s, to be done one after the other. At `save`, `home` has to be on the disk before the next one |
| `Mind` | What only life can say: what our pet wants, whether it joins in, whether it would have young. On a phone that is `LivedMind`. `StandInMind` stands in for it in tests, and in the simulator for pictures (a target of its own, `MorrowStandInMind`) |
| `Dealings` | `Home` and the eggs that life hasn't taken yet: one line in the save of its world, and no file of its own |
| `app/Morrow/Visiting.swift` | Brings radio, `Hosting`, life with its save, and the land together |
| `app/Morrow/VisitStage.swift`, `VisitShapes.swift` | What one sees: signs, footprints, guest, nest, eggs. The guest is one of those in the `Encounter` (`guests`). Through `Beside` in MorrowCore the stage gives each of the two a cue: what to do, and where |
| `app/Morrow/VisitLooks.swift` | An Appearance as a body to be drawn. Below that, looks, genes and eggs that stand in for app/Life |
| `app/Morrow/VisitViews.swift` | The words, and what makes signs and nest something to touch, also for VoiceOver |

**What a life has to do with all this is in [LIFE.md](LIFE.md).** All of it is there: `LivedMind` in `app/Life/InGame` is its own `Mind`, asked anew every second (`Household.mind`); `Dealings` lies in its save; `Visitor` in `app/Life/InGame` is a `Hosting.Pet` with the real genome, looks and room; `Hosting.takeTells()` says what life is to be told, and life plays it;
and it takes `Hosting.eggs` once the guest has gone. `StandInMind` and `StandInFamily` stay for tests and pictures.

## What is called, and when

`Hosting` does all of this. It is here for whoever changes it.

`Tests/MorrowFriendsTests/Phone.swift` is a whole phone without a screen, in the order in which everything is called. In short:

    let nearby = Nearby()                          // one for each time a player looks for a friend. Keep it until it is over
    nearby.look()                                  // the word Friend. The iPhone's question comes now, and not before
    for await news in nearby.news { ... }

| `news` | What to do |
| --- | --- |
| `.notes(text)` | Nothing. It is for whoever looks for a mistake |
| `.isNotAllowed(true)` | Say so, and how to change it. `false`: it works after all |
| `.meeting(.signs(found))` | Draw a row for each of `found`, by `signs.three`. `hasTouched` is the friend's hand. At a touch: `nearby.touch(found)` |
| `.meeting(.met)` | `nearby.say([.arrives(Arrival(introduces: home.introduce(pet, looks: ...), ..., part: <16 bytes from true chance, as hex>))])` |
| `.meeting(.told(.arrives(theirs)))` | `Meet(ours:theirs:ourRun:)`, and `Doings(meet)`. Give the meet to life with the place where it happens. **The guest walks in.** Only the first one counts |
| `.meeting(.told(.said(x)))` with an event or a thing, and `.wish`, `.answer`, `.begins`, `.over`, `.brings` | `doings.hear(x)`, and do what the `Step` says: see below |
| `.meeting(.told(.said(x)))` with anything else | To life: `home.hear(x)` |
| `.meeting(.told(.shows(...)))` | How the guest is doing by now. Only to be drawn |
| `.meeting(.away)`, `.back` | The guest sits down, gets up. Nothing else: what you say meanwhile is told later |
| `.meeting(.over(why))` | `home.end(visit)`. The guest goes home |

And from the app's side: `nearby.rest()` when `scenePhase` becomes `.background` (not `.inactive`: that is also a glance at the clock), `nearby.wake()` when it is
`.active` again, and `nearby.part()` at goodbye. About once a second while a guest is there: `nearby.say([.shows(...)])`.

**Saved first, then told.** `Home` is a value that is saved with the world, and only ever changed at a boundary (section 6). Everything it gives back is
to be told, but only once that save is on the disk. The same goes for `Step`:

    nearby.say(step.say)                                    // at once
    change the home by home.hear(each of step.save); save
    nearby.say(step.sayOnceSaved)                           // not before
    step.news                                               // .isAsked: would our pet? Ask life, then doings.answer(...)
                                                            // .begins: both are at it now, on both screens
                                                            // .otherIsDone: ours stops as well, then doings.over(...)
                                                            // .cheats: nearby.part()

What life and the player do with it:

| What | Call |
| --- | --- |
| Our pet wants something with its guest | `doings.wish("Action_Romp")`. With a toy: first `doings.bring("ThingKind_Ball")`, then `withThing:` its number |
| It is over for our pet | `doings.over(Over(.completed, lastedSeconds:, howWell:, didWell:, bondTurns:))`. `didWell` only for a contest, `bondTurns` is `home.bonds.turns(...)` |
| Life is to feel it | `home.nextToPlay()`, and `home.begun(...)` as it begins. One at a time, also after the visit |
| The nest is tapped | `home.consent(in:offerPart:parent:hasRoom:at:)`. `offerPart` from true chance, each time another. `parent` is nil when our pet doesn't want to or can't: that is for life to say, by `Pairing_Friends` |
| The friend has tapped it | `home.theirOffer(in:)` is there |
| (nothing in the app) | `home.withdraw(...)`. Once there was a way to take a yes back, and the protocol still has it |
| An egg | `home.eggsToCome`, then `home.claim(...)`. It gives back who it will be and all it inherits |
| The app starts, from whatever save | `home.goOn(run: <true chance>, at:)`, before anything else |
| Somebody is founded, is born or dies | `home.learn(...)`, `home.ours`, `home.dead` |
| Every step | `home.passTime(to:)`, and `home.forgetEarly(before:)` with `refusesBefore` |

The secret of a world is made once, of 32 bytes from `SystemRandomNumberGenerator`, and goes along in every save and backup.

**In the project:** the package at `Friends` with both libraries, and in `Info.plist`

    <key>NSLocalNetworkUsageDescription</key>
    <string>Your friend sits beside you, and their beast would like to come over. For that, this phone has to look for theirs. Nothing goes anywhere else.</string>
    <key>NSBonjourServices</key>
    <array><string>_strange-beasts._tcp</string></array>

No entitlement is needed. `ITSAppUsesNonExemptEncryption` can stay `false` as far as Apple's page goes: all encryption is that of the system (CryptoKit). Whoever owns
the account has to answer for that, and may have to send a yearly report.

## Why it is connected like this

| | No network needed | Asks for | Encrypted, and it is them | In the simulator | |
| --- | --- | --- | --- | --- | --- |
| **Network framework with peer-to-peer Wi-Fi** | yes | local network | by us, with CryptoKit | yes | **chosen.** What Apple recommends ([TN3151](https://developer.apple.com/documentation/technotes/tn3151-choosing-the-right-networking-api), [`includePeerToPeer`](https://developer.apple.com/documentation/network/nwparameters/includepeertopeer)) |
| Multipeer Connectivity | yes | local network | encrypted. That it is them is left to us as well | yes | deprecated as a whole since Xcode 27 ([TN3213](https://developer.apple.com/documentation/technotes/tn3213-moving-from-multipeer-connectivity-to-network-framework)) |
| [Wi-Fi Aware](https://developer.apple.com/documentation/wifiaware) | yes | pairing in a dialog of the system | yes | **no** | iOS 26 and iPhone 12 or later, an entitlement, and a list of devices instead of creatures. Worth another look when iOS 18 is no longer supported |
| [Nearby Interaction](https://developer.apple.com/documentation/nearbyinteraction) | | another permission | | | knows that two phones are held together, but needs a connection to begin with. It would be a second question for something the signs do already |
| [NFC](https://developer.apple.com/documentation/corenfc/cardsession) | | | | | an app can only act as a card in the European Economic Area, and for payments, keys and tickets |
| Holding phones together as AirDrop does | no | | | | apps get that only as SharePlay, which goes by [Apple's servers](https://developer.apple.com/documentation/groupactivities) |

- **The locks.** TLS would need certificates, which iOS can't make by itself, or a shared key, for which Network framework has no TLS 1.3 (both TN3213). So
  there is plain TCP, and inside it [HPKE](https://developer.apple.com/documentation/cryptokit/hpke) from CryptoKit (RFC 9180), with keys that are made for
  each connection and thrown away with it. `Locks.swift` says how the three signs come from both keys, and why nobody in between can make them fit.
- **The name of the phone** is told to nobody. Around it one only finds a random number, another one each time.
- **A friend who was lost** is known again by a secret both have from the first connection. So nobody has to touch signs twice in one visit.
- **When put away** everything is closed in order, and looked for anew afterwards. iOS can take a sleeping app's connections from it without a word
  ([TN2277](https://developer.apple.com/library/archive/technotes/tn2277/_index.html)).
- **Limits** are in `Patience` and `Limits` in `Meeting.swift`. Before the signs are touched no message may be longer than 2 KB, and after that 4 MB. The largest there
  is, a pairing, has about 140 KB after a hundred generations, and about 190 KB after three hundred.

## Trying it

    uv run python app/Friends/tools/golden.py --check                           # does it still fit the ontology?
    swift test --package-path app/Friends                                       # anywhere, about a minute
    swift test -Xswiftc -O --package-path app/Friends                           # with a hundred generations
    STORIES=1000000 swift test -Xswiftc -O --package-path app/Friends --filter manyStories     # a minute or two on 32 cores

On a Mac, also what only Apple has: the locks, and two that meet on one machine. The second line goes through Bonjour, and the machine has to be
allowed to look around its network (programs started from Terminal are):

    swift test --package-path app/Friends --filter MorrowNearbyTests
    NEARBY=1 swift test --package-path app/Friends --filter MorrowNearbyTests

**Two simulators on one Mac** find each other like two phones, because they share its network. `gh workflow run ios.yml -f meet=true` lets two of them do that, until there is an egg
in each, and puts one of them away for a moment (`-visit meet`). With `-f pictures=false` it is about half an hour shorter. Both have to be up before either
calls: starting a simulator can take minutes, and a friend is waited for no longer than five. What listener, browser and calls come to is in `meet-a.txt` and `meet-b.txt` among the pictures, as
`visit: radio after … s: …` (`News.notes`), and what the Mac itself sees of it in `meet-mac.txt`. If they never meet there are both screens and the systems' own logs as well. There is no
peer-to-peer Wi-Fi there, and the iPhone's question never comes ([TN3179](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)).

**What only two real phones can show:**

1. That they find each other without any network, with Wi-Fi switched on, and how long that takes. Once with mobile data off, too, and once in two different networks.
2. The iPhone's question: that it comes at **Friend** and not earlier, and what happens after No, and after Yes in Settings later.
3. That a visit survives a call, the lock button and a minute in the pocket.
4. Two pairs in one room, and somebody walking away.
5. Whether children see that the signs are to be compared. That is a question for children, and for nobody who has read this.
6. What it does to the battery and the heat in half an hour.
