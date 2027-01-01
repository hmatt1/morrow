# What lives there

Stopped on purpose, so that everything can be joined first. **Nothing in the game uses this yet**: no picture changes until `World` and `Renderer` ask for it.

`Dwelling.of(country)` is the list for a country, `Place.there()` makes it something to draw, `There` lets it live, `Weather` is rain, snow and gusts. What can come where is from the ontology (`there.json`, by `tools/there.mjs`), and a test holds the two together.

## Stands

| Country | What comes |
| --- | --- |
| Wind | butterfly, minnow, berries, nest |
| Tide | crab, minnow, mussels, nest |
| Marsh | butterfly, minnow, bird, seeds, nest |
| Canyon | minnow, lizard, thorn fruit, nest |
| Snow | minnow, seeds, nest |
| Wood | bird, seeds, nest |
| Heath | butterfly, minnow, berries, nest |
| Rain | minnow, nest |
| Bones | minnow, lizard, thorn fruit, desert flower, nest |
| High | butterfly, minnow, berries, nest |

Weather for the eight without their own: it falls (Wind, Tide, Marsh), dries up on its way (Canyon), drips from the leaves (Wood), steams (Heath), is seen from above (High), or is only dry thunder (Bones). Snow lies in Wind and Marsh.

## Taken out, because nobody has seen it right

- **Wood, minnow** (last year's leaf): never to be seen. It swam below the stream; its level is set right now (0), but it hasn't been drawn since.
- **Snow, bird** (a snowball with a beak): no picture of it was usable.
- **Rain, bird** (under a leaf of its own) **and seeds** (nine grains): stood under water. They should stand on it now, which hasn't been looked at closely.
- **What a gust takes along** in Tide, Canyon, Wood, Bones and High: not to be made out. Wind, Marsh and Heath have theirs.

## Open

- To connect it: `World` (step, tell, colors under the weather, gusts, pressed grass), `Scenes` and `Renderer` (a second `Scenes` for it), `Frame.Picture`. Then `Encounter`: what life says as `Goings`, and where a creature goes to eat (`There.spot(of:)`).
- The countries don't listen to life yet (`hear`): the lights of the marsh, the third voice, the warm stone, the rising cloud, rain and bending stars in the desert. `Goings.signals()` has it ready.
- Everything was made larger after the last close pictures, and the knobs of the bone nest were cut more simply. Look at all of them once more, and at how near to each other things lie.
- Nobody has looked at any of it moving, on a Mac, or on a phone, and its cost hasn't been counted.
