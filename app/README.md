# The iPhone app

In App Store Connect it is called **Small Strange Beasts**, under the icon **Beasts**, and in code Morrow.

## For the owner

Get **TestFlight** from the App Store and sign in with the Apple account that is in App Store Connect. A new build appears there a few minutes
after it was sent: touch **Install**, then open **Beasts**.

There is nothing to learn. Somebody lives there. What you can do:

| With a finger | Or with a word at the lower edge |
| --- | --- |
| Drag to look around, two fingers to come nearer | |
| Tap the ground: it is called there | Call |
| Tap something in the distance: you walk there. If it stays behind, Call; if it doesn't come, Call once more and you go back to it | With all the buttons: one for each place |
| Tap it, on the nose, an ear, the back, a foot: its body answers at once, and then it leans in or draws back. Each likes other spots | |
| Keep your hand on it, and stroke it | Touch, when it is near |
| Hold a finger on the ground: a raised hand | Hand, when it is near |
| Pick up the ball, carry it about, throw it. It can be taken again at any time, also out of a mouth | Give, Ball |
| Pick up the blanket by a corner, from its bough, the ground or their back. Let go of it over them, and it is round them; over the grass, and it lies there; at its bough, and it hangs there again. They may pull at the other end | Give, A blanket; Blanket off |
| Swipe quickly across the land | Wind |
| | Give: fruit, a blanket, and medicine when it needs some |
| Tap the egg, twelve times | Somebody |
| Pull up from the lower edge, or touch its name: who it is, its days, the family, elsewhere, settings | |
| With a friend beside you: **Call a friend** on the page of the family, both of you. Then touch the three signs that both phones show. When the two build a nest, tap it, both of you | An egg |

In the sky stands its name, or one line if something is wrong. What one sees isn't written anywhere (`WORDS.md`); VoiceOver says it. If nobody touches an egg, a paper
hand comes and shows what one can do with it. Settings can put a button there for everything, also for looking around.

## For whoever builds

**Nothing goes through anybody.** Whatever new thing or movement comes, it comes with its clipping measured: how deep it goes into a body, by the skin that is drawn (`Skin` in `Beasts/Tests/MorrowBeastsTests/Clip.swift`), on those who differ most (`unlike`), and with a limit in a test. What is soft, as fur, grass and water, may be pressed in a little. What is hard may not. `DEEP=1` prints the tables of `NothingGoesThroughTests`. And those of all the rest: `GroundTests` in Beasts (everybody in the ground, in every play), `ClippingTests` in Core (the whole game in every country: bodies, things, the eye, two with each other) and `SharesTests` in `Life/InGame` (what is seen how often).

| Where | What |
| --- | --- |
| `App.xcconfig` | Names, bundle id, profile, team: the one place. The workflow and `tools/ios/setup-signing.py` read it, too |
| `project.yml` | The Xcode project. XcodeGen makes `Morrow.xcodeproj` of it, which isn't kept |
| `Core/` | A Swift package without a screen, tested anywhere. In `Sources/MorrowCore`: |
| `Life.swift` | **The border to life.** Components come in (`Seen`), requests go out (`Request`), and whoever lives the lives conforms to `Life` |
| `Hands.swift` | Touches become deeds. A word and VoiceOver become the same deeds |
| `Eggs.swift` | The egg that one taps: what each tap does to it, its cracks, the bits that fly, and who looks out |
| `Figure.swift` | **Where a being becomes a drawing**, and the only place. Life says what somebody looks like (`Form`), `app/Beasts` grows a body of it (`Outer`, beside the main thread), and a `Figure` is that body alive. What life says it does is acted out there (`Beasts/DRAWING.md`), with the things in `Encounter.things`: whoever holds one moves it |
| `Shells.swift` | Eggs, their shell and how they hatch, and the flowers of a goodbye |
| `Chapter.swift`, `Resources/pages.json` | Egg, hatching, goodbye or an ordinary day, and what the pages say. Only what life knows is there |
| `Earth.swift` | The shapes and colors of the ground: `earth.js` of the web version, line by line |
| `Beyond.swift` | From one country to another: which lies beside which (`Ring`), where a way leads out of each and back (`World.borders`), and how one sets out and comes in (`Encounter.leaves`, `arrives`). `Game.travel` makes the next country meanwhile. Whether anybody comes along life says |
| `Walk.swift` | One goes by oneself to any place of the country: which place a tap in the distance means, the eye on its way there, where one stands then, and the stones that lead there. What of it reaches life is in `Encounter`, "Going by oneself" |
| `Held.swift` | A finger and a thing: how it hangs there, what the view does meanwhile, how it flies. What of it reaches life is in `Encounter`, "What lies there, in a hand" |
| `Camera.swift` | How one looks at them, and the law of it: where a finger has turned it, it stays; by itself it goes round slowly, seldom and one way; whoever is held isn't circled; it never jumps. Everybody else only says from where they would like to look |
| `Encounter.swift` | The game in the middle: components become who stands where and how, up to four of them, deeds become requests, and the camera goes where one sees best. It decides nothing about life |
| `Words.swift`, `Resources/words.json` | What is said of somebody, most of it only aloud, by the names of the ontology. A country's own word and act are in `countries.json` |
| `Saves.swift` | What is kept: one file each, whole or not at all, and the last few of them. What another version has written is put aside, and a new game begins |
| `Stones.swift` | Where something hard stands or lies in a country, by the triangles that are drawn. What is flat belongs to the ground, and what is higher is in the way: for feet, things, and wherever somebody is sent |
| `World.swift`, `Place.swift`, `Air.swift` | A country: land, light, wind, grass, camera, and what the air carries: seeds, birds, a blanket |
| `Daylight.swift` | Day and night as they are outside, from the clock and the time zone alone. Nobody is asked where they are |
| `Sounds/` | What one hears: single sounds, and silence between them. `Tones.swift` is the list, `Ears.swift` decides what is heard of a moment, `Mixer.swift` plays it on the loudspeaker's thread, `Bank.swift` and `Flac.swift` read the files. Those are in `Resources/Sounds`; `tools/sounds` has the scripts they are made with (`FOR-THE-APP.md`: which is for what), and `tools/sounds/flac.py` puts them there |
| `Frame.swift` | What passes to the graphics card: `Picture`, a list of what is to be drawn, and `Hour`, all colors of the hour |
| `Morrow/Look.h`, `Shaders.metal`, `Renderer.swift` | The look, and how a `Picture` is drawn |
| `Morrow/Creature.metal`, `CreatureRenderer.swift` | Whoever lives there, drawn from what `Beasts` hands over. How to call it is at the top of the Swift file |
| `Morrow/Bodies.swift` | Puts bodies, shells and flowers of the game into memory once, and hands them to `CreatureRenderer` |
| `Morrow/Stills.swift`, `Core/.../Gifts.swift` | Pictures of somebody, or of something one can give, on a clear ground: for pages, hand and widget |
| `Morrow/Game.swift`, `StageView.swift` | The screen's life: fingers in, requests out, a picture sixty times a second |
| `Morrow/Sound.swift` | Brings that to the loudspeaker, and what a hand feels to the hand |
| `Morrow/MorrowApp.swift`, `Hand.swift`, `Ink.swift` | Its name or one line in the sky, the hand that shows how (`Hint.swift`), naming, type and color |
| `Friends/`, `Morrow/Visit*.swift`, `Core/.../Beside.swift` | **A friend's visit:** how two phones meet and agree, and how it is seen. [Friends/README.md](Friends/README.md) |
| `Morrow/Pages.swift`, `Ground.swift` | The quiet pages in the ground, and what they are built of. The model is `wild/pages/DESIGN.md` of the web version |
| `tools/skin.mjs`, `tools/soft/` | The same for creatures, and the app's renderer on a PC without a Mac |
| `Beginning.swift`, `Resources/beginnings.json` in `Core` | The first minute in each country: where the egg lies, how one sees it, what is said, where half its shell goes, what stays after a goodbye |
| `Remains.swift` in `Core` | What comes up where somebody lay: in each country something else, always in their colors |
| `tools/beginnings.mjs` | Draws all of that, and one sheet of it |
| `store/listing.md` | What stands in the App Store, and what has to be true for it |
| `../tools/ios/icon.py` | Draws the icon: day, dark, tinted. The owner has chosen it |
| `tools/web.mjs` | Takes data and numbers from the web version, and compares pictures with it |

**Whoever lives there is real:** `Lived` in `app/Life/InGame`, a life by the rules of the ontology. `app/Life/README.md` says how, and how to watch two weeks of one on a PC.

**Somebody stands in** only for pictures and tests: `StandIn` in `Core/Sources/MorrowStandIn`, with a made-up life. The app has that file in the simulator alone. `App.xcconfig`
leaves it out of what is built for a phone, and the workflow looks into the finished app, whether there is a life in it and nobody made up, before it sends anything.

**On a visit nobody stands in on a phone either.** Who goes on it, with which genes, and what is remembered of it is up to life (`VisitLife.own` in `Morrow/Visiting.swift`, given by `Visiting.lives(by:)`). So is what it would
like to do with its guest (`VisitLife.thinks`). In the simulator somebody stands in for pictures.

**A small stack.** Everything beside the main thread has 512 KB on a phone, and when they are full the app is gone without a word. Windows and Linux give more, so it
never shows there. What is large is a class (`Plan`, `Grown`, `Outer`) or lies in a list of one (`@Boxed`), and `StackTests.swift` measures what growing a body, living
three days ahead and drawing take in a debug build: less than 320 KB each.

**One trap.** No type of our own is called `ID`, here or in `app/Life`, `app/Beasts` and `app/Friends`: inside everything `Identifiable`, `ID` already means the
type of *its* id. Debug builds compile each file apart, and so one file took a request to be 32 bytes long and the next one 40. Nothing complained; ids
were cut in half, and a cuddle became a tumble. Numbers of beings and things are an `EntityID`.

**Saved** is soon after anything was asked for, once a minute, at every step of a visit that the other phone may hear of only then, and when the app goes away: `Application Support/Saves`. What was agreed on with friends lies in the same file as the life it belongs to. What was asked for and not
done yet goes along. Whoever changes how a save is written raises `Save.version`, and so does whoever changes the rules of a life so much that nobody can go on. That one number decides: a save of another one is put aside (`Saves-before`), and there is an egg.

**On GitHub** (there is no Mac here):

    gh workflow run ios.yml --ref app                    # tests, builds, starts it in the simulator: pictures in the artifact "pictures"
    gh workflow run ios.yml --ref app -f upload=true     # sends it to TestFlight

**Here:** `swift test --package-path app/Core`, on any system with Swift 6.

**Does it still look the same?** The app draws three moments of Wind country in the web version, and some of every other country (see below), with the same seed, hour and second (launch argument
`-moments`). They have the names of `golden.mjs`, but no creature stands in them yet. So they are compared with the web version without its
creature:

    gh run download <id> -n pictures -D pictures
    node app/tools/web.mjs against <folder of the web version> pictures/moments

That forgives a pixel of edge, because every graphics card samples edges at other points, and nothing else. What counts and how much of it may be is
at the top of `web.mjs`. `off-*.png` shows where. The pictures of the web version are kept in `tools/moments`: there the camera follows the
creature, so its moments change whenever somebody changes a creature. `node app/tools/web.mjs data <folder>` renews colors, moments, their
pictures and the numbers of the tests, all together.

**Whoever lives there** is compared the same way, by 24 scenes in `tools/creatures.json`. The workflow gives them to the simulator (`-creatures`), and
they come back in the folder `creatures` of the same artifact:

    node app/tools/skin.mjs against pictures/creatures       # LOOKS is the folder of the web version, if it isn't ../morrow-game-looks

It counts once more only where somebody can be seen: under 0.7 % beyond an edge, and at most one square of 24 by 24 pixels. Where the web version has no such
scene (`alive-*`, `hatch-*`, `flowers`), the picture is compared with this PC.

**Without a Mac.** `tools/soft` has a module named Metal for Windows, and a rasterizer with four samples a pixel. So `Renderer.swift`, `CreatureRenderer.swift` and all
`.metal` files run here as they are, every country included:

    $env:SWIFT = '<toolchain>\usr\bin'; $env:SDKROOT = '<...>\Windows.sdk'     # Swift 6.4 from swift.org; its clang is used as well
    node app/tools/soft/soft.mjs build                       # does everything compile?
    node app/tools/skin.mjs draw wind-pip                    # draws and compares; beside-*.png in <temp>/skin shows web, app and where they differ
    node app/tools/skin.mjs things                           # eggs, hatching, flowers, gifts, portraits
    node app/tools/game.mjs <folder> known:touch evening~0.5 starving:give egg@marsh   # the game itself in any moment, without words, in two seconds
    node app/tools/game.mjs <folder> life 14 5               # two weeks of a real life with somebody who plays, in one minute

It can't say how fast anything is, whether Apple's compiler takes every line, or which functions an older chip lacks: for that there is Apple's feature table.

**Before every hand-over:** `node app/tools/check/check.mjs`. It reads all screens and the widget with the real compiler, as for a phone and as for the simulator, against
stand-ins for Apple's modules. With `--quick` it takes some seconds. What the app uses anew of Apple's has to be added to the stand-ins.

"23180 times four neighbors didn't ask the same, last in skin" is meant to be: at the rim of a face (see `near_head`). In another shader it is a mistake.

**Outside of the game.** When somebody leaves, the app lets a copy of life go on for three days (`Keeper.ahead`) and puts down one small file with what the widget
shows from hour to hour, and a picture for each thing in it (`Outside.swift`, `Outward.swift`). `Widget/` only reads that. Out of the same days come the
notifications: only what can't wait, never at night, and never to fetch anybody back. All names that Apple has to know are in `App.xcconfig`. A build for
TestFlight needs a second profile, in the secret `IOS_PROFILE_WIDGET_BASE64`, and the app group in both.

**The first start** asks nothing: there is an egg. Whoever comes out of it can die, as in life.

Other launch arguments for pictures: `-country marsh`, `-outside` (the widgets), `-hour .5`, `-do call,touch,give`, `-page days`, `-deep 600` (how far down), `-words`, and
`-as egg`: somebody at another moment (`StandIn(now:as:)` has all of them). They only work in the simulator. With one of them nothing is read from what was saved, and
nothing written. `-visit romp` stands still at a moment of a friend's visit; all of them are in `Rehearsal.swift`. `node app/tools/visit.mjs` draws the same on a PC, without words.

**A country is a file of its own.** Only Wind country came before that, and is in `Place.swift`; every other one is asked for by its id and
brings all it needs, and nothing else knows of it:

| Where | What |
| --- | --- |
| `Core/Sources/MorrowCore/Countries/<Name>.swift` | Its land, plants, places, and what happens there: a `Scenery`, which answers to fear and to its word |
| `Resources/country-<id>.json`, `moments-<id>.json` | Colors by the hour, its word; its moments. Written by `tools/countries.mjs` |
| `Morrow/Countries/<Name>.metal` | How its own things look. What it is told besides the frame is one struct, in Swift and in Metal alike |
| `Countries.all` in `Kit/Setting.swift` | One line |
| `Core/Sources/MorrowCore/Kit`, `Morrow/Kit` | What several share: plants of any shape (`Growth`), still water that mirrors (`Pond`), lights with a will and motes (`Lights`), birds far off (`Flock`), solids to put things together from (`Solids`), ground that remembers who has been there (`Sheet`), and `Scenes`, which draws all of it |

A piece of a country names the functions that draw it, so the renderer needs no new case. `CountriesTests.swift` tests each country there is by itself.

    node app/tools/countries.mjs data <folder of the web version> marsh       # its data, numbers and pictures
    node app/tools/countries.mjs against <folder of the web version> pictures/moments marsh

Both work on a PC without a Mac, too, with `SWIFT` and `SDKROOT` as below:

    node app/tools/moments.mjs marsh --near                  # its moments, drawn and compared here; off-*.png and beside-*.png in <temp>/moments
    node app/tools/lives.mjs marsh                           # how it lives: its word, somebody afraid, drinking, its places; one strip in <temp>/lives

What a country may say besides what it looks like (`Scenery` in `Kit/Setting.swift`): `spot`, where one of its places is now, if it moves, as the glade goes
along with the light; `washes`, where tracks go sooner, as under the sea; `mirrors`, how high its mirror lies, if that changes; `drawing`, new lines on its
ground. And it may `hear` what life says of it, a signal of the ontology from 0 to 1: `world.hear("Signal_Tide", 0.4)` puts the sea between low and high water, and
`Signal_WarmRain` lets it rain. What it does while somebody taps an egg (`Around.cradle`) and as one hatches (`born`, which is its word if it says nothing else) is its own, too. `Drawn.white` is how much snow lies on whoever is there. `far` in its `Setting` says how
far off things still throw shadows: then the country's shadow map has a second, wide half, and no shader has to ask for it. Under a roof of leaves
(`Frame.shaft`, `Frame.roof`) no sun comes down but through holes, and distance turns into the color of leaves, for every surface alike.

A country can also have things of its own that a finger may touch (`under` and `touch` in its `Scenery`: a flower shuts, a stone gets warm), something that is
just going on (`news`, which so far only tests read), and an `echo`: a second `Figure` by the same maker, which does everything later and is of stone (`Kit/Echo.swift`).

**When the phone gets warm** or saves its battery, `Pace.swift` takes away pixels first and then pictures a second. Nobody is told.

**Letters:** names and titles in Fraunces, everything else in the phone's own round letters. Fraunces is under the SIL Open Font License (`Morrow/Fonts/OFL.txt`), cut by `tools/ios/fonts.py`.
