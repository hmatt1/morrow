# What lives there

Connected to real life: what `Seen` says is there appears in the country, and whoever lives there goes to it.

| Who | Does what |
| --- | --- |
| `Encounter.tell` | passes all of `Seen` to `World.tell`. After nobody has looked for a while nothing arrives: it is there |
| `World.tell` | keeps what is at a place of this country (life tells of all ten at once), and says each signal and its level by `hear`, to the weather and to the country. What is over is said once more, as 0 |
| `Encounter.beside`, `stuff` | whoever does something with such a thing goes to it, from the bank and not with its back to us. Then it acts with the very thing (`Beasts/DRAWING.md`): `Action_Eat` bites into it, and `Action_ChaseOff` creeps up, leaps, looks under itself and then after it. With the leap the animal is gone (`World.leap(at:)`), and when it sits again it all begins anew |
| `World.thing(id)` | where a thing is now, as a `Laid`, for whoever acts with it |
| `State_Intact` | how much of it is left |

What the countries listen to: the marsh `Signal_Fireflies`, the canyon `Signal_Echo`, the heath `Signal_Heat`, the wood `Signal_Sunshaft`, the high meadow `Signal_Cloud`, the desert `Signal_WarmRain` and `Signal_SkyLights`, and as before the tide `Signal_Tide` and the terraces `Signal_WarmRain`.

`Dwelling.of(country)` is the list for a country, `Place.there()` makes it something to draw, `There` lets it live, `Weather` is rain, snow and gusts. What can come where is from the ontology (`there.json`, by `tools/there.mjs`), and a test holds the two together.

## Stands

| Country | What comes |
| --- | --- |
| Wind | butterfly, minnow, berries, nest |
| Tide | crab, minnow, mussels, nest |
| Marsh | butterfly, minnow, bird, seeds, nest |
| Canyon | minnow, lizard, thorn fruit, nest |
| Snow | minnow, bird, seeds, nest |
| Wood | minnow, bird, seeds, nest |
| Heath | butterfly, minnow, berries, nest |
| Rain | minnow, bird, seeds, nest |
| Bones | minnow, lizard, thorn fruit, desert flower, nest |
| High | butterfly, minnow, berries, nest |

Weather for the eight without their own: it falls (Wind, Tide, Marsh), dries up on its way (Canyon), drips from the leaves (Wood), steams (Heath), is seen from above (High), or is only dry thunder (Bones). Snow lies in Wind and Marsh.

An apple, a cheese, a brush and a cardboard box that life speaks of are real things in `Encounter.things`, in every country. The box is as large as whoever lives there needs it, and so is a nest (`Visit.fits`), which lies beside or behind them. Neither a box nor a nest nor what lies there is put where rock hides it, and the camera looks for a side from which neither rock nor box is before the creature (`Hidden.swift`).

Rain, snow and wind are seen and not heard: nothing one hears goes on without an end. `Scenery.sounds` (`Sounding`, in `Sounds/Tones.swift`) says what goes on there, for the single sounds of each country (`Sounds/Details.swift`): one at a time, seldom, only what is there, and never while somebody does something.

**Taken out**, because it couldn't be made out: what a gust takes along in Tide, Canyon, Wood, Bones and High. Wind, Marsh and Heath have theirs.

## A finger on the land

`Encounter.finger(at:)` is all there is to call: where a finger is in the picture (0 to 1 from its left and its top), with every touch; `nil` when it is gone. If it comes down on somebody, on the ball or in the sky, nothing comes of it here. Else the land answers in the next step, whatever `Hands` makes of the same finger and whatever life says later.

| Part | What it does |
| --- | --- |
| `World.meets` | where the finger meets the land or the water. As long as it doesn't move it stays on its place, also when the picture goes along with somebody |
| `Finger` (Kit/Finger.swift) | the places it has been at, a ring that runs outward from where it came down, and what flies up. Plants part at once, stay so for a second and close within another |
| `finger_at` in Look.h | bends everything that is drawn with `sprout`, the grass and the rice. Outside of a circle round the finger it costs one comparison a corner |
| `finger_on` in Look.h | how much it lies on the ground itself: dark between the blades, wet in the marsh, a print in moss, warmth that comes up through the heath's cracks |
| `Scenery.ring`, `Scenery.line` | water touched at a place, and a line drawn: each country knows where its water is, and snow keeps the line. In Tide, Bones and Canyon it is pressed into `Tracks` |
| `Turf.of(country)` | what flies up there, and which sound it has (`Tone`, in Sounds/Tones.swift) |
| `World.fingered` | where it is, or was up to 2.2 s ago: whoever lives there looks there, before life says anything |

A finger that comes down on the land near whoever lives there is busy with the ground, and `.look` does nothing meanwhile. On any other land a tap answers as well, but as soon as it is drawn it turns the camera and lets go of the ground (`Encounter.finger`, `Pointing`).

What stands or lives there, far hills and the sky answer a tap by what they are made of: [TAPS.md](TAPS.md).

### What only one country does

`Scenery.down(_:on:_:)` is called when a finger comes down, on ground, on water or on a wall, and the country answers at once. `Scenery.wall` says where what stands upright is met, how that sounds and what comes off it. A sky that answers says so in `answers(sky:hour:)`, and is told by `sky(_:_:)` where the finger is as long as it is there; the camera holds still for that. Where an upright thing says `plays`, a finger that has begun on it goes on to the others (`Upright.which`), and the camera holds still as well. If `under` says that it was one of its own things, `touch` is asked when the finger has gone, and says whether life is to hear the country's word.

| Country | One touches | What happens | Life hears |
| --- | --- | --- | --- |
| Wind | a seed head (`Heads`, listed in `Dwelling.heads`), or draws through some | It bursts, a gust goes that way and takes 26 seeds along. New ones have grown after 39 s. A gust as strong as the country's word bursts them, too | its word, after a tap |
| Tide | sand | One wave runs up to the finger within 1.9 s and no farther, takes the tracks, and runs back. Nobody leaves for the dry rock because of it | nothing |
| Canyon | a wall, or the tower | The knock runs along the bands, 0.95 s later the other side answers, and after 2.7 s the third voice | its word, after a tap |
| Snow | a fir | It lets its snow go: a small cloud of it comes down, and what has fallen lies before it | nothing |
| Snow, at night | the sky | The lights bend to the finger, take the color of an answer there, go after it a little late, and stay 1.6 s where it was. After a tap the answer runs outward from there | its word, after a tap |
| Wood | the ground in the pool of light, and draws | The light comes along, never into a trunk or the pool. The glade is where the light is, so whoever wanders or does nothing goes after it | nothing |
| Rain terraces | a large leaf | It tips, and lets its water go: all it has, or dew. Whoever is under it drips for 2.4 s | nothing |
| High meadow | the sea of clouds, or the meadow's very edge | One cloud comes up to the finger, over the edge if it is near that, and sinks again after 4 s. Touched once more meanwhile, all of them come | its word, at that second touch |
| Bone desert | a rib | It rings, trembles and is light for a moment. Each of the 19 has its own note, the longer the lower (`Bones.notes`). A finger drawn across them plays one after the other. If it comes down on one farther off than 21 m that rings as well, but drawn from there it turns the camera | nothing |
| Marsh, heath | a flower, a stone | as before | as before |

### How one finds out

Nobody is told. Until somebody has found what a country does, it does that by itself now and then, smaller, somewhere one sees it (`Kit/Signs.swift`): the first time after 9 s, then every 17 to 25 s, and after six of them every 75 s. One hears it softly, and whoever lives there looks over if they have nothing else to do. Never while a finger is down or was 6 s ago, nor beside an egg, a goodbye, or somebody who is afraid. `Kept.found` remembers in which countries it has been found, and there are no more signs there.

| Country | Its sign |
| --- | --- |
| Wind | a seed head nods and lets some seeds go |
| Tide | something stirs in the sand, and a wave comes up to there |
| Marsh | the nearest flower stirs, and there is a ring in the water under it |
| Canyon | something small falls from the tower or a wall, and the bands say so a little way |
| Snow | a large fir lets some snow go. At night the lights come down somewhere |
| Wood | the light goes a step to one side and comes back |
| Heath | the cracks glow up to a place as if a finger lay there |
| Rain terraces | a leaf dips and lets some drops go |
| High meadow | one cloud puts its head up |
| Bone desert | one rib hums |

## Open


- On the heath one stone always glows, also while life gives no `Signal_Heat`. What life says only makes the warmth go on to another one. That is meant to be so, and the light in the wood is the same.
- There is no line for rain or thunder.
- The finger's shaders have been compiled and drawn on a PC only. What they cost on a phone isn't known.
- Nobody has looked at any of it moving, on a Mac, or on a phone.

## What it costs

Counted in the PC's renderer at 1179 by 2556, everything that can come at once with a nest, and a thunderstorm:

- At most 9,500 triangles in the picture (the heath, whose steam is balls) and 3,200 in the small shadow map. Wind country alone draws 203,000 in all passes.
- At most 0.04 of a picture in shaded pixels, and 0.16 with twelve nests round somebody. Wind country alone shades 1.9.
- In triangles and shaded pixels nothing that lives there, no weather and nothing that happens lifts a country above Wind country. The high meadow and the wood shade more than it on any day (2.2 and 2.3). The risen cloud hides more than it costs (2.2 pictures before, 1.2 with it), and the desert in the rain is at 1.8.
- 0.04 ms more on a PC's processor for a step and a picture at the most. While the sky turns dark a single picture took 0.6 ms at the worst, and 0.3 without weather. These are not a phone's, and lightning by itself wasn't timed.
