# Drawing somebody

For whoever draws the creatures in Metal. Everything you get is on this page, and you need nothing from the web version. That it is enough has been tried: a small software renderer that only uses what is public here draws all of them as the web version does.

The model for every shader is `Shading.swift`: plain functions, one for each thing below, held against the web version's real shaders at 1,230 pixels (`ShadingTests.swift`).

## How it goes

```swift
let grown = await Task.detached { Grown(likeness) }.value     // 30 to 100 ms: never on the main thread
var beast = Beast(grown, ground); beast.put(x, z, ground)
// every picture
beast.step(dt, t, Now(components, activity, at: second, see: there, wind: wind, you: eye), ground)
draw(beast.grown, beast.seen)
// when it has grown: make the new one beside the main thread, then between two pictures
beast.become(newGrown, ground)
```

- `Grown` never changes: put it into buffers once. A new one an hour is enough.
- `Seen` is new in every picture. All of it is `Float`.
- The world: y is up, x and z lie on the ground, and somebody with heading 0 looks along +z. All colors are linear, 0 to 1.
- `Body.samples` has the 42 of the web version, to draw somebody before there is a life: `Grown(Body.samples[0], day: 3)`, `Now(.greet, feel: [.hunger: 0.8])`.

## What is to be drawn

| What | Corners | Triangles | Pixel | Casts a shadow |
| --- | --- | --- | --- | --- |
| Skin | `grown.solid.corners`, moved by `seen.bones` | `grown.solid.indices` | skin | yes |
| Hair | `grown.hair.corners` with `seen.hair` | `grown.hair.indices` | skin | yes |
| Webs | `grown.webs.corners` with `seen.webs` | `grown.webs.indices` | skin | yes |
| Eyes | `EyeDome.corners`, once for each of `seen.eyes` | `EyeDome.indices` | eye | no |
| Puffs | a square, once for each of `seen.puffs` | | puff | no |
| What one sees through | `grown.clear` with `seen.bones`, `grown.clearWebs` with `seen.clearWebs` | | skin, clear | yes |

Any of them can be empty, and `clear` can be nil. What one sees through comes last, after everything solid in the picture, mixed by its alpha. The rest can come in any order.

**Triangles run counter-clockwise seen from outside.** Metal's own setting is the other one, so say `setFrontFacing(.counterClockwise)`. Draw both sides (`setCullMode(.none)`), and where a pixel is on a back, turn its normal round: `if (!front) n = -n`. The inside of the eggshell that a newborn wears has its normals turned already, on purpose.

**How much there can be.** The most among 2,000 descendants after 8 and 20 generations: 354 bones, 41 pieces, 19,876 corners and 35,440 triangles, 10 eyes, 1,596 corners of hair, 560 of webs, 26 puffs. These are what was seen and no limits: all that is fixed is 26 puffs, and by the game's own rule 128 parts. So make room as it is needed.

## What lies in the buffers

A test holds these sizes (`layouts`).

**`Corner`, 64 bytes.** `Look.h` has another struct of that name.

| At | Type | What |
| --- | --- | --- |
| 0 | `packed_float3` | Where it is, on the body at rest |
| 12 | `float` | `along`: how far along its piece, 0 to 1 |
| 16 | `packed_float3` | Which way it looks |
| 28 | `float` | `around`: 1 on its upper side, -1 below; on something flat from one edge to the other |
| 32 | `float4` | How much each of four bones moves it. Their sum is 1 |
| 48 | `ushort4` | Which bones |
| 56 | `float` | `head`: 1 on the head, 0 elsewhere, in between where they meet |
| 60 | `uint` | Which of `grown.pieces` |

**`Rows`, 48 bytes**, one for each bone: three `float4`, the rows of a matrix whose last row is 0 0 0 1.

```metal
float3 to(Rows m, float4 p) { return float3(dot(m.x, p), dot(m.y, p), dot(m.z, p)); }
float3 at = 0, n = 0; for (int i = 0; i < 4; i++) { at += w[i] * to(bones[b[i]], float4(rest, 1)); n += w[i] * to(bones[b[i]], float4(normal, 0)); }
```

That is the world already. Normalize `n` in the pixel, not here.

**`PieceRows`, 80 bytes**, one for each of `grown.pieces`: five `float4`. Everything in it is the same for a whole triangle, so look it up in the corner's function and hand it on `[[flat]]`.

| Row | xyz | w |
| --- | --- | --- |
| `lit_much` | Color in the light | How much is marked, 0 to 1 |
| `dim_kind` | Color out of the light | Which marking, see below |
| `mark_glow` | Color of its marks in the light | How much it glows |
| `mark_dim_clear` | The same out of the light | How clear it is |
| `what` | x: 0 to 1 a part, and how hard; 1.5 the trunk; 3 and more a leg, 3 + its number | |

**`SkinRows`, 192 bytes**, one for somebody in this picture: `SkinRows(grown.look, seen.skin)`. Twelve `float4`; each is explained in `Seen.swift`.

`head` · `mouth` · `bare_plate` · `bare_dim_blush` · `ink_nose` · `bands_spot_torn_teeth` · `fade_green_cold_sneeze` · `ribs_torn_sore_leg` · `lips_snow` · `wound` (three)

**Hair and webs.** `Ribbons.Corner`, 12 bytes: `along`, `around`, piece. It never changes. `Seen.Place`, 24 bytes: place in the world, then normal. Corner by corner in the same order. `head` is 0 for both, and they need no bones.

**Eyes.** `grown.look.eyes`, 64 bytes each: `pupil`, `iris`, `skin`, `skinDim`. `seen.eyes`, 96 bytes each: `x`, `y`, `z`, `at`, `lid`, `gaze`. A corner p of the dome goes to `x * p.x + y * p.y + z * p.z + at`, and its normal is `x * p.x + y * p.y + z * p.z * 2.4`. Hand on `q = p.xy`. `EyeDome` has a second form with fewer corners for company.

## A pixel of skin

Its two colors begin as the piece's `lit` (a) and `dim` (b). Then these come over them, in this order, each with a sharp edge. `Shading.tones` has every number. Two words used below:
- `h = (rest - head.xyz) / head.w` is where it is on the head, and `m = (rest - mouth.xyz) / mouth.w` where it is at the mouth. Both on the body at rest, so they never swim. `onHead` is `head > 0.5`.
- `u` is `along` and `v` is `around`.

| | What | Where |
| --- | --- | --- |
| 1 | **How much it is marked** (k). Nothing yet | By the piece's kind, below. Not on a face |
| 2 | **A pale face** in a dark coat (`plate`): a shield with a peak of hair in its middle | The front of the head |
| 3 | **Red cheeks** (`blush`) | Two round spots |
| 4 | **Its marks**: a and b go to the colors of the marks by k | |
| 5 | Ribs | On the trunk, along its side, as broad as `ribs` says |
| 6 | A green face | The front of the head, 88% of `green` |
| 7 | Blue ends, 80% of `cold`. Then all of it bluer, and frost on what looks up | Feet from the middle down, parts from .55 on, the snout |
| 8 | A red nose | A ball round the end of the snout |
| 9 | A sore foot, or a stretch of the trunk if `leg` is less than 0 | That leg from .3 down |
| 10 | Three tears with a pale rim | In the space of `wound`, from the pixel's place **in the world**, so they go over fur and shell as well. Not on legs, and not on the face |
| 11 | Its nose, then the mouth: maw, tongue, teeth, and the line of its lips | Round m = 0, by the angle of m |

Then, in `Shading.skin`:

1. `t = tone(f, noise, shade, own, at, n, 0.08)`, and the color is `mix(b, a, t)`. 1 is the light.
2. `pale` with `fade`, then `night`. Old is lighter and of its own hue, never gray.
3. Nobody is darker than the night round them: what is nearly black gets a little of its own hue.
4. Snow, if there is any in this country (`lips_snow.w` of it), not on the head.
5. `lamps`, as for everything.
6. What glows by itself: to `a * 1.25 + 0.06`, by `glow` and how dark it is.
7. `away`, `done`.

**Through what is clear** the alpha is `mix(0.86, 0.42, clear) + 0.3 * edge(u - 0.97) + 0.25 * k`.

`noise` in `Shading` is `soft(noise, p)` of `Look.h`. Wherever a function says `edge`, use the one in `Look.h`.

### The kinds of marks

`Shading.marks` and `Shading.line`. Less than .035 of it is none.

| Kind | What | Where |
| --- | --- | --- |
| 0 | None | |
| 1 | Bands | Trunks and parts whose body doesn't say what its marks are like |
| 2 | A saddle over the back | Trunks, the same |
| 3 | Spots, one in each cube of space | Trunks, the same, and eggshells |
| 4 | A sock | Legs |
| 5 | A tip with a jagged edge | Plumes, horns |
| 6 | Ribs of a leaf, and a ring like an eye | Sheets and webs |
| 7 | A rim | Armor |
| 8 to 8.98 | The game's own line from bands (8) over rows of spots to one patch | Anything round |
| 10 to 10.98 | The same on something flat | Sheets |

**Chance has to be `hash` of `Motion.swift`** with three numbers, out of whole numbers only, so that every graphics card gets the same spots:

```metal
inline float3 chance3(float3 p) {
    uint3 q = uint3(int3(floor(p * 256.0f + 0.5f))) * uint3(1597334677u, 3812015801u, 2798796415u);
    uint n = (q.x ^ q.y ^ q.z) * 1597334677u; n ^= n >> 15;
    uint3 o = n * uint3(2246822519u, 3266489917u, 668265263u); o ^= o >> 13; return float3(o >> 8) / 16777216.0f;
}
```

### How soft an edge is

The plain functions have no neighbors, so there an edge has no width. In the shader it is as wide as a pixel. Everywhere that is `edge(x)` of `Look.h`, but for four places. There `s` jumps or is much steeper than the edge, so the width comes from `s` itself and not from what `fract` makes of it:

| Where | Instead of `edge(x)` |
| --- | --- |
| Kind 1, `s = u * bands + .16 * v` | `ramp(-1, 1, x / (fwidth(s) * 1.6 + 1e-4))` |
| The game's line | `ramp(-a, a, x)` with `a = mix(fwidth(s) * 1.1 + broken * fwidth(far) * 3 + 1e-4, fwidth(patch) * .75 + 1e-4, one)` |
| Ribs it feels, `s = u * 13 + .6 * v` | `ramp(-1, 1, x / (fwidth(s) * 2 + 1e-4))` |
| `step(...)` | Stays as hard as it is |

Work out every `fwidth` outside of any `if`. In a branch that not all four neighbors take it isn't defined.

## A pixel of an eye

`Shading.eye`, with `q` from -1 to 1 across the dome.

- `lid`: how far it is open, how it slants (already so that a half-shut one is level for whoever looks at its face a little from above, and no scowl), how far it is pushed up from below (shut tight), and how glad (pushed up in a curve).
- `gaze.xy`: where it looks. `gaze.z`: how large its pupil is now.
- `skin.w`: what its pupil is like, from a slit (0) over small and round (.4) to one that fills it (1). Less than 0 is a round one of the size in `pupil.w`. `skinDim.w`: white round the iris.
- Order: iris, pupil, its dark middle, white, the shadow of the lid, night, one light and a small one, glow, pale. Then the lid in the skin's two tones, and last its line.
- The eye keeps its own light: `night(c, 0.9)`. Only the lid asks `tone`.

## Puffs

`seen.puffs`: place, and radius in w. A disc that always looks at us; drop what is further than 1 from its middle. Two tones without any shadow: with u across the disc, `t = step(-.35, u.y + .35 * u.x)`, and the color is `mix(cloud2, mix(cloud, 1, .35), t)`, then `done`.

## Eggs

`Egg` is drawn like something that stands still: `egg.corners` (24 bytes: place and normal) moved by `egg.place` (`Rows`), pixels by `Shading.egg` and `egg.shell` (80 bytes). Then `tone` with .08, `night`, snow, lamps, `away`, `done`, as for any surface.

## For everything else

| | What for |
| --- | --- |
| `seen.middle`, `seen.head` | What a camera follows: middle and size, head and its radius. Also where its own shadow map has to look |
| `seen.low` | Over .4 it lies: press the grass down at its middle, `grown.broad * 1.6 + 0.1` round |
| `seen.heard` | What happened in this step: a touch, a breath, a sigh, a sneeze, a foot that came down and where. While it acts also `bite`, `chew`, `swallow`, `call`, `thump`, `splash`, `scrape`, `snap`, `says`. `saying` is what of it comes out of its mouth, see "Voices". For sound, haptics and tracks |

## Acting it out

An action of the game is a small play: it begins, goes on for as long as it must, and ends, and it can be broken off at any moment. Whoever draws only says what is done, with whom and with what:

```swift
var stuff = [Stuff(1, .cloth, at: there, size: 0.35, ground), Stuff(2, .ball, at: here, size: 0.12, ground)]      // kept by the world
// every picture, first everybody, then everything
let her = Performance.Other(otherBeast)                       // or .init(at: ground before the camera, head: the camera, player: true)
beast.step(dt, t, Now(components, acting: activity, at: second, other: her, thing: 1, spot: place, hand: finger, you: eye), ground, &stuff)
Stuff.step(&stuff, dt, t, wind: wind, bodies: beasts.flatMap(\.balls), ground)
```

- Without an activity, or with the old `Now(components, activity, at:)`, all is as it was.
- It walks by itself while it acts: don't send it anywhere with `go`. Who only stands by can still be sent.
- Of two, each is stepped with the same action and the same start, one of them with `itself` false.
- `endSecond` matters: it finishes in time, and hurries if it has to. Nil goes on for ever.
- `spot` is the place that belongs to it: water, shelter, where the sun falls, the end of a race (the same for both), where a voice or the light comes from. `hand` is where the finger is, or the food, the spoon, the brush. `declined`: it is asked, and won't. `won`: how a race or a quarrel ends for it. `trust`: how far it trusts whoever it is with, if the game knows.
- What can't be found out may be left out. Then it does as well as it can.
- **Whoever plays** is `Performance.Other.player(eye: camera, before: beast, ground)`. Ask for that once, as something begins, and keep it until it ends: the camera goes along, and nobody would ever get to it.
- **Where a hand belongs that holds something out**: a little before `beast.muzzle`, which is its mouth or the front of its face, as it stood when that began.
- **How large its blanket is**: any size will do. Whoever gets it put round them makes it theirs while it comes down (`Stuff(1, .cloth, at: there, size: 0.5, ground)` is fine).
- **Of two who do something together** the larger one goes round behind the smaller, as long as `you` is given. Nothing has to be done for that.
- `Action_Tumble` with somebody: first one goes over, and then the other. It is the only action that is acted out with the old `Now(components, activity, at:)` as well, because nothing else is head over heels.
- Only who has something that holds air soars (a glider, or sheets on its back). The others leap, or lean into the wind.
- When nothing is done, `now.performance = Performance("CurlUp")` and the others in `Performance.idles` can be seen all the same: `CurlUp` in fear or cold, `LookOut`, `Wait` (`spot` is where somebody comes from), `Drink` (`spot` is the water), `Wake`.
- **How** it is done is in `Performance.manner`, and comes from states, traits, skills and age (`Components.manner`). Never from who it is.

## While nothing happens

Two with the same body are told apart by what they have become, and that shows most while they do nothing. Give `you:`, the place you look from (the camera), in every picture, also in those without an activity:

```swift
beast.step(dt, t, Now(components, nil, at: second, see: there, wind: wind, you: eye, trust: trust), ground)
```

| | On one side | On the other |
| --- | --- | --- |
| `Trait_Trustfulness`, or `trust` | Comes nearer by up to a body length, faces you, looks at you for four seconds at a time, its eyes go soft and shut once | Draws back almost as far, stands with its side to you, ears back; glances of half a second, twice as often |
| `Trait_Curiosity` | Head and ears up; looks far round | Low; looks at the ground before it, and behind itself |
| `Trait_Vigor`, age, size | Treads, hops, shakes itself, one small thing every few seconds | Sits down after five seconds, lies down after twenty; sighs, yawns |

- `trust`, 0 to 1, is how far it expects well of whoever plays. Life knows that, and where it isn't given, how far it trusts anybody takes its place. With it, a shy one that has come to trust **you** shows it.
- It takes a few steps by itself, never more than a body length from where it was put. Who sends it somewhere (`go`) goes before that.
- What it feels goes before all of this. Who is ill, afraid or sulks has no time for it.
- Without `you` all is as it was.

## Voices

Everybody has a voice that comes of its body and genes, made of numbers like the wind (`Voice.swift`): who is large is deep, who is broad is rough, who is soft is breathy, and its call goes up and down by steps of its own.

```swift
var speaker = Speaker(rate: rate)                              // lives on the loudspeaker's own thread, beside `Soundscape`
// every picture, on the main thread: who says what
for h in beast.seen.heard { if let s = h.saying { tell(s, grown.voice, loud, right) } }
// on the loudspeaker's thread: first what it was told, then the sound
speaker.say(s, by: voice, loud: loud, right: right)
soundscape.render(left, right, n); speaker.render(left, right, n)      // adds to what is there
```

- `Voice` and `Saying` are small values and can be handed over as `Hearing` is. Give each of them a number, so that nothing is said twice.
- `render` asks for no memory and waits for nobody. Six can speak at once; the seventh takes the place of whoever is nearly done.
- `loud`: 1 is near by. `right`: where they are in the picture, 0 to 1. `speaker.loud` is for all of it.
- When they speak is decided here: under a hand it goes on and on, in a game it laughs now and then, and while nothing happens only whoever trusts you says a word. Without acting, and without `you`, nobody says more than before.
- `Egg` says nothing yet.

## Things

What somebody carries, pushes or eats is in the world and not in the creature. `Stuff` is one such thing. Whoever holds it moves it, so **where it is and how it lies is always in the thing itself**, whether it lies somewhere or is in a mouth:

| Kind | Draw it | What is where |
| --- | --- | --- |
| `cloth` | `thing.cloth!.corners`, new in every picture, with `Cloth.indices`. Both sides | 169 corners of 24 bytes (`Seen.Place`: place in the world, then normal), 288 triangles. `Cloth.marks`: 0 to 1 across and along, for stripes and a hem. Needs no matrix |
| `ball`, `food`, `quick`, `other` | Your mesh, about 1 from its middle to its edge, moved by `thing.place` (`Rows`) | `at` is its middle. It turns as it rolls, and keeps lying in the mouth as it lay |
| `crumbs`, `box`, `high`, `nest` | The same | `at` is the middle of its foot. `high` is how high it is, in metres, so the mesh is `high / size` high. A box is open toward its `heading` (+z of the mesh) |

- `much`, 0 to 1: how much of the food is left (`place` gets smaller by itself, and is nothing at 0; then take it out of the list), and how much of a nest is done.
- `held`: somebody has it. Nobody else should take it then, and the world shouldn't move it.
- **Nothing goes through anybody** (`Solid.swift`). `beast.tubes` is where a body is in this picture: trunk, head, legs and all that hangs on it, as tubes that are thicker or thinner at each end. Give them to `Stuff.step(tubes:)`, and a ball or something to eat bounces off a body along its whole way, is moved aside by whoever walks, turns or lies down where it lies, and slides over them in a hand. Whoever takes or bites something does so at its surface. Whatever new thing or movement comes, it comes with its clipping measured (`NothingGoesThroughTests`, `app/README.md`).
- **The blanket they have on.** `beast.wears` is its id. It isn't a free cloth then, but laid over the body as that is in this picture, so nothing comes through; draw it like any other cloth. Wings, sails, spears, horns and thin legs go through it on purpose, as through slits. Who stands upright has it round its shoulders.
  - It comes off by itself. Whoever begins something that nobody does in a blanket (playing, climbing, swimming, going to meet somebody) shakes it off first, in about a second, and then does that. Who does nothing has had enough after two and a half to seven minutes, and one minute is enough if another action begins. Who sleeps, is afraid, cold or ill keeps it. So `Signal_Cover` may last as long as it likes: what is seen goes by `beast.wears`, and not by that.
  - **If the rules know who is wrapped up** (`Being.wrapped`), say so in every step: `now.wrapped = !being.wrapped.isEmpty`. Then that alone counts: it keeps the blanket on whatever it does, and about a second after that ends it shakes it off, or lets it slide down in its sleep. Leave it nil, and it goes by itself as above. Somebody who is wrapped up already when the game opens: `beast.wrap(in: id, &stuff)`, once.
  - `beast.unwrap(toward:)` takes it off at once. Whoever takes it off with a finger has to tell the rules, or those still say it is on.
- **A hand on them.** Two things to say, and the body answers at once, over whatever it is doing. Life needn't know of it, and nothing of it is an action.

```swift
let place = beast.tapped(at: p)        // a tap: once, where the ray meets its skin. Answers .nose, .cheek, .crown, .ear, .back, .belly, .tail, .foot or .hard (a horn, a shell), for the sound
now.palm = p                           // a hand that lies on it or strokes it: in every step, where it is now. Nil as soon as it is gone
now.you = eye; now.temper = temper     // as always: who it is decides how it answers. Whoever trusts you leans into it, whoever doesn't shrinks from it
```

  - `tapped` takes the place of `touch()`, which only knows one answer. Six taps in four seconds are too many: it turns its back for eight seconds.
  - `palm` may be given as soon as a finger rests on it, long before life has said anything. When `Action_Cuddle` begins, give the same place as its `hand`, and go on giving `palm`: once it is gone, it looks for the hand.
  - Stroked from its tail to its head, its coat stands up, and it shakes that into place afterwards. Held without moving, it gets heavy.
  - Asleep: the first tap moves an ear, the second opens its eyes half, the third wakes it for a moment. Whether it gets up is for life to say.
  - Without a finger (words, a switch): `beast.somewhere(.ear)` is where that is on it, or nil if it has none.
  - Don't turn it or send it anywhere while `palm` is set or for two seconds after a tap: it may be using its feet.
- **A finger on the blanket**, or on anything else in the list. Three calls, and between them `step` as always:

```swift
if let far = stuff[i].hit(from: eye, along: ray) { stuff[i].take(at: eye + ray * far) }     // finger down. Asked before the body is, since it lies over that
stuff[i].move(to: there)                                                                     // in every picture, also while the finger rests
stuff[i].drop()                                                                              // finger up
```

  - It is taken at the corner or the place of its edge that is nearest, and hangs from there. `there` is a place in the world: keep it as far from the eye as it was taken, or let it rise a little toward the eye, so that it can be lifted over somebody.
  - Let go above somebody, it comes down on them and they have it on (`wears`). Let go elsewhere, it falls and lies there.
  - Taken while somebody has it on, it slides off after the finger, and is free as soon as little of it is left on them.
  - Taken while somebody has it in their mouth, they hold on and pull in jerks; who is light is drawn along. `stuff[i].tug`, 0 to 1, is how hard it pulls now: for a tap that one feels.
  - A ball or food is simply where the finger is, and flies on as fast as the finger was.
- **With what it holds** is decided by what it has: a mouth or a snout first; else a tail that is long and soft enough, curled round it; else against the front of its face. A blanket is held by three points of its edge, and the rest of it drags.
- A country without a thing in the list still shows something: it eats off the ground, hops about, or looks.
- To put a thing somewhere else, make it anew there. Setting `at` is enough for all but cloth.
- Casting a shadow is worth it for the blanket: it is as large as they are.

## Numbers to begin with

Six pixels. Each is a corner of `grown.solid` of somebody grown, so its `rest`, `along`, `around`, `head` and piece are there. `t` 0 is out of the light. By day `dim` is 0 and the veil doesn't count; by night `dim` is 1 and the veil (.27468, .48515, .57758). No snow, no lamps, no air, and not yet through `done`.

| Who | Corner | What it feels | What it is | t | Hour | Color |
| --- | --- | --- | --- | --- | --- | --- |
| pip | 9854 | nothing | Black sock | 0 | night | .01278 .01039 .06599 |
| cobble | 3122 | `open` .9, `smile` 1 | Nose | 0 | day | .01059 .00779 .01773 |
| cobble | 5968 | `ribs` 1 | Shell | 1 | night | .00378 .06102 .09648 |
| pip | 9536 | `green` 1, `fade` .4, `smile` -1 | Face | 0 | day | .39197 .50518 .30307 |
| umber | 6609 | `cold` 1, `sneeze` 1 | Snout, noise .52979 | 0 | night | .08088 .18139 .47322 |
| umber | 7346 | `sore` 1, `leg` 1 | Foot | 1 | day | .93 .13 .13 |

All 960 pixels of skin and 270 of eyes are in `Tests/MorrowBeastsTests/Numbers/shading.json`. `ShadingTests.swift` shows how to read them. They come from the web version's shaders on this computer's graphics card, by `tools/web.mjs`.

Not held against the web version: `Shading.egg`, which is translated but has no pixels to compare with; how soft edges come out; and shadows, air and lamps, which are `Look.h`'s.
