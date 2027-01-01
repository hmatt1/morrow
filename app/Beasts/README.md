# Beasts

Somebody's looks without a screen: from a body and a state to a mesh, a pose and everything a renderer needs. A Swift package (`MorrowBeasts`) that needs nothing of Apple's. It is the "maker" of the web version, translated, and has to come to the same numbers.

**To draw somebody, read [DRAWING.md](DRAWING.md).**

## Where what is

| File | What | In the web version |
| --- | --- | --- |
| `Motion`, `Space`, `Color` | Chance, springs, curves; vectors and bones; hues | `base/motion.js`, `maker/color.js` |
| `Body` | A body in the maker's words, and the 42 that were thought up | |
| `Grow` | The same body at another age | `maker/grow.js` |
| `Plan`, `Planner` | How the spine runs, what it stands on, where everything sits, its colors | `maker/plan.js` |
| `Form`, `Skin` | The mesh | `maker/form.js` |
| `Ask`, `Feel`, `Pose` | From what it does and feels to what is asked of its body | `maker/creature.js`, `maker/feel.js` |
| `Rig` | From there to bones | `maker/rig.js` |
| `Hair` | Its coat, and skin between parts | `maker/hair.js`, `maker/skin.js` |
| `Seen`, `Shading` | What a renderer gets; what its shaders do, as plain functions | `maker/creature.js`, `maker/skin.js`, `maker/puff.js` |
| `Beast` | Holds all of that together | `maker/creature.js` |
| `Bridge` | **Where life and looks meet**: takes a creature by the ontology's own names | |
| `Egg`, `Company`, `Life` | Somebody who hasn't hatched; several together; small wishes in between | `maker/egg.js`, `kit/company.js`, `base/life.js` |

`creature.js` was one function. Here it is three: what somebody feels and does (`Now`), the pose that comes of it, and what is handed on (`Seen`).

## From the game

`Components` has what the looks need of a creature: `Body` and `CommittedBody`, what its parts grow toward (of its genome, what `Scaffolds` says), traits, states, warning signs, and when it hatched. `components.likeness(at: second)` gives the body to draw, and `Now(components, activity, at: second)` what it feels and does.

- **The saved body is the truth.** What food, warmth and play have made of it is drawn. Only a newborn is drawn with a little more than it measures, as in the web version, and that has faded out by day 10. On somebody whom nothing has pushed it comes to exactly what the maker itself would grow.
- **What it grows toward** decides what its legs and its colors are. So a leg is one before it is long enough, and nobody changes color while growing. Of a guest nobody knows that, and it is drawn as it is.
- **A test reads the ontology.** As soon as something can be seen there, done there or measured there that has no word here, it fails.

## Trying it

    swift test --package-path app/Beasts                                               # everything, and 96 strangers
    STRANGERS=2000 swift test -Xswiftc -O --package-path app/Beasts --filter Strangers  # 2,000 of them, 8 and 20 generations on
    TIMES=1 STRANGERS=2000 swift test -Xswiftc -O --package-path app/Beasts --filter Times   # how long growing takes

With `-c release` instead of `-Xswiftc -O` no tests are found on Windows.

`node app/Beasts/tools/web.mjs <folder of the web version> [check]` takes the numbers anew. It needs Chrome or Edge, because pixels come from the real shaders. The maker is frozen: both sides change together or not at all.

## Where it differs from the web version on purpose

- **Ties.** Where two things are equally near (two pieces of a bent spine, a left and a right leg), there the sixteenth digit decides, which is another one on every system. Here the first wins. It concerns 699 of 85,824 corners, and moves none.
- **Colors lie in pieces** and not in every corner. A corner has 64 bytes instead of 136.
- **Down** goes on coming after day 12. There all of it is there at once on that day.
- **Joined parts** have skin between them when the game says that they have joined. Without the game, those do that lie near each other with enough skin, as there.
