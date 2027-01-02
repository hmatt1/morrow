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
| `Performing` | What acting needs: who is in it and how it is done, holding things, leaping, tumbling, tripping, going somewhere | |
| `Plays`, `PlaysThings`, `PlaysHand`, `PlaysOthers`, `PlaysAlone`, `PlaysDays` | **Every action of the game acted out**, in stages. The first has the list and the blanket, the last what fills a day | |
| `Voice` | **What it sounds like**: an instrument that grows out of its body, what it can say on that, and when it does | |
| `PlaysBeing` | **Who it has become**, while nothing happens (`Temper`) | |
| `Answers` | What it does when a hand is on it: tapped here or there, stroked, woken, and when that is too much | |
| `Cape` | The blanket somebody has on: laid over the body as it is in this picture, put round, shaken off, pulled off | |
| `Stuff` | The things themselves: a blanket that is real cloth, balls that roll, food, boxes, and a finger that takes them | `base/cloth.js`, in part |
| `Bridge` | **Where life and looks meet**: takes a creature by the ontology's own names | |
| `Egg`, `Company`, `Life` | Somebody who hasn't hatched; several together; small wishes in between | `maker/egg.js`, `kit/company.js`, `base/life.js` |

`creature.js` was one function. Here it is three: what somebody feels and does (`Now`), the pose that comes of it, and what is handed on (`Seen`).

## From the game

`Components` has what the looks need of a creature: `Body` and `CommittedBody`, what its parts grow toward (of its genome, what `Scaffolds` says), traits, states, warning signs, and when it hatched. `components.likeness(at: second)` gives the body to draw, and `Now(components, activity, at: second)` what it feels and does.

- **The saved body is the truth.** What food, warmth and play have made of it is drawn. Only a newborn is drawn with a little more than it measures, as in the web version, and that has faded out by day 10. On somebody whom nothing has pushed it comes to exactly what the maker itself would grow.
- **What its genes say** decides for its whole life how it is built: whether it lies or stands, what its legs are, and its colors. So a leg is one before it is long enough, and nobody changes overnight because a little less has come of it than could have. Of a guest nobody knows that, and it is drawn as it is.
- **A test reads the ontology.** As soon as something can be seen there, done there or measured there that has no word here, it fails.

## Acting

`Now(components, acting: activity, at: second, …)` acts an action out; [DRAWING.md](DRAWING.md) says how to call it. To add one, or to change how one looks:

- A play is a function in one of the `Plays` files: a `switch` over its stages, each of which asks for a pose, a look, a place for its nose or its front feet (`Cue`). `c.go(3)` goes to the next stage. Stage -1 is for whoever looks in when it has been going on for a while.
- It asks for things any body can do. What a body doesn't have is left out by the rig, so say it with all of the body first, and with the face last.
- What it feels shows through: fear makes it tremble and go low, hunger keeps its waist. `c.brave` says how far it overcomes that.
- Everything asked eases in by itself: poses by springs, `jab` and `thrust` in hundredths of a second, neck and coil no faster than one can see. So nothing has to be done about being broken off.
- Nothing of this touches somebody who doesn't act. Then the old path runs, and its numbers are still held against the web version.

## What the tests hold

| File | What |
| --- | --- |
| `SameAsTheWeb`, `Moving`, `Acting`, `Shading`, `Strangers` | The same numbers as the web version; 2,000 descendants |
| `Bridge` | The ontology's names; nobody is built anew overnight |
| `Plays` | Every action on every kind of body: nothing jumps, falls through the ground or stretches |
| `Blanket` | Nothing comes through the blanket: everybody at four ages and late descendants on hills, in everything they do in it, seen from three sides; carried, laid over them by a finger, pulled off; and nobody has it on for ever |
| `Motion` | How it looks in motion: the blanket covers, two who lie together lie against each other, feet aren't too fast, ears don't flip from one side to the other, who lies on its back bends its legs, they look into a box from the open side, go to meet somebody, keep away |
| `Newborn` | Mostly head, no scowl, no cap of shell on eyes, a free face |
| `Being` | With a watch: a stranger could tell who trusts you, and who is calm; the larger one doesn't hide the smaller |
| `Voices` | Large is deep, no two are the same, a phone can say it, nothing cracks. Nobody has listened in a test |
| `Stack` | Everything in 256 KB of stack, as on a thread of a phone |

## Trying it

    swift test -Xswiftc -O --package-path app/Beasts                                    # everything, and 96 strangers. Without -O it takes minutes
    STRANGERS=2000 swift test -Xswiftc -O --package-path app/Beasts --filter Strangers  # 2,000 of them, 8 and 20 generations on
    TIMES=1 STRANGERS=2000 swift test -Xswiftc -O --package-path app/Beasts --filter Times   # how long growing takes

With `-c release` instead of `-Xswiftc -O` no tests are found on Windows.

`node app/Beasts/tools/web.mjs <folder of the web version> [check]` takes the numbers anew. It needs Chrome or Edge, because pixels come from the real shaders. The maker is frozen: both sides change together or not at all.

## Where it differs from the web version on purpose

- **Ties.** Where two things are equally near (two pieces of a bent spine, a left and a right leg), there the sixteenth digit decides, which is another one on every system. Here the first wins. It concerns 699 of 85,824 corners, and moves none.
- **Colors lie in pieces** and not in every corner. A corner has 64 bytes instead of 136.
- **Down** goes on coming after day 12. There all of it is there at once on that day.
- **Newborns**, in `NewbornTests.swift`: whoever stands upright has a shorter trunk at first, whoever has its eyes on top wears no cap of shell, and what isn't a mouth doesn't begin before its face. 25 of the 42 are concerned. Until day 12 that has come to nothing.
- **Lids** that are half shut lean, and all of a newborn's, so that nobody scowls who doesn't mean to.
- **Joined parts** have skin between them when the game says that they have joined. Without the game, those do that lie near each other with enough skin, as there.
