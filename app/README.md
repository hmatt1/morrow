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
| `Encounter.swift` | The game in the middle: components become who stands where and how, deeds become requests. It decides nothing about life |
| `Words.swift`, `Resources/words.json` | Everything that is said, by the names of the ontology |
| `World.swift`, `Place.swift` | A country: land, light, wind, grass, camera |
| `Frame.swift` | What passes to the graphics card: `Picture`, a list of what is to be drawn, and `Hour`, all colors of the hour |
| `Morrow/Look.h`, `Shaders.metal`, `Renderer.swift` | The look, and how a `Picture` is drawn |
| `Morrow/Creature.metal`, `CreatureRenderer.swift` | Whoever lives there, drawn from what `Beasts` hands over. How to call it is at the top of the Swift file |
| `Morrow/CreatureThings.swift` | Eggs, their shell and how they hatch, and the flowers of a goodbye: arithmetic, no Metal |
| `Morrow/Stills.swift`, `Core/.../Gifts.swift` | Pictures of somebody, or of something one can give, on a clear ground: for pages, hand and widget |
| `Morrow/Game.swift`, `StageView.swift` | The screen's life: fingers in, requests out, a picture sixty times a second |
| `Morrow/MorrowApp.swift`, `Pages.swift`, `Ink.swift` | The words in the sky, the quiet pages under the grass, type and color |
| `tools/skin.mjs`, `tools/soft/` | The same for creatures, and the app's renderer on a PC without a Mac |
| `tools/web.mjs` | Takes data and numbers from the web version, and compares pictures with it |

**Somebody stands in.** Until `app/Life` and `app/Beasts` are there, `StandIn.swift` lives a made-up life, and its body is Pip from the web version in
a few still poses (`standin.bin`, by `tools/standin.mjs`). All of that goes when the real ones come. Until then the workflow refuses to send
a build to TestFlight.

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

**Whoever lives there** is compared the same way, by 24 scenes in `tools/creatures.json`. The workflow gives them to the simulator (`-creatures`), and
they come back in the folder `creatures` of the same artifact:

    node app/tools/skin.mjs against pictures/creatures       # LOOKS is the folder of the web version, if it isn't ../morrow-game-looks

It counts once more only where somebody can be seen: under 0.7 % beyond an edge, and at most one square of 24 by 24 pixels. Where the web version has no such
scene (`alive-*`, `hatch-*`, `flowers`), the picture is compared with this PC.

**Without a Mac.** `tools/soft` has a module named Metal for Windows, and a rasterizer with four samples a pixel. So `Renderer.swift`, `CreatureRenderer.swift` and all
`.metal` files run here as they are:

    $env:SWIFT = '<toolchain>\usr\bin'; $env:SDKROOT = '<...>\Windows.sdk'     # Swift 6.4 from swift.org; its clang is used as well
    node app/tools/soft/soft.mjs build                       # does everything compile?
    node app/tools/skin.mjs draw wind-pip                    # draws and compares; beside-*.png in <temp>/skin shows web, app and where they differ
    node app/tools/skin.mjs things                           # eggs, hatching, flowers, gifts, portraits

It can't say how fast anything is, whether Apple's compiler takes every line, or which functions an older chip lacks: for that there is Apple's feature table.
"23180 times four neighbors didn't ask the same, last in skin" is meant to be: at the rim of a face (see `near_head`). In another shader it is a mistake.

Other launch arguments for pictures: `-hour .5`, `-do call,touch,give`, `-page days`, `-words`.

**When the phone gets warm** or saves its battery, `Pace.swift` takes away pixels first and then pictures a second. Nobody is told.

**Letters:** Fraunces, under the SIL Open Font License (`Morrow/Fonts/OFL.txt`), cut by `tools/ios/fonts.py`.
