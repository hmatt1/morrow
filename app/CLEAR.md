# Clear without becoming loud

How one knows what one can do, and whether it worked. So far: the idea, and three actions carried through. The rest follows when the owner has seen these.
Pictures, drawn over the real game: `morrow-game-pictures/clear/1-idea.png`, `2-call.png`, `3-apple.png`, `4-stroke.png`. Sizes are points at 393 by 852.

## The idea

1. **What lies on a leaf can be taken.** Whatever one can do is a thing on a leaf, with a word. Writing without a leaf is only there to be read.
2. **Your hand is a circle of light**, the one that is on the egg already. It is under the finger at once, goes where the deed goes, and stays as long as that goes on.
3. **The sky begins with you.** "You call. Pip has heard you." What you did, then what came of it. The small line below says how it is, always.

This changes `STYLE.md` section 9: things on leaves instead of three bare words, and they no longer go away.

## The row

| What | How |
| --- | --- |
| Places | Four, always the same: Call (whistle), Stroke (hand), Give (apple), and the country's own. In Wind country that is Blow (a seed head), no longer "Wind" |
| Size | Leaf 91 by 86, thing 56, standing out 20 above it. Word 18, 15 if it has more than seven letters, 25 with large letters. All of the leaf can be touched |
| Colors | Rim, leaf and its darker half from the country's grass, as in `Leaf`. No gradient under it any more: the edge of the earth is there, 66 high, and is what one pulls up |
| At rest | After 9 s without a touch it sinks by 68. The things stay in sight, the words don't. Never in the first three days, nor with VoiceOver, large letters or "The words stay" |
| Touched | The thing jumps up 12 and grows to 64, the leaf goes down 4, its rim turns light. Within 0.1 s, on touching and not on letting go |
| It is with Pip | The leaf is empty, and its word takes the deed back: Let go, Take back |
| Not now | The thing lies under a fold of the leaf, out of the light, with the reason as its word. Touching it says the reason in the sky |
| Welcome now | The leaf stands 12 higher, with a light rim. One at most |

## The circle

Radius 46, light `#ffecaa` at 0.26, rim 4.5 in `#fff6dc`, and under it at the lower right its darker half `#c77a4a`. In 0.08 s from 0.7 of its size. Never over the face: under a finger it is where the finger is, and without one it lies on the neck.
What it won't have: the light goes out in 0.2 s, the rim breaks into dashes, and it is gone after 1.2 s. With "The camera keeps still" it only appears and goes.

## Call

| Seconds | Seen | Felt, heard | Sky, and the small line |
| --- | --- | --- | --- |
| before | Whistle on its leaf | | what it does; how it is |
| 0 to 0.1 | Whistle jumps, first ring at the finger | light 0.45; two short notes | You call. |
| 0.1 to 0.7 | Two rings, 92 and 44 wide each way, run over the ground to its feet | | |
| 0.7 | They arrive; only now ears and head go up | soft 0.35 | You call. Pip has heard you. |
| from 2 | It comes. When it is near, Stroke is welcome | two beats, as now | You called, and Pip came. |
| 4, if it stays | It looks at us and stays | | You call. Pip looks up, and stays. / the reason |

Reasons: tired "It is tired. You could go to it." Sulking "It is cross with you. Being stroked helps." Called too often "You have called a lot. It hears better later." Asleep: "You call. Pip is asleep."
What lasts: on its page "When you call, it comes."
Tapping the ground does the same, with the rings beginning there.

## Give an apple

| Seconds | Seen | Felt | Sky, and the small line |
| --- | --- | --- | --- |
| before | The large leaf says "Give Pip …", and below the things: an apple, the ball, the blanket. Below that: Keep it all | | |
| 0 to 0.1 | The apple jumps up 14, a dashed ring of 32 appears at its mouth | light 0.45 | You take an apple. |
| to 0.55 | It flies there, or one carries it there. The large leaf closes | | |
| 0.6 to the end | It hangs in the circle, and each bite takes a piece away. Give says Take back | soft 0.35 each bite | You hold out an apple. Pip eats. |
| after, 6 | | two beats | Pip has eaten the apple. / **Full**, and wide awake. |
| if it won't | It turns its head away, the circle breaks, and the apple is back on the leaf after 1.2 s. The large leaf stays open | one dull tick | You hold out an apple. Pip turns away. / the reason |

Reasons: full "It is full. It would still play." Distrusts it "It doesn't trust that one. Something else, perhaps."
What lasts: "A little hungry" has become "Full". A new word is in the heavier letters for 6 s.

## Stroke

| Seconds | Seen | Felt | Sky, and the small line |
| --- | --- | --- | --- |
| before | When it is near, it looks at us, and Stroke is welcome | | Pip looks at your hand. |
| 0 to 0.1 | The circle under the finger | soft 0.75 | You reach out. |
| from 1 | **It pushes its head into the hand.** The circle goes along with the finger | soft 0.35 each stroke | You stroke Pip. It leans into your hand. |
| from 8 | Its eyes are closed, the circle has grown to 62 | | Pip has closed its eyes. / Calmer than before. |
| let go | It looks for the hand | | You let go. Pip looks for your hand. / **Calm**, and a little hungry. |
| if it won't | It ducks and draws back, the circle breaks. Give is welcome | one dull tick | You reach out. Pip draws back. / It isn't sure of hands. Of apples it is. |

Without a gesture: touch the hand on its leaf. It goes to Pip's neck and strokes there by itself, until one touches Let go.
"Calmer than before" only if `State_Stress` has really fallen, "Of apples it is" only if life would let it be fed.

## What is missing for that in the code

1. **Where the hand is, is never passed on.** In `Encounter.shows` `s.hand` is only what is given. So the body looks for a stroking hand 1.7 before it on the ground and puts its head into the grass. With the finger's place there, `cuddle` does what it was made for.
2. **A "no" is never seen.** `Plays.swift` has `refuse` and `turnAway`, but `Figure.step` never passes `declined` to `Now`. The last outcome has to be shown as an activity for 5 s, with `declined: true`.
3. **`Outcome.End.failed` is neither said nor seen.** The apple is simply gone after 1.6 s. It needs a sentence: "That didn't work just now."
4. **Life has to say why.** Wanted: `Outcome.why` and `Being.wont`, for each act that it would turn down now the reason, by the ontology's name (`State_Energy`, `Circumstance_SuspectsFood`, `Dimension_Comforting`). The game must not guess it from a threshold. Only Feed, Cuddle and BrushCoat can be turned down at all.
5. **The small line** needs words for the visible states. Its age goes to its page.

1 and 2 have been tried in a copy that only draws (the pictures of stroking and of each "no" are from it). The lines:

```swift
// Encounter.played, before `return b`
if let o = refused, b.id == seen.beings.first?.id { b.activity = MorrowCore.Activity(id: o.id, action: o.action, doer: MorrowCore.Seen.caretaker, other: b.id, began: o.at, ends: o.at + 5) }
private var refused: Outcome? { seen.outcomes.last.flatMap { $0.end == .declined && seen.now - $0.at < 5 ? $0 : nil } }
// Encounter.shows; in the game the finger's place on its body instead of this one on its neck
s.declined = me && refused != nil
s.hand = me ? given?.hand ?? (touched ? f.at + V3(sin(f.heading) * f.front * 0.5, f.headHigh * 1.05, cos(f.heading) * f.front * 0.5) : nil) : nil
// Showing: var declined = false. Figure.step: Now(f, acting: …, hand: s.hand, declined: s.declined, …)
```
