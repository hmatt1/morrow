# Playback contract · final choices

**Complete set: 345 individual CAFs** — 67 in the locked bank below, plus 60 country events, 51 handling sounds, 33 footsteps, 75 material answers and 59 additional voice gestures. All names in this document are literal file stems or the explicit combinations given below. Nothing outside `app/` goes into the game.

**First bank ready: 67 files.** Warm porcelain egg, soft earth grass, quick Pip. The filenames below are final. There are no lettered versions or old effects in `app/`. Use **only** `app/` as the source of bundled sounds. No wind, continuous ambience, synthetic background noise or automatic music. Silence between events is intentional. This is a replacement, not another layer over the original sounds.

### Read the tables literally

All files are 48 kHz mono signed PCM16 `.caf`. `name ×3` means `name-1.caf`, `name-2.caf`, `name-3.caf`. Shuffle each family's bag, no immediate repeat across a refill. A single name without × or a range is `name.caf`. **Only** `egg-01` through `egg-12` use two-digit numbers, in order. All gains below are linear, not dB. LUFS is the authored level for reference, **do not normalise again**. Unless a gain is given use 1. Draw rate and brightness independently and uniformly once per trigger; pitch = playback rate, 1 = recorded. Brightness = cutoff range in **kHz** for a one-pole low-pass, `out += (1−exp(−2π*cutoffHz/outputRate))*(in−out)`, zero state per new sound. For an exact reference use 1 and bypass it. Never rescale the haptic or event time with the playback rate.

Haptics are iOS impact **style + intensity 0…1**. Use the game's existing `Feeling` events first: **one** impact per contact even if two systems see it. “None” means no new motor event. Only a user's hand gets feedback. Never vibrate for idle behaviour, distant signs, playback of a save, a tutorial hand or an NPC. Respect the system and user switches.

### Shell · 18 files

| Stem | Fire once when | LUFS; gain | Rate | Brightness | Haptic |
|---|---|---|---|---|---|
| `egg-01`…`egg-12` | `.tap` at actual new `cracks.count`, not total audio event count | −34.1→−30.3 | 1 | 6–10 | light `.3+.7*loud`; from #4 rigid `.25+.75*crackLoud` **28 ms later** |
| `flake` ×2 | first visible loose piece lands from #3 onward; once per tap, fallback +140 ms if a shard flew | −37.8; .84 | .96–1.04 | 5–9 | none; skips included |
| `knock` ×2 | `.knock` from inside, only when emitted by egg logic | −34.1; `sqrt(loud)` | `clamp(high,.94,1.06)` | 3–5 | only if felt, light `.45+.55*loud` |
| `eye` | #8, when eye actually rises, nominal +300 ms; cancel if it ducks again first | −33.8 | .99–1.01 | 5–8 | none |
| `burst` | `.breaks` at `Chapter.falls`, .75 s into breaking; **not** also on #12 | −27.7 | 1 | 7–10 | heavy 1 at 0, rigid .9/.6/.75/.4 at +45/105/190/310 ms absolute |

Carry the tap index with each queued `.tap`, including after restoring an egg. Silent on restore. The `.crack` sound is inside the corresponding tap; keep its felt event but mute its old synthesis. #7 already lifts the lid, #8 throws it, #10–12 run the seam. No timer-generated replies. Protect the burst from voice stealing.

### Hand, objects and controls · 41 files

| Stem | Fire once when | LUFS; gain | Rate | Brightness | Haptic |
|---|---|---|---|---|---|
| `grass` ×3 | grass receives a press | −36.8; force | .965–1.035 | 3.6–5.2 | soft .20 |
| `water` ×3 | finger touches water, not a walking splash | −34.8; force | .95–1.05 | 4–7 | soft .24 |
| `snow` ×3 | press into snow | −34.8; force | .96–1.04 | 3.6–5.6 | soft .28 |
| `stone` ×3 | plain stone ground struck | −34.8; force | .97–1.03 | 5–8 | light .32 |
| `rib` ×3 | a new rib rings; allow overlap across adjacent ribs | −34.8; force | see below | 4.6–7 | light .29 |
| `catch` ×3 | ball enters hand; fade roll over 30 ms | −32.4 | .96–1.04 | 3–5 | light .50 |
| `bounce` ×3 | ball lands on grass, suppress within 65 ms or strength <.12 | −32.4; `sqrt(strength)` | .95–1.05 | 4–6 | soft `.25+.6*strength` |
| `roll` ×3 | ball starts moving on ground, not every frame | −36; `min(1,speed/2.5)` | `.8+.32*min(1,speed/3)` | 3–5 | none |
| `fall` ×3 | apple first lands, not when Feed is pressed | −32.4 | .96–1.04 | 3.8–6 | soft .30 if hand dropped it |
| `bite` ×3 | teeth breach apple skin at the bite marker | −30.5 | .975–1.025 | 5–7.5 | none |
| `chew` ×3 | start of a chew gesture, ≥440 ms from prior chew | −33 | .955–1.045 | 3.5–5.5 | none |
| `whistle` ×2 | actual call event, nominal +150 ms after Call if simultaneous | −29.6 | .993–1.007 | 5–7 | none; button owns feedback |
| `call` ×2 | accepted Call press | −35.1 | .995–1.005 | 4–6 | light .45 |
| `feed` ×2 | accepted Feed press | −35.1 | .995–1.005 | 4–6 | soft .34 |
| `play` ×2 | accepted Play press | −35.1 | .995–1.005 | 4–6 | light .38 |

On `own.taps` change read `own.struck`, **not** `soil` (drag). Map `.grass/.water/.snow/.stone/.bone` in order to the first five rows. Force = `clamp(own.force,0,1)` (normal 1, signs .35); initialise counters silently. If an object replaced the ground strike, emit only the object. No retrigger for a held finger. Strength = `clamp(normalImpactSpeed/4,0,1)`, speed in world units/s. Keep roll gain current, fade 30 ms if airborne/stopped; for prolonged rolling trigger a different shot after .92 s of **source** time only while moving, never loop a buffer. Never duplicate the old `.thud`, whistle or mouth sounds. Disabled buttons are silent.

**Ribs**: longest reference is C at 261.626 Hz. Use exactly `own.note`, not a random interval. Preferred: cache 19 ×3 variants off the audio thread, pitch the ringing layer without shortening the 9 ms attack or .58 s tail. For each length-sorted rank `i=0…18`, `f=261.626*[1,1.125,1.25,1.5,1.6667][i%5]*2^floor(i/5)`. Sum sinusoids at `f*[1,2.69,5.12,8.4992]` with gains `[1,.486,.306,.135]`, exponential amplitude decays `[111,75,51,34]` ms, omit >12 kHz. Mix the first 32 ms of a random `rib` file underneath at .26, fading the last 10 ms; 9 ms cubic attack on the sum. Match the 400 ms RMS of the reference and trim up to 3.6 dB across 880–3140 Hz. If porting later, pitch-shift the reference at fixed duration; **don't play a whole shot at 12× speed**.

### Pip · 8 files

| Stem | Fire once when | LUFS | Rate | Brightness | Haptic |
|---|---|---|---|---|---|
| `pip-hello` ×2 | a greeting starts; not each syllable | −25.6 | .975–1.025 | 6–10 | none |
| `pip-pet` ×2 | accepts a stroke and purrs; ≥1.3 s apart | −29.4 | .96–1.04 | 4–6 | none; hand owns the soft stroke |
| `pip-no` ×2 | refusal starts | −26.5 | .98–1.02 | 5–8 | soft .50 only for a direct refusal |
| `pip-sleep` ×2 | transitions to sleep, never a breathing loop | −30.4 | .96–1.02 | 3–5 | none |

### Mixer

Preserve `.ambient`, settings, ring switch and route-change handling. Decode off-thread; no file reads, locks or allocation in render. Advance source frames by `rate*48000/deviceRate` using a suitable rate converter. On interruption resume counters without replaying past taps. Equal-power mono pan `L/R=sqrt((1∓p)/2)`, with p in ±.35 for nearby things and Pip near centre; **not** unity to each speaker. Fixed voice slots: four contacts, two shell tails, protected burst, one foreground voice. Steal the quietest tail with 12 ms release, interrupt a syllable with 25 ms release. Duck props and hand 3 dB under speech, 22 ms down/180 ms back. No extra reverb. Linked output limiter ceiling −7 dBTP, 3 ms lookahead, 100 ms release for unexpected stacks. All random variations and scheduling are presentation only; do not mutate game state.

## The ten countries · 60

One extra **shared** country slot, never one per species. No loops, wind, precipitation layer, background generators or scheduled music. These are optional punctuation, not instructions to spawn animals or change the simulation. Use time of day in the world. Concatenate the prefix, `-`, then **one** suffix from the appropriate column: e.g. `marsh-marsh-frog.caf`. Each cell runs **near / middle / far**, one take each. Offscreen calls are colour, not new actors. Onscreen activity must agree with `Seen` and what is still there.

| Place → prefix | Day | Night | Eligibility / coincidence |
|---|---|---|---|
| Wind → `field` | seed-fall / butterfly / meadow-call | berry-drop / cricket / hedge-reply | Use exposed heads, butterfly or berries only while present. Under snow omit all three and the insect. No gust sound. |
| Tide → `tide` | crab / mussel / gull | rock-pool / shell-drain / breaker | Crab or mussel on exposed sand, pool only with water, drain on ebb, one breaker on rising Tide. |
| Marsh → `marsh` | reed-dew / stilt-bird / bog-call | lantern / marsh-frog / rushes | Lantern only for Fireflies; stilt-bird when drawn. Omit frogs and insects over snow. |
| Canyon → `canyon` | lizard / ledge / ridge-call | thorn / dry-crack / red-reply | Lizard and thorn fruit when present; red-reply only during Echo. Never interrupt a wall answer. |
| Snow → `snow` | fir-shed / snow-bird / river-ice | frost / lake-bend / sky-lights | Laden fir, drawn bird, frozen water or visible lights respectively. A bare fir cannot shed. |
| Wood → `wood` | fern / woodpecker / canopy | tree-drop / old-trunk / owl | Moving fern; allow canopy in a Sunshaft, drop after rain, trunk in dry weather. |
| Heath → `heath` | cinder / vent / lava-bowl | lava-pop / cooling-rock / deep-heave | Vent on a drop reaching heat, bowl/pop/heave during Heat, cooling-rock as Heat falls. |
| Rain terraces → `rain` | leaf-tip / terrace / rain-bird | leaf-cup / pond / spill | Terrace and spill with WarmRain, cup and tip while wet, bird after it clears. |
| High meadow → `high` | bee / pollen / lark | bent-stem / hill-cricket / below-cloud | Insects on uncovered turf only, below-cloud when Cloud rises. |
| Bone desert → `bones` | sand-slide / desert-lizard / rib-answer | dry-pod / rib-cools / dry-thunder | Lizard and pod when present. Thunder only with WarmRain; suppress thunder under SkyLights. No rain wash. |

**One clock, no backlog.** First opportunity after a uniform 9–17 s of uninterrupted viewing, then draw a fresh uniform 16–28 s after **each attempt**, including a miss. At an opportunity pick near/middle/far/silence with probabilities 35/30/20/15% by day, 20/25/20/35% by night. This yields about 2.3/1.8 events per minute before exclusions. No immediate repeat, no reroll of an ineligible result. No singing (birds, chirring insects, frogs or answering calls) in rain. Reserve the slot for a discovery sign or visible world reply rather than adding an extra random event. Keep existing sign timers, with gain .35. Count a sign as an attempt. Reset on change of country, pause or return from background.

Never during a voice or for 1.2 s afterward, within 6 s of user activity, during the hatch, a goodbye or fear, or while a creature is asleep nearby (within 3 m of the listener or filling the close view). Drop, don't queue. Stop a playing detail over 18 ms **before** a new urgent cue takes its slot; do not delay the animal. No simultaneous country sounds, including weather or signs. Use authored gain, no haptic; near/mid/far levels −36.8/−38.7/−40.2 LUFS, cutoff 5–7/3–5/2–3 kHz, pan to the source within ±.35/.50/.65. Rate .96–1.04 except lantern, rib-answer and sky-lights (.995–1.005). The short, dark return is printed into remote events.

## Things and hands · 51

Each stem below has **×3**. Fire on animation contacts or changes of state, never on receiving the object list, every render frame or a held pose. One haptic for direct handling only; if already handled by the control, omit it.

| Stem | Marker | LUFS | Rate | kHz | Haptic |
|---|---|---:|---|---|---|
| `blanket-take` | fingers catch a corner | −35 | .96–1.04 | 3–5 | soft .18 |
| `blanket-draw` | first pull across body | −36 | .9–1.08 | 3–5 | none |
| `blanket-lay` | weight settles | −35 | .93–1.04 | 2–4 | soft .22 |
| `blanket-shake` | cloth leaves the back; folds included | −33 | .96–1.05 | 4–6 | none |
| `nest-straw` | one handful goes in | −35 | .95–1.06 | 5–7 | soft .16 |
| `nest-close` | last tuck closes the nest | −34 | .94–1.04 | 3–5 | soft .26 |
| `box` | cardboard folds or lands, not both for one motion | −33 | .91–1.04 | 4–6 | light .28 |
| `cheese` | soft wedge yields at the bite | −33 | .96–1.05 | 3–5 | none |
| `broth` | one swallow and rim contact, ≥650 ms apart | −33.5 | .95–1.05 | 4–6 | none |
| `bandage` | wrap pulled snug | −35 | .96–1.04 | 3–5 | soft .18 |
| `brush` | bristles start a pass, instead of a bare stroke | −35 | .93–1.07 | 4–7 | soft .20 |
| `stroke-fur` | hand traverses fur | −37 | .92–1.08 | 3–5 | soft .12 |
| `stroke-feather` | hand traverses feathers | −37 | .94–1.07 | 4–6 | soft .12 |
| `stroke-plate` | finger crosses hard plates | −37 | .96–1.04 | 4–6 | light .16 |
| `stroke-skin` | hand traverses bare skin | −37 | .92–1.06 | 2–4 | soft .12 |
| `splash` | body enters water or lands hard in it, replaces wet step | −32.8 | .88–1.08 | 4–7 | soft .28 only for hand |
| `breath` | one occasional visible sleeping inhale and exhale | −37.6 | .89–1.03 | 2–4 | none |

Use a stroke only after 4% of visible body width travelled; rearm on a reversal after 350 ms, not a stationary press. Let the purr own the middle. A sleeping breath is **not** a loop: after 8 s asleep, at a visible inhale give it one chance in four, then wait at least 12 s before trying again. Only in close view, never during another sound or on the falling-asleep gesture. Fade on waking.

### Feet · 33

`step-{ground}` ×3 for each of `grass`, `moss`, `snow`, `sand`, `stone`, `ember`, `water`, `leaf`, `wood`, `ice`, `bone`. Choose the surface **under the planting foot**: snow cover overrides dry ground, shallow water overrides both. Sand includes shore and desert; stone includes rock and canyon; use grass on meadow, moss in damp glades, leaf on litter, ember on hot crust. Soft things that aren't walked on have no step. Play only weight transfer, not swing, skid or idle. Coalesce feet inside 85 ms. Nothing for an unseen distant gait. Never a motor pulse.

Reference −39 LUFS. Let `w=clamp(log2(max(.01,mass / referenceMass))/4,−1,1)` with mass and a Pip-sized reference in the same units; if unavailable use `(size/.30)^3` for their ratio. Gain `10^((3*w)/20) * clamp(plantStrength,.35,1)`, rate `2^(−.23*w) * uniform(.97,1.03)`, cutoff `clamp(4.4−1.3*w+uniform(−.4,.4),2.6,6.2)` kHz. A heavy heel is darker and a little later at the toe; the walk animation, not sound, sets the stride.

## Everything answers a tap · 75

Each stem is **×3**. Prefer the hit object's material over ground. A single downstroke gets one answer at `Scenery.down`/wall/sky confirmation, not another at release. Gain = force as above. On playable drags trigger only a new object, with 65 ms debounce; a regular held touch never repeats. If feedback is already given, these styles replace rather than add. All terrestrial taps −35.5 LUFS; sky taps −36.4. Follow the target, not the finger after it leaves.

| Stems, one per surface in order | What gives under the finger | Rate | kHz | Haptic |
|---|---|---|---|---|
| `trunk`, `branch` | deep wood / twig | .96–1.04 | 4–6 | light .28 / .20 |
| `boulder`, `pebble`, `scree` | fixed large / small / loose rock | .95–1.05 | 4–7 | rigid .26 / light .25 / soft .20 |
| `leaf`, `bush`, `seed` | single leaf / shrub / bursting head | .94–1.06 | 4–6 | soft .14 / .18 / .22 |
| `flower`, `reed` | petal spring / hollow stalk | .99–1.01 | 4–6 | soft .14 |
| `mushroom` | yielding cap | .95–1.05 | 3–5 | soft .23 |
| `shell` | beach shell, not the egg | .99–1.01 | 5–7 | light .23 |
| `ice`, `icicle` | sheet flexes / hanging point | .99–1.01 | 5–7 | light .26 / .19 |
| `ember`, `steam` | brittle coal / short release | .95–1.05 | 4–6 | soft .20 / none |
| `bone` | loose bone, not the 19 ranked ribs | .99–1.01 | 4–6 | light .24 |
| `bird-flush` | feather touch **when the bird lifts off**, beats included | .94–1.06 | 4–6 | none |
| `sand`, `moss` | grain / cushion | .94–1.06 | 4–6 / 3–5 | soft .15 |
| `cloud`, `star`, `aurora`, `sun`, `moon` | cloud rises / point lights / night lights bend / sun or moon accepts touch | .995–1.005 | 4–7 | none |

Specific replies override the generic rule only when the picture changes. Tide: sand first, one reduced splash (.45) when the wave reaches the print, not on a timer. Canyon: a boulder hit, then the same file at .38 and .19 gain at **+.95 and +2.70 s** if wall state still agrees; darken to 2.8 and 1.8 kHz. Snow: trunk first, `snow-fir-shed` once when the heap lands. Marsh: flower then `water` .45 on an actual ring. Rain: leaf then `splash` .4 on the falling water. Wood: one `moss` for grabbing the glade, no loop while drawing. High: one cloud for each accepted rise, never a swarm of identical files. No haptics for secondary events; cancel delayed answers on speech, close sleep, pausing or departure. Discovery signs use the same gesture quietly, never vibrate, and occupy the country slot instead of random detail.

## Voices · 59 more files

The seven reference bodies have all nine expressions. Combine a lower-case **body** stem from the next table, a hyphen and one **word**, e.g. `eddy-afraid.caf`. One complete gesture per file; only Pip's four earlier words have `-1` and `-2` as above. `pip-play` is a voice, `play-1` a button. Select by anatomy, not a special case in game logic for a named sample. No new motor cues except the direct refusal already described.

| Word | Trigger, once | LUFS | Rate | kHz |
|---|---|---:|---|---|
| `hello` | greeting begins | −25.6 | .975–1.025 | 6–10 |
| `pet` | stroke accepted; ≥1.3 s between purrs | −29.4 | .96–1.04 | 4–6 |
| `no` | refusal, not a disabled control | −26.5 | .98–1.02 | 5–8 |
| `afraid` | startle, never a fear-state loop | −28 | .98–1.02 | 4–6 |
| `hurt` | first recoil, ≥2 s between cries | −27.9 | .98–1.02 | 4–6 |
| `hungry` | solicits food, not each hunger tick | −27 | .97–1.03 | 4–7 |
| `play` | first leap or invitation | −26.6 | .97–1.03 | 5–8 |
| `sleep` | nods off, once | −30.4 | .96–1.02 | 3–5 |
| `far` | calls from outside the close view, in place of hello | −34 | .98–1.02 | 2–3 |

Never superimpose emotional states. Hurt or fear can interrupt; otherwise allow an existing statement to finish and discard stale replies. Proximity is already built into `far`.

### Any body from the files

Take size `s` in the same world-length units as the reference (.30 for the small reference); floor at .05. Normalise the other four measures to [0,1]: `n` short to long neck relative to torso, `m` narrow to wide mouth relative to head, `y` newborn to mature, `q` placid to excitable temper. Use the body's proportions and stable disposition, **not** the instantaneous mouth frame or a spike of fear. The following are **designed landmarks**, not claims about measured anatomy. If a dimension isn't exposed, use the closest landmark's value.

| Stem | s | n | m | y | q | Character |
|---|---:|---:|---:|---:|---:|---|
| `pip` | .30 | .19 | .52 | .52 | .82 | light, quick question |
| `umber` | 1.67 | .35 | .93 | .88 | .32 | low double fold and a horn after-ring |
| `winkle` | .53 | .05 | .21 | .64 | .18 | a short neck inside a resonant shell |
| `eddy` | .42 | .95 | .27 | .45 | .70 | scoops up the length of the neck |
| `trestle` | .96 | .79 | .58 | .65 | .49 | slow bow, chest resonance |
| `casement` | .66 | .32 | .14 | .76 | .91 | small opening, large emphatic turns |
| `newborn` | .22 | .11 | .41 | .04 | .44 | starts the full turn, runs out of breath |

Use three independent ratios, not one fast or slow playback rate. Compute these both for the actual body and for each reference:

```
P = clamp(578*(s/.30)^(-.72)*(1+.18*(.53-y)+.21*(q-.4)),128,894)   // Hz
C = clamp(1.48/(.88+.74*n+.31*m+.18*s),.59,1.51)                 // throat multiplier
D = clamp(.86+.21*s+.28*(.71-q)+.11*y,.83,1.39)                 // duration multiplier
```

Pick the reference `r` minimising `3*log2(P/Pr)^2 + 2*log2(C/Cr)^2 + (n−nr)^2 + (m−mr)^2 + (y−yr)^2 + (q−qr)^2`. Keep it for the whole visit. Exact matches use the authored file with only the table's optional performance variation. Otherwise precompute each expression **off-thread** for the visit:

1. Set pitch factor `p=clamp(P/Pr,.72,1.4)`, throat shift `c=clamp(C/Cr,.76,1.32)`, time stretch `d=clamp(D/Dr,.8,1.25)`. Stretch with a phase-coherent time stretcher by `p*d` at fixed pitch and then resample at `p` (duration becomes `d` times the original). Do not stretch the initial 10 ms contact; crossfade that boundary over 5 ms.
2. Resampling also moved the formants by `p`. On the result estimate a smooth log-magnitude spectral envelope `E(f)` per frame (2,048 samples Hann, hop 512, low-quefrency cepstral lifter up to `min(2 ms,.7/P seconds)`, DC retained). Multiply each complex bin by `exp(clamp(E(f*p/c)−E(f),−.69,.69))` with interpolation, clamping frequencies to Nyquist. Apply between 180 Hz and 5 kHz with 100 Hz soft edges. Inverse transform, overlap-add with window-squared normalisation. This shifts the throat independently of the harmonic spacing. Skip processing when ratios are unity.
3. Match the reference's K-weighted loudness and cap at −8 dBTP; use 10 ms attack and 20 ms release if edges changed. Cache, then apply the table's modest per-play variation. On a cache miss play the nearest reference unchanged. No synthesis dependencies are needed in the app.

The delivered references themselves were made with a continuously moving throat: within a syllable `z=0…1`, aperture `u=.06+(.30+.59*m)*4*z*(1−z)`; formants `C*[585+510u,1990−515u,2830+380u,470]` Hz, decay times `[2.4,1.5,1.2,3.6]` ms. The pitch arc is raised to `(.77+.59*q)` and bent by `1−.17*n*(1−z)^2+.071*n*4*z*(1−z)`. Young lungs shorten the active part by the factor `.76+.24*min(1,3*y)`; below .25 maturity pressure also fades by `1−.59*z²`. The file adaptation above approximates these shapes using the nearest performance; it is not a sample-exact port. The common tonal anchors are C–D–E–G–A at `[1,1.125,1.25,1.5,1.6667] × 261.626 Hz` and octaves. Animal contours and physical resonances are not forced onto discrete notes.
