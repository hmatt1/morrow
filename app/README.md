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
| Keep your hand on it, and stroke it | Touch, when it is near |
| Hold a finger on the ground: a raised hand | Hand, when it is near |
| Flick the ball | Give, Ball |
| Swipe quickly across the land | Wind |
| | Give: fruit, a blanket, and medicine when it needs some |
| Hold the egg. Knock when it knocks | Hold it, Knock |
| Pull up from the lower edge, or touch its name: who it is, its days, the family, elsewhere, settings | |

Words go when nobody touches anything, and come back with the next touch. Settings can keep all of them there, also those for looking around.

## For whoever builds

| Where | What |
| --- | --- |
| `App.xcconfig` | Names, bundle id, profile, team: the one place. The workflow and `tools/ios/setup-signing.py` read it, too |
| `project.yml` | The Xcode project. XcodeGen makes `Morrow.xcodeproj` of it, which isn't kept |
| `Core/` | A Swift package without a screen, tested anywhere. In `Sources/MorrowCore`: |
| `Life.swift` | **The border to life.** Components come in (`Seen`), requests go out (`Request`), and whoever lives the lives conforms to `Life` |
| `Hands.swift` | Touches become deeds. A word and VoiceOver become the same deeds |
| `Figure.swift` | **Where a being becomes a drawing**, and the only place. Until app/Beasts is there, `StandInFigure` in `StandIn.swift` |
| `Chapter.swift`, `Resources/pages.json` | Egg, hatching, goodbye or an ordinary day, and what the pages say. Only what life knows is there |
| `Earth.swift` | The shapes and colors of the ground: `earth.js` of the web version, line by line |
| `Encounter.swift` | The game in the middle: components become who stands where and how, deeds become requests. It decides nothing about life |
| `Words.swift`, `Resources/words.json` | Everything that is said, by the names of the ontology. A country's own word and act are in `countries.json` |
| `Saves.swift` | What is kept: one file each, whole or not at all, the last few of them, and every older version opens |
| `World.swift`, `Place.swift`, `Air.swift` | A country: land, light, wind, grass, camera, and what the air carries: seeds, birds, a blanket |
| `Daylight.swift` | Day and night as they are outside, from the clock and the time zone alone. Nobody is asked where they are |
| `Bed.swift` | What one hears, made of numbers |
| `Frame.swift` | What passes to the graphics card: `Picture`, a list of what is to be drawn, and `Hour`, all colors of the hour |
| `Morrow/Look.h`, `Shaders.metal`, `Renderer.swift` | The look, and how a `Picture` is drawn |
| `Morrow/Game.swift`, `StageView.swift` | The screen's life: fingers in, requests out, a picture sixty times a second |
| `Morrow/Sound.swift` | Brings that to the loudspeaker, and what a hand feels to the hand |
| `Morrow/MorrowApp.swift`, `Hand.swift`, `Ink.swift` | The words in the sky, the leaf with what there is to give, naming, type and color |
| `Morrow/Pages.swift`, `Ground.swift` | The quiet pages in the ground, and what they are built of. The model is `wild/pages/DESIGN.md` of the web version |
| `tools/web.mjs` | Takes data and numbers from the web version, and compares pictures with it |

**Somebody stands in.** Until `app/Life` and `app/Beasts` are there, `StandIn.swift` lives a made-up life, and its body is Pip from the web version in
a few still poses (`standin.bin`, by `tools/standin.mjs`). All of that goes when the real ones come. Until then the workflow refuses to send
a build to TestFlight.

**One trap.** No type of our own is called `ID`, here or in `app/Life`, `app/Beasts` and `app/Friends`: inside everything `Identifiable`, `ID` already means the
type of *its* id. Debug builds compile each file apart, and so one file took a request to be 32 bytes long and the next one 40. Nothing complained; ids
were cut in half, and a cuddle became a tumble. Numbers of beings and things are an `EntityID`.

**Saved** is soon after anything was asked for, once a minute, and when the app goes away: `Application Support/Saves`. What was asked for and not
done yet goes along. Whoever changes how a save is written raises `Save.version`, and adds one of the new ones to the test `olderOnesOpen`.

**On GitHub** (there is no Mac here):

    gh workflow run ios.yml --ref app                    # tests, builds, starts it in the simulator: pictures in the artifact "pictures"
    gh workflow run ios.yml --ref app -f upload=true     # sends it to TestFlight

**Here:** `swift test --package-path app/Core`, on any system with Swift 6.

**Does it still look the same?** The app draws five moments of the web version with the same seed, hour and second (launch argument
`-moments`). They have the names of `golden.mjs`, but no creature stands in them yet. So they are compared with the web version without its
creature:

    gh run download <id> -n pictures -D pictures
    node app/tools/web.mjs against <folder of the web version> pictures/moments

That forgives a pixel of edge, because every graphics card samples edges at other points, and nothing else. What counts and how much of it may be is
at the top of `web.mjs`. `off-*.png` shows where. The pictures of the web version are kept in `tools/moments`: there the camera follows the
creature, so its moments change whenever somebody changes a creature. `node app/tools/web.mjs data <folder>` renews colors, moments, their
pictures and the numbers of the tests, all together.

Other launch arguments for pictures: `-hour .5`, `-do call,touch,give`, `-page days`, `-deep 600` (how far down), `-words`, and
`-as egg`: somebody at another moment (`StandIn(now:as:)` has all of them). With one of them nothing is read from what was saved, and
nothing written.

**A country is a file of its own.** Wind country and the heath's ground came first and are in `Place.swift`; every other one is asked for by its id and
brings all it needs, and nothing else knows of it:

| Where | What |
| --- | --- |
| `Core/Sources/MorrowCore/Countries/<Name>.swift` | Its land, plants, places, and what happens there: a `Scenery`, which answers to fear and to its word |
| `Resources/country-<id>.json`, `moments-<id>.json` | Colors by the hour, its word, its lines; its moments. Written by `tools/countries.mjs` |
| `Morrow/Countries/<Name>.metal` | How its own things look. What it is told besides the frame is one struct, in Swift and in Metal alike |
| `Countries.all` in `Kit/Setting.swift` | One line |
| `Core/Sources/MorrowCore/Kit`, `Morrow/Kit` | What several share: plants of any shape (`Growth`), still water that mirrors (`Pond`), lights with a will and motes (`Lights`), and `Scenes`, which draws all of it |

A piece of a country names the functions that draw it, so the renderer needs no new case. `CountriesTests.swift` tests each country there is by itself.

    node app/tools/countries.mjs data <folder of the web version> marsh       # its data, numbers and pictures
    node app/tools/countries.mjs against <folder of the web version> pictures/moments marsh

**When the phone gets warm** or saves its battery, `Pace.swift` takes away pixels first and then pictures a second. Nobody is told.

**Letters:** Fraunces, under the SIL Open Font License (`Morrow/Fonts/OFL.txt`), cut by `tools/ios/fonts.py`.
