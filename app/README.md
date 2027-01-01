# The iPhone app

In App Store Connect it is called **Small Strange Beasts**, under the icon **Beasts**, and in code Morrow. So far it is no game. It is a test
that answers one question: **does the grass of Wind country hold 60 frames for ten minutes on a real iPhone, without the phone getting hot?**

## For the owner: getting it and using it

1. Get **TestFlight** from the App Store, on the iPhone. Sign in with the Apple account that is in App Store Connect.
2. Once a build has been sent, it appears in TestFlight as Small Strange Beasts. Touch **Install**. Apple needs some minutes for each new build.
3. Open **Beasts**. A ball walks through the grass. A finger turns the camera. A tap hides the words and brings them back.

**The ten minutes:**
1. Unplug the phone, take it out of its case if you like, and turn Low Power Mode off. Leave the brightness as you always have it.
2. Touch **Ten minutes** and let it lie there. It counts down, and the screen stays on. If you leave the app, the run is broken off and says so.
3. At the end it says in words whether it passed. Touch **Copy** or **Share** and send it to whoever builds this. The last 20 runs are kept under **Results**.

It has passed if, in every single minute, a picture took the graphics chip less than 10 ms, 99 of 100 pictures came in time, and iOS never
called the phone hot.

Then, if you have the patience:
- **Slower phone** draws everything once, twice and three times over, 36 seconds in all, and says what that means for weaker phones, and
  what it can't tell. Your phone is faster than those the game has to run on, so this matters.
- **Change**: the same ten minutes on the **Ember heath**, whose ground is the most expensive there is.
- If it didn't pass: **Change** has less grass, fewer pixels, 30 frames and 2 samples. Change one at a time and run again.

## For whoever builds

| Where | What |
| --- | --- |
| `App.xcconfig` | Names, bundle id, profile, team: the one place. The workflow and `tools/ios/setup-signing.py` read it, too |
| `project.yml` | The Xcode project. XcodeGen makes `Morrow.xcodeproj` of it, which isn't kept |
| `Core/` | A Swift package without a screen: chance, land, wind, planting, camera, what happens (`World`), how a run is judged (`Measure`) |
| `Core/Sources/MorrowCore/Frame.swift` | What passes from there to the graphics card: `Picture`, a list of what is to be drawn, and `Hour`, all colors of the hour |
| `Morrow/Look.h`, `Shaders.metal` | The look: two tones, shadows, air, wind, and one pair of functions for each surface |
| `Morrow/Renderer.swift` | Draws a `Picture`: passes, pipelines, memory. Knows nothing of what happens |
| `Morrow/Game.swift`, `MorrowApp.swift` | One screen's life and what is measured on it; the words |
| `tools/web.mjs` | Takes data and numbers from the web version, and compares pictures with it |

XcodeGen and not a project written by hand: nobody here has a Mac to open one with, and 20 lines can be read and reviewed.

**On GitHub** (there is no Mac here). `ios.yml` has to be on `main` as well, or GitHub doesn't offer to start it:

    gh workflow run ios.yml --ref app                    # tests, builds, starts it in the simulator: pictures in the artifact "pictures"
    gh workflow run ios.yml --ref app -f upload=true     # sends it to TestFlight

**Here:** `swift test --package-path app/Core`, on any system with Swift 6. `app-core.yml` does that on Linux after each change to it.

**Does it still look the same?** The app draws five moments of the web version with the same seed, hour and second (launch argument
`-moments`). They have the names of `golden.mjs`, but no creature stands in them yet. So compare them with the web version without its creature:

    gh run download <id> -n pictures -D pictures
    node app/tools/web.mjs against <folder of the web version> pictures/moments

That forgives a pixel of edge, because every graphics card samples edges at other points, and nothing else. What counts and how much of it may be is
at the top of `web.mjs`. `off-*.png` shows where. The pictures of the web version are kept in `tools/moments`: there the camera follows the
creature, so its moments change whenever somebody changes a creature.

**When the web version changes:** `node app/tools/web.mjs data <folder>` writes colors, moments, their pictures and the numbers of the tests anew,
all together.

**Where the app differs on purpose:** in a gust the web version makes blades of grass up to four times as long and breaks them at one joint. Here
a strong wind bends them in an arc (`bend` in `Look.h`), and the nearest have twice as many joints. The moments are drawn without those.

**Left out on purpose,** until they are needed: creatures, weather, rings on the water, seeds, birds, the cloth, and on the heath everything but
ground, hills and sky.

**What is measured.** GPU time is `gpuEndTime - gpuStartTime` of one command buffer that holds all passes. iOS runs the graphics chip slower when
there is little to do, so a light picture can look more expensive than it is. Whether frames came in time is taken from when they were
really shown (`presentedTime`). The simulator says nothing about either.
