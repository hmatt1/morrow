# What lives there

Connected to real life: what `Seen` says is there appears in the country, and whoever lives there goes to it.

| Who | Does what |
| --- | --- |
| `Encounter.tell` | passes all of `Seen` to `World.tell`. After nobody has looked for a while nothing arrives: it is there |
| `World.tell` | keeps what is at a place of this country (life tells of all ten at once), and says each signal and its level by `hear`, to the weather and to the country. What is over is said once more, as 0 |
| `Encounter.follow` | whoever does something with such a thing goes to it. `Action_Eat`: until its nose is there, and never with its back to us. `Action_ChaseOff`: it creeps up, holds still, and leaps; the animal is gone (`World.leap(at:)`), and when it sits again it all begins anew |
| `World.thing(id)` | where a thing is now, as a `Laid`, for whoever acts with it |
| `State_Intact` | how much of it is left |

What the countries listen to: the marsh `Signal_Fireflies`, the canyon `Signal_Echo`, the heath `Signal_Heat`, the high meadow `Signal_Cloud`, the desert `Signal_WarmRain` and `Signal_SkyLights`, and as before the tide `Signal_Tide` and the terraces `Signal_WarmRain`.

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

- Snow country doesn't listen to `Signal_SkyLights` yet, nor the wood to `Signal_Sunshaft`. Ordinary rain isn't seen in Snow country and on the terraces, which have weather of their own.
- On the heath one stone always glows, also while life gives no `Signal_Heat`. What life says only makes the warmth go on to another one.
- Rain and thunder can't be heard, and there is no line for them.
- The leap is a dash. `stalk` and `eat` in `app/Beasts` can do it better as soon as the game acts things out.
- Nobody has looked at any of it moving, on a Mac, or on a phone, and its cost hasn't been counted.
