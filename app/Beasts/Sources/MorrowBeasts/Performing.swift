// Everything the game's creatures do, acted out. An action of the game becomes a small play in stages: it begins, goes on for as long as it must, and
// comes to an end, and it can be broken off at any moment. What is played stands in Plays.swift. Here is what every play needs: who is in it and how
// it is done (`Performance`, `Manner`), what a play may ask for in one moment (`Cue`), and what is kept from one moment to the next (`Performing`).
//
// A play is laid over what somebody feels, as Ask.swift has it, and never takes its place: who is afraid fetches its blanket trembling, and who is
// hungry still has a waist. Somebody without a performance goes through none of this, and comes to the numbers of the web version.
import Foundation

/// How somebody does what it does. Each from 0 to 1. All of it comes from its states, its traits and its age, and never from a name.
public struct Manner: Sendable, Equatable {
    /// How much it wants to. How tired it is. How far it trusts whoever is in it, and how much it is on its guard.
    public var eager = 0.5, tired = 0.0, trusting = 0.5, wary = 0.0
    /// How surely it moves: clumsy on the third day, sure on the thirtieth. How good it is at just this. How much it hurts, and how strong it is.
    public var sure = 1.0, skill = 0.6, hurt = 0.0, strong = 0.5
    public init() {}
    public init(eager: Double = 0.5, tired: Double = 0, trusting: Double = 0.5, wary: Double = 0, sure: Double = 1, skill: Double = 0.6, hurt: Double = 0, strong: Double = 0.5) { self.eager = eager; self.tired = tired; self.trusting = trusting; self.wary = wary; self.sure = sure; self.skill = skill; self.hurt = hurt; self.strong = strong }
}

/// An action of the game while somebody does it, or while it is done with them.
public struct Performance: Sendable {
    /// By the ontology's name, without `life:`. Or one of `Performance.idles`.
    public var action: String
    /// What can be seen besides the game's actions, when nothing is done: curled up in fear or cold, looking out, waiting where somebody comes from, drinking, waking up.
    public static let idles = ["CurlUp", "LookOut", "Wait", "Drink", "Wake"]
    /// It does this itself. Otherwise somebody does it with it. Declined: it is asked, and won't.
    public var itself = true, declined = false
    /// For how many seconds it has gone on, and for how many more it will, if anybody knows.
    public var age = 0.0, left: Double?
    public var manner = Manner()
    /// Which of the things in the list.
    public var thing: Int?
    /// Who else is in it.
    public struct Other: Sendable {
        /// Where they stand, where their head is, which way they look, and how large they are (`Grown.size`).
        public var at: V3, head: V3, heading: Double, large: Double
        /// How far it reaches from its place: ahead, behind and to each side.
        public var ahead: Double, behind: Double, wide: Double
        /// Its trunk and its head, as balls: place and how large. Nobody goes into these.
        public var solid: [SIMD4<Double>] = []
        /// Whoever plays: `at` is a place on the ground before them, and `head` is where we look from. Somebody small, or an egg.
        public var player = false, small = false
        public init(at: V3, head: V3, heading: Double = 0, large: Double = 0.5, player: Bool = false, small: Bool = false) { self.at = at; self.head = head; self.heading = heading; self.large = large; self.player = player; self.small = small; (ahead, behind, wide) = player ? (0, 0, 0) : (large, large, large * 0.5) }
        public init(_ b: Beast) { at = b.at; head = b.head; heading = b.heading; large = b.grown.size; small = b.rig.P.age.young > 0.4; ahead = b.rig.foremost; behind = b.rig.P.long ? b.rig.back[0] : b.rig.P.L * 0.5; wide = b.rig.P.R * 1.15; solid = b.solid }
        /// Whoever plays, for somebody who stands there now. eye: where the camera is. Ask for it when something begins, and keep it until that ends: the camera
        /// goes along, and nobody would ever get to it.
        public static func player(eye: V3, before b: Beast, _ ground: Ground) -> Other {
            let d = V3(eye.x - b.at.x, 0, eye.z - b.at.z), l = length(d), far = min(l * 0.6, b.rig.foremost + 0.9 * b.grown.size), p = b.at + (l < 1e-6 ? b.ahead : d / l) * far; return Other(at: V3(p.x, ground.y(p.x, p.z), p.z), head: eye, player: true)
        }
        /// How far it reaches toward there.
        func reach(toward p: V3) -> Double { let d = V3(p.x - at.x, 0, p.z - at.z), l = length(d); if l < 1e-6 { return wide }; let c = (d.x * sin(heading) + d.z * cos(heading)) / l, a = (c > 0 ? ahead : behind) * c; return (a * a + wide * wide * (1 - c * c)).squareRoot() }
    }
    public var other: Other?
    /// The place that belongs to it: the water, the end of a race, where a voice comes from, where the light falls.
    public var spot: V3?
    /// Where a finger is, or a hand with something in it. Nobody ever sees the hand.
    public var hand: V3?
    /// How a race has ended for it, as soon as anybody knows.
    public var won: Bool?
    public init(_ action: String, itself: Bool = true, declined: Bool = false, age: Double = 0, left: Double? = nil, manner: Manner = Manner(), thing: Int? = nil, other: Other? = nil, spot: V3? = nil, hand: V3? = nil, won: Bool? = nil) {
        self.action = action.hasPrefix("life:") ? String(action.dropFirst(5)) : action; self.itself = itself; self.declined = declined; self.age = age; self.left = left; self.manner = manner; self.thing = thing; self.other = other; self.spot = spot; self.hand = hand; self.won = won
    }
}

/// How somebody holds a thing: in its mouth, in a curl of its tail, or over its back.
enum Grip: Sendable { case mouth, tail, back }

/// What is kept from one moment of a play to the next.
struct Performing: Sendable {
    private let byAddress = ByAddress()
    var action: String?, itself = true, declined = false, last = 0.0
    /// Which stage it is at, for how long, and for how long all of it has gone on here.
    var stage = 0, s = 0.0, total = 0.0, tries = 0
    /// Where it was as it began, where it is being sent, and a place a play wants to remember.
    var home = V3.zero, target: V3?, mark = V3.zero, side = 1.0
    /// How high it is in the air, how fast it rises, and how deep it still is in its knees from coming down.
    var lift = 0.0, rising = 0.0, knees = 0.0
    /// How far it has gone head over heels, and how fast it goes.
    var flip = 0.0, flipping = 0.0, hoop = 0.0
    /// Until it trips again, and how far it is in tripping.
    var trip = 2.0, tripping = -1.0
    struct Hold: Sendable { var id: Int, grip: Grip, points: [(i: Int, a: Double, b: Double)], from: [V3], k = 0.0 }
    var hold: Hold?, wears: Hold?
    var chance = Chance(19), happened: [Heard] = []
    /// What its head, its weight and its front feet do at once. They follow what is asked within a few hundredths of a second, so that it can be broken off at any moment.
    var jab = V3.zero, thrust = V3.zero, paws: [More.Paw] = []
    /// How far its front gives way, because it would be in the other one. And that they touch.
    var gives = V3.zero, touches = false
    /// How much higher its nose has to be asked for so that its mouth, or the front of its face, is where it is to be.
    var aims = 0.0
    /// On which high thing it stands, and how far that carries it by now. What it wears slips off when it has run for so long.
    var on: Int?, onto = 0.0, slips = 0.0
    /// It does something that nobody has written a play for.
    var strange = false
    /// Something of it may still be left to be seen.
    var settling = false
    /// How far somebody long has come down with its front.
    var low = 0.0, flight = 0.0
    /// When something small happens again, when it last has, and what it was. It is coming nearer. How much it sulks.
    var due = 0.0, since = 99.0, turnOf = 0, comes = false, sulks = 0.0
    /// How far somebody long is asked to have coiled up by now. All of it has to get there.
    var coiled = 0.0
    /// Nothing of it is left to be seen.
    var over: Bool { action == nil && lift == 0 && flip == 0 && hoop == 0 && hold == nil && wears == nil && on == nil && knees < 0.01 && paws.isEmpty && length(jab) + length(thrust) + length(gives) < 1e-3 }
}

/// One moment of a play: what it has to go by, and what it asks for.
struct Cue {
    private let byAddress = ByAddress()
    let p: Performance, m: Manner, dt: Double, t: Double, S: Double, ground: Ground
    /// How quickly all of it goes, by how much it wants to and how tired it is. Seconds in this stage. Its time is nearly up.
    let k: Double, s: Double, stage: Int, ends: Bool
    private(set) var pose = Pose(), much = SIMD32<Double>.zero
    var see: V3?, nose: V3?, down: V3?, lean = V3.zero, thrust = V3.zero, jab = V3.zero, paws: [More.Paw] = []
    var open: Double?, shut: Double?, smile: Double?, worry = 0.0, pant = 0.0, tremble = 0.0
    /// Something goes down its throat: how far it has come, 0 to 1. How much deeper it breathes.
    var gulp: Double?, deep = 0.0
    /// Stretched out in the air. Its chest swells, so much. What somebody long coils up on or round, and how far out at most.
    var flight = 0.0, chest = 0.0, coilAt: V3?, coilWide = 9.0
    /// What else it has to walk round.
    var blocks: [Block] = []
    /// So far over on its head, by itself and not in a roll.
    var stand: Double?
    /// It is in the air, so high, and stays there.
    var afloat: Double?
    /// How far what it feels lets go of it for this, 0 to 1.
    var brave = 0.6
    var next: Int?

    /// Asks for these, and for so much of each instead of what is there by its feelings.
    mutating func set(_ l: KeyValuePairs<Move, Double>, _ w: Double = 1) { for (m, x) in l { pose[m] = much[m.rawValue] > 0 ? mix(pose[m], x, w) : x; much[m.rawValue] = max(much[m.rawValue], w) } }
    mutating func add(_ m: Move, _ x: Double) { pose[m] += x; much[m.rawValue] = max(much[m.rawValue], 1) }
    func lay(over q: Pose, _ k: Double) -> Pose { var r = q; for m in Move.allCases { r[m] = mix(q[m], pose[m], much[m.rawValue] * k) }; return r }
    mutating func go(_ stage: Int) { next = stage }
    /// There and back, so many times a second: 0 to 1 and never stopping.
    func beat(_ hz: Double, _ off: Double = 0) -> Double { 0.5 - 0.5 * cos((s * hz + off) * 2 * .pi) }
    /// Up between a and b, and down again between c and d.
    func pulse(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double { smooth(a, b, s) * (1 - smooth(c, d, s)) }
    /// In just one step: when this stage has gone on for so long, and then again and again after so many seconds.
    func at(_ x: Double) -> Bool { s >= x && s - dt < x }
    func each(_ T: Double, _ off: Double = 0) -> Bool { s >= off && (s - off).truncatingRemainder(dividingBy: T) < dt }
    /// How far it is in something that comes again and again, in seconds.
    func round(_ T: Double) -> Double { s.truncatingRemainder(dividingBy: T) }
}

extension Beast {
    /// Who it lies on and what runs into it: x, y, z and how large, for everything that is soft or rolls.
    public var balls: [SIMD4<Double>] {
        let P = rig.P, s = shell; return (0..<P.N).filter { !P.long || $0 % 2 == 0 }.map { SIMD4(rig.spine[$0], max(P.r[$0], P.R * 0.3) * rig.thin[$0] * 1.1 + P.S * 0.02 + s) } + [SIMD4(rig.head, P.headR * 1.04)]
    }
    /// How far plates on its back stand off from it.
    var shell: Double { rig.P.pool[rig.P.parts].contains { $0.plate } ? rig.P.R * 0.36 : 0 }
    /// Trunk and head, without what lies loosely on them.
    var solid: [SIMD4<Double>] { let P = rig.P; return (0..<P.N).map { SIMD4(rig.spine[$0], P.r[$0]) } + [SIMD4(rig.head, P.headR * 0.95)] }
    /// How high the highest of it is.
    var highest: Double { zip(rig.spine, rig.P.r).reduce(rig.head.y + rig.P.headR) { max($0, $1.0.y + $1.1) } + shell }
    /// The front of its face, where its mouth is if it has one: a hand that gives it something is a little before that, and stays there.
    public var muzzle: V3 { front }
    /// Whether its blanket is on it.
    public var wears: Int? { performing.wears?.id }
    /// Somebody takes the blanket off it.
    public mutating func unwrap() { performing.wears = nil }

    /// A step for somebody who does something with things. `stuff`: all there are, and who holds one moves it.
    public mutating func step(_ dt: Double, _ t: Double, _ now: Now, _ ground: Ground, _ stuff: inout [Stuff]) {
        if now.performance == nil && !performing.settling { rig.pos.y = 0; let (asked, mood) = ask(dt, t, now, ground); rig.step(dt, t, asked, ground); show(dt, t, now, asked.signs, mood, ground); return }
        // While it acts its place has the height of the ground there, for all that is said from there.
        rig.pos.y = ground.y(rig.pos.x, rig.pos.z); let S = rig.P.S; begin(now.performance); performing.s += dt; performing.total += dt
        let p = now.performance ?? Performance("", manner: Manner()), m = p.manner, k = mix(0.72, 1.3, m.eager) * (1 - 0.35 * m.tired) * (1 - 0.3 * m.hurt), left = p.left ?? 1e9
        var c = Cue(p: p, m: m, dt: dt, t: t, S: S, ground: ground, k: k, s: performing.s, stage: performing.stage, ends: left < 2.5); if !p.itself { c.brave = 0.35 }
        if performing.wears != nil && performing.action != "Action_WrapUp" { performing.slips += rig.speed > 0.55 * rig.pace ? dt : 0; if performing.slips > 2.5 { performing.wears = nil; performing.slips = 0 } }
        performing.sulks = now.feel[.sulking]; let under = standing(dt, stuff, ground); rig.pos.y = under.y(rig.pos.x, rig.pos.z); if now.performance != nil { play(&c, &stuff, under); clasp(&c, stuff) } else if performing.hold != nil { letGo(&stuff) }
        air(dt, S, &c); if let n = c.next { performing.stage = n; performing.s = 0; performing.since = 99; performing.target = nil }

        // What it feels goes on under it. Whoever does something by itself is braver than that.
        var feel = now.feel; let was = feel, on = now.performance != nil, brave = on ? c.brave : 0; if on {
            for f in [Feeling.cowering, .listless, .queasy, .sulking, .fading, .longing] { feel[f] *= 1 - brave }; feel[.shivering] *= 1 - 0.6 * brave; feel[.stress] *= 1 - 0.45 * brave; feel[.tiredness] *= 1 - 0.55 * brave; feel[.hunger] *= 0.45; feel[.delight] = min(feel[.delight], 0.45); feel[.trusting] = 0
        }
        var (q, mood) = ask(dt, t, Now(on ? nil : now.doing, age: now.age, left: now.left, feel: feel, see: c.see ?? now.see, nose: on ? nil : now.nose, wind: now.wind, blocks: now.blocks), under)
        func w(_ f: Feeling, _ a: Double = 0.15, _ b: Double = 0.8) -> Double { smooth(a, b, was[f]) }
        if on {
            // What it can't do anything about shows in full.
            let fear = w(.cowering); q.signs.waist = max(q.signs.waist, w(.hunger, 0.1, 0.7), 1.1 * w(.listless)); q.signs.ribs = q.signs.waist; q.signs.pale = max(q.signs.pale, w(.fading), 0.42 * w(.listless)); q.signs.green = max(q.signs.green, w(.nausea, 0.1, 0.6), w(.queasy)); q.signs.cold = w(.shivering); q.signs.haze = q.signs.cold; if let g = c.gulp { q.signs.bulge = [1 - g, 0.8 * sin(.pi * clamp(g))] }; q.signs.puffed = max(q.signs.puffed, 0.7 * w(.shivering))
            q.tremble = max(q.tremble, 0.7 * fear, 0.5 * w(.stress), 1.6 * w(.shivering), c.tremble); q.slow = max(q.slow, 0.6); let grave = max(was[.listless], 0.7 * was[.queasy]) * (1 - brave); q.pose = c.lay(over: q.pose, 1 - 0.8 * grave)
            q.breath *= 1 + c.deep; q.breath += c.pant * (0.5 - 0.5 * cos(t * 2 * .pi * 2.6)) * 2.2; mood.open = max(c.open ?? mood.open, c.pant * (0.35 + 0.2 * sin(t * 2 * .pi * 2.6))); mood.shut = c.shut ?? mood.shut; mood.smile = c.smile ?? mood.smile; mood.looking = c.see != nil || mood.looking
            if fear > 0.3 || was[.stress] > 0.6 { mood.worry = max(mood.worry, 0.7) }; mood.worry = max(mood.worry, c.worry)
        }
        // Who smiles with half shut eyes smiles with them: the lower lid comes up, or it would look sly. And who is cold isn't angry.
        if on { mood.joy = max(mood.joy, 0.95 * smooth(0.05, 0.55, mood.smile) * smooth(0.1, 0.4, mood.shut) * (1 - mood.worry)); mood.worry = max(mood.worry, 0.85 * w(.shivering)) }
        if c.chest > 0 { q.signs.bulge = [0.5, c.chest] }; q.blocks += c.blocks; performing.flight = toward(performing.flight, performing.lift > 0 ? c.flight : 0, 14, dt); if performing.flight < 0.01 { performing.flight = 0 }
        settle(dt, c)
        // Nobody walks through the other one.
        if on, let w = p.other, !w.player { if w.solid.count < 3 { q.blocks.append(Block(x: w.at.x, z: w.at.z, r: w.wide)) } else { for i in stride(from: 0, to: w.solid.count, by: max(1, w.solid.count / 4)) { let b = w.solid[i]; q.blocks.append(Block(x: b.x, z: b.z, r: max(b.w, w.wide * 0.8))) } } }
        let coils = q.pose[.curl]; if rig.P.long { performing.coiled += clamp(coils - performing.coiled, -0.8 * dt, 0.8 * dt); q.pose[.curl] = performing.coiled } else { performing.coiled = coils }
        q.pose[.crouch] = max(q.pose[.crouch], performing.knees); q.pose.up = max(q.pose.up, performing.lift); q.noseAt = c.down ?? q.noseAt
        // What comes to its nose is for its mouth, and that sits elsewhere on everybody.
        if let h = c.nose { performing.aims = clamp(performing.aims + clamp(h.y - front.y, -0.3 * S, 0.3 * S) * min(1, dt * 5), -0.9 * S, 0.9 * S) } else { performing.aims *= exp(-dt * 3) }
        q.more = More(nose: c.nose.map { $0 + UP * performing.aims }, lean: c.lean, thrust: performing.thrust + performing.gives, jab: performing.jab, flip: performing.flip, hoop: performing.hoop, paws: performing.paws, acts: true, flight: performing.flight, pressed: performing.wears.map { $0.k } ?? 0, coilAt: c.coilAt, coilWide: c.coilWide); if performing.flip != 0 { q.pose[.look] = 0 }
        rig.step(dt, t, q, under); giveWay(dt, on ? p.other : nil); holdOn(dt, &stuff, ground); show(dt, t, now, q.signs, mood, ground); seen.heard += performing.happened; performing.happened = []
        if now.performance == nil && performing.over && abs(rig.bow) < 0.02 && abs(coils - performing.coiled) < 0.02 { performing.settling = false }
    }

    /// Two who touch lie against each other and not in each other, however large they are. A little they give: fur is soft. Its head comes to lie on the other
    /// one, and its trunk moves aside, both only as quickly as one likes to be pushed.
    private mutating func giveWay(_ dt: Double, _ o: Performance.Other?) {
        performing.gives *= exp(-dt * 2.5); performing.touches = false; guard let o, !o.solid.isEmpty, performing.flipping == 0 else { return }; let mine = solid, n = rig.P.NT, S = rig.P.S; var trunk = V3.zero, front = V3.zero
        for (i, a) in mine.enumerated() { for b in o.solid {
            var d = V3(a.x - b.x, a.y - b.y, a.z - b.z); let l = length(d), deep = a.w + b.w - 0.22 * min(a.w, b.w) - l; if deep <= 0 { continue }; performing.touches = true; if i < n { d.y = 0 } else if performing.stage == 2 { d.y = max(d.y, 0.55 * l) }
            let e = length(d), v = (e < 1e-6 ? -ahead : d / e) * deep; if i < n { if length(v) > length(trunk) { trunk = v } } else if length(v) > length(front) { front = v }
        } }
        // Each of them goes half of the way.
        let t = length(trunk); if t > 0 { rig.shift(trunk / t * min(t * 0.5 * (1 - exp(-dt * 10)), 1.1 * S * dt)) }
        let f = length(front); if f > 0 { performing.gives += front / f * min(f * (1 - exp(-dt * 14)), 2.4 * S * dt); let g = length(performing.gives); if g > 0.8 * S { performing.gives *= 0.8 * S / g } }
    }
    private mutating func settle(_ dt: Double, _ c: Cue) {
        let k = 1 - exp(-dt * 26); performing.jab = lerp(performing.jab, c.jab, k); performing.thrust = lerp(performing.thrust, c.thrust, k); let slow = 1 - exp(-dt * 11)
        for w in c.paws { if let i = performing.paws.firstIndex(where: { $0.side == w.side }) { performing.paws[i].at = lerp(performing.paws[i].at, w.at, 1 - exp(-dt * 20)) } else { performing.paws.append(.init(side: w.side, at: w.at, much: 0)) } }
        for i in performing.paws.indices { let to = c.paws.first { $0.side == performing.paws[i].side }?.much ?? 0; performing.paws[i].much += (to - performing.paws[i].much) * slow }; performing.paws.removeAll { q in q.much < 0.01 && !c.paws.contains { $0.side == q.side } }
    }

    /// Something else has begun, or what there was is over. What it has in its mouth it puts down; what goes through the air comes down by itself.
    private mutating func begin(_ p: Performance?) {
        defer { performing.last = p?.age ?? 0 }
        if let p, p.action == performing.action, p.itself == performing.itself, p.declined == performing.declined, p.age >= performing.last - 0.5 { return }
        if p == nil && performing.action == nil { return }
        if !performing.settling { performing.coiled = rig.v[.curl] }; performing.settling = true; performing.action = p?.action; performing.itself = p?.itself ?? true; performing.declined = p?.declined ?? false; performing.stage = 0; performing.s = 0; performing.since = 99; performing.comes = false; performing.total = 0; performing.tries = 0; performing.target = nil; performing.home = rig.pos; performing.trip = performing.chance.next(1, 3); performing.tripping = -1; performing.side = performing.chance.next() < 0.5 ? -1 : 1; rig.stop()
        // Whoever looks in later sees it in the middle.
        if let p, p.age > 4 { performing.stage = -1 }
    }

    /// Up, down, head over heels, and over its own feet.
    private mutating func air(_ dt: Double, _ S: Double, _ c: inout Cue) {
        var o = performing; o.knees *= exp(-dt * 5); if let a = c.afloat { o.rising = 0; o.lift = max(1e-4, toward(o.lift, max(0, a), 9, dt)) } else if o.lift > 0 || o.rising > 0 { o.lift += o.rising * dt; o.rising = max(-3.2, o.rising - 7.5 * dt); if o.lift <= 0 { o.knees = min(0.7, 0.25 + max(0, -o.rising) * 0.16); o.lift = 0; o.rising = 0; o.happened.append(.thump) } }
        if o.flipping != 0 { o.flip += o.flipping * dt; if abs(o.flip) >= 2 * .pi { o.flip = 0; o.flipping = 0 } } else if let a = c.stand, !rig.P.long { o.flip = a } else if o.flip != 0 { o.flip = toward(o.flip, 0, 9, dt); if abs(o.flip) < 0.01 { o.flip = 0 } }
        o.hoop = toward(o.hoop, !rig.P.long ? 0 : o.flipping != 0 ? 1 : 0.4 * (c.stand ?? 0), 5, dt); if o.hoop < 0.01 { o.hoop = 0 }
        // Whoever isn't sure on its feet yet trips now and then, and is surprised each time.
        if rig.speed > 0.25 * rig.pace && o.tripping < 0 { o.trip -= dt * (1 - smooth(0.35, 0.85, c.m.sure)); if o.trip < 0 { o.tripping = 0; o.trip = o.chance.next(1.6, 4) } }
        if o.tripping >= 0 {
            o.tripping += dt; let a = o.tripping, fall = smooth(0, 0.16, a) * (1 - smooth(0.4, 0.95, a)), f = V3(sin(rig.heading), 0, cos(rig.heading)); c.set([.pitch: 0.75, .crouch: 0.5], fall); c.thrust += f * (fall * S * 0.16) - UP * (fall * S * 0.1); c.jab.x += 0.5 * fall; c.add(.roll, 0.3 * sin(a * 11) * fall); if a > 1 { o.tripping = -1 }
        }
        performing = o
        // Somebody long gets to the ground only with all of its front.
        if rig.P.long { let to = (c.down ?? c.nose).map { d in smooth(1.5, 0.5, (d.y - c.ground.y(d.x, d.z)) / max(0.1, rig.P.H + rig.P.headR)) } ?? 0; performing.low += clamp(to - performing.low, -2.6 * dt, 2.6 * dt); let low = performing.low; if low > 0 { c.set([.crouch: max(c.pose[.crouch], 0.97 * low), .headUp: mix(c.pose[.headUp], -0.5, low), .tall: 0], 1) } }
    }
    /// It leaps, so high.
    mutating func leap(_ high: Double) { if performing.lift == 0 { performing.rising = (2 * 7.5 * high).squareRoot(); performing.lift = 1e-4 } }
    /// Once head over heels, in so many seconds.
    mutating func tumble(in seconds: Double) { if performing.flip == 0 { performing.flipping = 2 * .pi / seconds } }

    /// The ground with what somebody climbs on.
    private mutating func standing(_ dt: Double, _ stuff: [Stuff], _ ground: Ground) -> Ground {
        guard let i = stuff.firstIndex(where: { $0.id == performing.on && $0.kind == .high }) else { performing.on = nil; performing.onto = 0; return ground }
        let o = stuff[i], k = performing.onto, gone = hypot(rig.pos.x - o.at.x, rig.pos.z - o.at.z) > o.size * 1.4 && !(performing.stage == 2 && ["Action_Climb", "Action_Glide"].contains(performing.action)); performing.onto = clamp(k + (gone ? -dt : dt) / 0.45); if gone && performing.onto == 0 { performing.on = nil }
        return Ground(y: { mix(ground.y($0, $1), o.top($0, $1, ground), smooth(0, 1, k)) }, water: ground.water) }

    // ---- Going somewhere ----

    /// Toward something, until it stands so far before it and looks at it. True once it is there.
    mutating func walk(to p: V3, before far: Double, speed: Double) -> Bool {
        let dx = p.x - rig.pos.x, dz = p.z - rig.pos.z, d = hypot(dx, dz), to = d < 1e-6 ? rig.pos : V3(p.x - dx / d * far, 0, p.z - dz / d * far), off = abs(angle(atan2(dx, dz) - rig.heading)), slack = max(0.06, rig.wide * 0.45)
        if abs(d - far) < slack && (rig.P.long || off < 0.3) { rig.stop(); performing.target = nil; return true }
        if performing.target.map({ length($0 - to) > 0.15 }) ?? true || rig.goal == nil { performing.target = to; rig.go(to.x, to.z, speed: speed, near: 0.05, face: rig.P.long ? nil : atan2(dx, dz)) }; return false
    }
    /// To a place, until it stands there and looks that way.
    mutating func walk(onto p: V3, facing a: Double? = nil, speed: Double, near: Double = 0.1) -> Bool {
        let d = hypot(p.x - rig.pos.x, p.z - rig.pos.z), close = max(near, rig.wide * 0.45); if d < close * 1.05 { performing.target = nil; if let a { return turn(to: a) }; rig.stop(); return true }
        if performing.target.map({ hypot($0.x - p.x, $0.z - p.z) > 0.15 }) ?? true || rig.goal == nil { performing.target = p; rig.go(p.x, p.z, speed: speed, near: near, face: rig.P.long ? nil : a) }; return false
    }
    /// A little way back, without turning round. Somebody long only draws its front back.
    mutating func back(_ d: Double) { if !rig.P.long { rig.slide(-d) } }
    /// On the spot, until it looks there.
    @discardableResult mutating func face(_ p: V3) -> Bool { let a = atan2(p.x - rig.pos.x, p.z - rig.pos.z); return turn(to: a) }
    @discardableResult mutating func turn(to a: Double) -> Bool {
        if rig.P.long { rig.stop(); return true }; if abs(angle(a - rig.heading)) < 0.22 { if rig.goal != nil { rig.stop() }; return true }
        rig.go(rig.pos.x, rig.pos.z, speed: 0.5, near: 0.3, face: a); return false
    }
    /// The way it looks, and to its left.
    var ahead: V3 { V3(sin(rig.heading), 0, cos(rig.heading)) }
    var left: V3 { V3(cos(rig.heading), 0, -sin(rig.heading)) }

    // ---- Holding something ----

    var hasMouth: Bool { rig.P.mouth != nil || rig.P.snout != nil || fierce }
    /// With what it holds things: whatever it has.
    /// Without any of that it holds it against the front of its face.
    var grip: Grip { hasMouth ? .mouth : tailToHold != nil ? .tail : .mouth }
    /// It has something that holds air.
    /// A fan at the end of its tail isn't enough.
    var airy: Bool { rig.P.kind == .glide || rig.P.pool[rig.P.parts].reduce(0) { $0 + ($1.region == .back && $1.way == .spread && !$1.tail ? $1.length * $1.width * $1.flatness : 0) } > 0.45 }
    /// Its legs are its own and few. Who has many thin ones looks dead with them in the air, and never lies on its back.
    var rolls: Bool { !rig.many && rig.legs.allSatisfy { $0.limb == nil } }
    /// A tail that is long and soft enough to curl round something.
    private var tailToHold: Int? { rig.hanging.firstIndex { $0.q.tail && $0.q.hardness < 0.4 && $0.q.len > rig.P.S * 0.9 } }
    /// Where the front of its face is.
    var front: V3 { rig.headM.place((rig.P.mouthAt ?? V3(rig.P.headC.x, rig.P.headC.y - rig.P.headR * 0.3, rig.P.headC.z + rig.P.headR * 0.95)) - rig.P.headC) }

    /// Takes hold of a thing with what it has, at the place nearest to it.
    mutating func take(_ i: Int, _ stuff: inout [Stuff], as how: Grip? = nil) {
        let g = how ?? grip; var h = Performing.Hold(id: stuff[i].id, grip: g, points: [], from: [])
        if let cloth = stuff[i].cloth {
            let n = Cloth.n; if g == .back {
                // Its edge that is nearest goes round the neck, and the rest lies over the back and trails behind.
                let m = n / 2, rims: [(Int, Int) -> Int] = [{ a, b in b * n + a }, { a, b in (n - 1 - b) * n + (n - 1 - a) }, { a, b in (n - 1 - a) * n + b }, { a, b in a * n + n - 1 - b }], at = front, rim = rims.min { length(cloth.p[$0(m, 0)] - at) < length(cloth.p[$1(m, 0)] - at) }!
                for (a, b, side, back) in [(m, 1, 0.0, 0.0), (m - 2, 1, -0.75, 0), (m + 2, 1, 0.75, 0), (m, 4, 0, 0.45), (m - 2, 4, -0.7, 0.45), (m + 2, 4, 0.7, 0.45), (m, 7, 0, 0.9)] { h.points.append((rim(a, b), side, back)) }
            } else { let k = cloth.nearest(g == .mouth ? front : rig.hanging[tailToHold ?? 0].pts.last!, edge: true), row = k % n == 0 || k % n == n - 1 ? n : 1; for (q, a) in [(k, 0.0), (k - row, -1), (k + row, 1)] where cloth.p.indices.contains(q) { h.points.append((q, a, 0)) } }
            h.from = h.points.map { cloth.p[$0.i] }
        } else { h.from = [stuff[i].at] }
        performing.slips = 0; if performing.wears?.id == stuff[i].id { performing.wears = nil }; stuff[i].held = true; if how == .back && g == .back { performing.wears = h } else { performing.hold = h }
    }
    /// Puts a cloth over it, so that it hangs down on both sides and its head looks out in front. It hangs as it lies over it now.
    mutating func drape(_ i: Int, _ stuff: inout [Stuff]) {
        guard let cloth = stuff[i].cloth else { return }; let n = Cloth.n, m = n / 2, all = max(1e-6, rig.P.len[..<rig.P.NT].reduce(0, +)) * 0.92, at = min(0.7, cloth.d * Double(m) / all); var h = Performing.Hold(id: stuff[i].id, grip: .back, points: [], from: [])
        for row in stride(from: 1, to: n, by: 2) { let b = at + Double(m - row) * cloth.d / all; if b > -0.02 && b < 1 { h.points.append((row * n + m, 0, max(0, b))) } }
        for s in [-1.0, 1] { h.points.append((m * n + m + Int(s) * 2, s * min(1.3, 2 * cloth.d / (rig.P.R * 1.1)), at)) }
        h.from = h.points.map { cloth.p[$0.i] }; performing.slips = 0; if performing.hold?.id == h.id { performing.hold = nil }; performing.wears = h; stuff[i].held = true
    }
    /// Lets go of what it holds, where that is now.
    mutating func letGo(_ stuff: inout [Stuff], _ speed: V3 = .zero) { if let h = performing.hold, let i = stuff.firstIndex(where: { $0.id == h.id }) { stuff[i].cloth?.pins = []; stuff[i].held = false; stuff[i].speed = speed }; performing.hold = nil }

    /// Who has no mouth and has feet to spare holds it with these, too.
    mutating func clasp(_ c: inout Cue, _ stuff: [Stuff]) { guard let h = performing.hold, h.grip == .mouth, !hasMouth, rig.many, c.paws.isEmpty, let i = stuff.firstIndex(where: { $0.id == h.id }) else { return }; let r = stuff[i].cloth == nil ? stuff[i].size : 0.05 * c.S; c.paws = [1.0, -1].map { .init(side: $0, at: front + rig.headM.z * r + left * ($0 * (r + 0.02 * c.S)), much: 1) } }
    /// What it holds goes with it.
    private mutating func holdOn(_ dt: Double, _ stuff: inout [Stuff], _ ground: Ground) {
        for worn in [false, true] {
            guard var h = worn ? performing.wears : performing.hold, let i = stuff.firstIndex(where: { $0.id == h.id }) else { continue }; h.k = min(1, h.k + dt / (h.grip == .back ? 0.7 : 0.16)); let k = smooth(0, 1, h.k), P = rig.P
            /// On its back: so far round it, and so far from its neck to its rump.
            func on(_ side: Double, _ back: Double) -> V3 { let f = Double(P.NT) * (1 - back * 0.92) - 0.3, n = min(P.N - 1, max(0, Int(f))), q = min(1, max(0, f - Double(n))), a = side, c = lerp(rig.spine[n], rig.spine[n + 1], q); return c + (rig.D[n] * cos(a) + rig.X[n] * sin(a)) * (P.r[n] * rig.thin[n] * 1.1 + P.S * 0.025 + shell) }
            if stuff[i].cloth != nil {
                let d = stuff[i].cloth!.d, tail = h.grip == .tail ? tailToHold.map { rig.hanging[$0] } : nil, at = h.grip == .mouth ? front + rig.headM.z * (P.headR * 0.08) : tail?.pts.last ?? front, across = h.grip == .mouth ? rig.headM.x : tail?.U.last ?? rig.headM.x
                stuff[i].cloth!.pins = zip(h.points, h.from).map { q, from in (q.i, lerp(from, h.grip == .back ? on(q.a, q.b) : at + across * (q.a * d * 0.4) - UP * (abs(q.a) * d * 0.3), k)) }
            } else {
                let r = stuff[i].size, at = h.grip == .mouth ? front + rig.headM.z * (r * (hasMouth ? 0.6 : 0.95)) - rig.headM.y * (r * (hasMouth ? 0.5 : 0.1)) : h.grip == .tail ? rig.hanging[tailToHold ?? 0].pts.last! : on(0, 0.35) + UP * (r * 0.8); stuff[i].at = lerp(h.from[0], at, k); stuff[i].speed = .zero
            }
            stuff[i].held = true; if worn { performing.wears = h } else { performing.hold = h }
        }
    }
}
