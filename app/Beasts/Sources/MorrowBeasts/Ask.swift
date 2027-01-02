// What somebody does and feels, and what that asks of its body. The first of three parts that maker/creature.js has in one:
//
//   Ask.swift      from what it does and feels (`Now`, which comes from the simulation) to what is asked of the rig. Arithmetic, and no body moves
//   Rig.swift      from there to bones
//   Seen.swift     from bones to what a renderer gets
//
// Beast.swift holds the three together.
import Foundation

/// What it is doing, in the maker's words. `Bridge.swift` knows which activity of the game is which.
public enum Doing: String, CaseIterable, Sendable { case watch, greet, drink, graze, sniff, play, `catch`, mind, bow, nuzzle, gust, shake, stretch, nap }

/// Everything that decides how somebody looks in this moment.
public struct Now: Sendable {
    public var doing: Doing?
    /// For how many seconds it has been doing that, and for how many more it will.
    public var age = 0.0, left = 9.0
    public var feel = Feelings()
    /// What it looks at, if at anything, and where its nose is to be: at the water, the fruit, or somebody else.
    public var see: V3?, nose: V3?
    /// Which way the wind goes where it stands, x and z. 1 is strong.
    public var wind = SIMD2<Double>.zero
    /// What it has to walk round.
    public var blocks: [Block] = []
    /// Who stands there, too: as long as it reaches them where it stands it takes no steps of its own. Whoever is long is several of these.
    public var beside: [Block] = []
    /// Their bodies, as balls (`Beast.balls`): its ears and its tail lie against them, and not in them.
    public var near: [SIMD4<Double>] = []
    /// What it does, acted out. Then `doing` isn't asked.
    public var performance: Performance?
    /// Where you look from, and what it has become. With both, it is somebody also while nothing happens (PlaysBeing.swift); and of two who do something together the larger one doesn't hide the other from you.
    public var you: V3?, temper: Temper?
    /// It looks and waits as ever, but takes no steps of its own: something needs it where it is.
    public var stays = false
    /// Whether it has a blanket on by the rules of its life. True: it keeps that on whatever it does. False: it puts it off. Nil: nobody says, and it goes by how it feels and what it does.
    public var wrapped: Bool?
    /// Where on it a hand lies or strokes it, as a place in the world. Nil: none does. For a tap there is `Beast.tapped(at:)`.
    public var palm: V3?
    /// How hungry it is by the rules of its life, 0 to 1, for food that a hand holds out: 0 is not at all. Nil: nobody says, and it goes by what it feels.
    public var hungry: Double?
    public init(_ doing: Doing? = nil, age: Double = 0, left: Double = 9, feel: Feelings = [:], see: V3? = nil, nose: V3? = nil, wind: SIMD2<Double> = .zero, blocks: [Block] = []) { self.doing = doing; self.age = age; self.left = left; self.feel = feel; self.see = see; self.nose = nose; self.wind = wind; self.blocks = blocks }
}

/// What its face shows.
struct Mood: Sendable { var fear = 0.0, joy = 0.0, tired = 0.0, shut = 0.0, open = 0.0, smile = 0.0, worry = 0.0, hurt = 0.0, looking = false }

private let HOP = Track([(0, 0), (0.13, -0.16), (0.22, 0.05), (0.42, 1), (0.64, 0), (0.74, -0.1), (0.9, 0)])

extension Beast {
    mutating func ask(_ dt: Double, _ t: Double, _ now: Now, _ ground: Ground) -> (Asked, Mood) {
        let P = rig.P, S = P.S, h = P.heavy, light = 1 - h, age = now.age, doing = now.doing, feel = now.feel, gust = (now.wind.x * now.wind.x + now.wind.y * now.wind.y).squareRoot(), pos = rig.pos; poked += dt
        let fear = smooth(0.2, 0.85, feel[.cowering]), joy = feel[.delight] * (1 - fear), tired = feel[.tiredness] * (1 - fear), curious = feel[.curious], moving = rig.speed > 0.05 * rig.run
        var p = Pose(), noseAt: V3?, see = now.see, shut = 0.35 * tired, up = 0.0, open = fierce ? 0.3 : 0, smile = 0.25 + 0.7 * joy - 0.9 * fear
        p[.raise] = 0.12 + 0.3 * joy + 0.15 * curious; p[.headUp] = 0.25 * curious - 0.5 * tired; p[.nod] = 0.25 * tired; p[.droop] = 0.1 + 0.8 * tired; p[.wag] = joy * 0.7
        let settled = smooth(0, 1.4 + 1.6 * h, age) * smooth(0, 1 + h, now.left); if P.kind == .glide { p[.fly] = (moving || rig.goal != nil) && fear < 0.4 && doing != .nap ? 1 : 0 }

        switch doing {
        case .watch: p[.headUp] += 0.5; p[.tall] = 0.5
        case .greet: p[.tilt] = 0.24 * sin(age * mix(1.7, 0.8, h)); p[.wag] = 1; p[.raise] = 0.55; smile = 1; open = 0.25 * light; p[.crouch] = 0.05
        case .drink, .graze: noseAt = now.nose; p[.look] = 0; p[.raise] = 0.25; open = doing == .graze ? 0.25 + 0.25 * sin(age * 7) : 0.12
        case .sniff: noseAt = V3(pos.x, ground.y(pos.x, pos.z) + S * (0.2 + 0.06 * sin(age * 8)), pos.z); p[.look] = 0; p[.bend] = 0.3 * sin(age * 1.3)
        case .play: let j = HOP(age.truncatingRemainder(dividingBy: 1.25)) * (P.legless || h > 0.75 ? 0.12 : 1); up = max(0, j) * S * 1.1; p[.crouch] = max(0, -j) * 2.2; p[.raise] = 1; p[.wag] = 1; p[.spread] = 1; p[.sway] = 0.5; smile = 1; open = 0.6; p[.look] = 0.5
        case .catch: // Snow: it looks up, and tries to have one.
            let c = age.truncatingRemainder(dividingBy: 2.2), snap = smooth(1.2, 1.35, c) * (1 - smooth(1.45, 1.8, c)); p[.headUp] = 1.2; p[.nod] = -0.45; p[.look] = 0.1; p[.raise] = 0.5; p[.tilt] = 0.2 * sin(age * 1.7); open = max(open, 1.3 * (1 - snap)); smile = 1; up = snap * S * 0.35 * light; p[.wag] = 0.7
        case .mind: // Lying round somebody small: its head above them, and now and then it looks up at you.
            let k = smooth(0, 1.4, age), large = P.size > 0.6, upright = P.leaning < 0.45; p[.crouch] = (large ? 0.8 : 0.3) * k; p[.tuck] = (large ? 0.5 : 0.1) * k; p[.raise] = 0.3; p[.headUp] = upright ? 0.1 : 0.75; p[.nod] = 0.12; p[.droop] = 0.2; p[.wag] = 0.25; p[.tilt] = 0.14 * sin(age * 0.8)
            if upright { p[.pitch] = 0.42 * k; p[.arch] = 0.3 * k }; smile = 1; shut = max(shut, 0.18)
        case .bow: // With somebody else: duck before a jump, or put its nose to them.
            let k = smooth(0, 0.3, age) * (0.75 + 0.25 * sin(age * 9)); p[.pitch] = P.long ? 0 : 0.62 * k; p[.crouch] = 0.3 * k; p[.reach] = 0.35 * k; p[.headUp] = 0.5 * k; p[.raise] = 1; p[.wag] = 1; smile = 1; open = 0.45
        case .nuzzle:
            let low = now.nose.map { clamp(1.25 - ($0.y - ground.y($0.x, $0.z)) / max(0.1, P.H + P.headR)) } ?? 0; p[.crouch] = low; p[.tuck] = low * 0.8; noseAt = now.nose; p[.look] = 0.5; p[.raise] = 0.35; p[.wag] = 0.6; p[.tilt] = 0.12 * sin(age * 1.4); smile = 1; shut = max(shut, 0.55 + 0.3 * sin(age * 1.1))
        case .gust: // A strong wind takes the light ones along, a little way without the ground. The others lean into it.
            let n = clamp(age / 1.7), w = gust == 0 ? 1 : gust
            if P.size < 0.4 && !P.long && n < 1 { up = max(up, sin(.pi * smooth(0.12, 1, n)) * S * 2.1); let v = S * 5.5 * sin(.pi * n) * dt; rig.pos.x += (now.wind.x / w) * v; rig.pos.z += (now.wind.y / w) * v; p[.crouch] = n < 0.12 ? 0.7 : 0; p[.raise] = 0.9; p[.spread] = 0.8 } else { p[.pitch] = 0.2; p[.crouch] = 0.2; p[.look] = 0.4; if P.kind == .glide { p[.fly] = 1 } }
        case .shake: p[.sway] = sin(clamp(age / 1.3) * .pi) * 2.4
        case .stretch: let k = smooth(0.2, 1.1, age) * smooth(0, 0.9, now.left); p[.pitch] = 0.4 * k; p[.arch] = -0.5 * k; p[.reach] = 0.4 * k; p[.headUp] = 0.6 * k; p[.raise] = 1; open = 0.8 * k; shut = k
        case .nap:
            let k = settled; p[.crouch] = k; p[.curl] = (rig.ring ? 0.1 : P.long ? 0.5 : 0.85) * k; p[.tuck] = k; p[.wrap] = (sheets ? 0.75 : 1) * k; p[.look] = 1 - k; p[.flatten] = 0.55 * k; p[.raise] = 0; p[.droop] = 0.6 * k; p[.wag] = 0; p[.headUp] = -0.4 * k; p[.nod] = 0.15; p[.fly] = 0; shut = k; smile = 0.4
        case nil: break
        }
        // A hand on it: small ones hop, large ones lean in.
        if poked < 0.95 && fear < 0.4 && doing != .nap { let j = HOP(poked); up = max(up, max(0, j) * S * (P.legless ? 0.1 : mix(0.7, 0.05, h))); p.atLeast(.crouch, max(0, -j) * 2); p[.raise] = 1 }
        if poked > 0.7 && poked < 1.9 { shut = max(shut, 0.92); smile = 1 }; if gust > 0.75 { shut = max(shut, 0.4) }

        var o = Signs(); o.shut = shut; o.open = open; o.smile = smile; o.up = up
        senses.apply(dt, feel, &p, &o, .init(long: P.long, legless: P.legless, one: P.one, ring: rig.ring, fierce: fierce, young: P.age.young, aged: P.age.aged, moving: moving, poked: poked, busy: doing != nil && doing != .watch && doing != .greet, S: S, many: rig.many && !P.long))
        // Whoever falls over falls so that one sees its face.
        if feel[.listless] < 0.1 { fell = false } else if !fell { fell = true; let v = see ?? V3(pos.x + sin(rig.heading - 0.6) * 9, 0, pos.z + cos(rig.heading - 0.6) * 9); rig.fellSide = cos(rig.heading) * (v.x - pos.x) - sin(rig.heading) * (v.z - pos.z) > 0 ? -1 : 1 }
        shut = o.shut; open = o.open; smile = o.smile; up = o.up; if o.slow < 0.3 { noseAt = nil }
        if o.far { let a = outlook ?? rig.heading + 0.75 * senses.side, b = a + 0.3 * sin(t * 0.6); see = V3(rig.pos.x + sin(b) * 40, rig.pos.y + 7, rig.pos.z + cos(b) * 40) }
        if feel[.trusting] > 0.5 && doing == .nap { let k = settled * smooth(0.5, 0.9, feel[.trusting]); p[.over] = k; for m in [Move.curl, .tuck, .wrap, .flatten] { p[m] *= 1 - k }; p[.lie] = P.one ? 0 : 0.8 * k; p[.headUp] = -0.5 * k }
        // Afraid: whatever it is, it becomes another shape. What can roll rolls up, what is long lies in a coil, what has sheets is under them.
        if fear > 0 {
            p.blend(fear, [.lie: 0, .splay: 0, .over: 0, .away: 0, .crouch: 1, .curl: rig.ring ? 0.12 : 1, .tuck: 1, .wrap: 1, .flatten: 1, .raise: 0, .droop: 0, .wag: 0, .look: P.eyes.count > 4 ? 0.8 : 0.25, .headUp: -0.6, .nod: 0, .tilt: 0, .fly: 0, .tall: 0, .sway: 0, .pitch: 0, .arch: 0, .bend: 0, .spread: 0, .reach: 0])
            noseAt = nil; shut *= 1 - fear; open = mix(open, fierce ? 0.55 : 0, fear); up = o.flinch * S * 0.16; p[.curl] *= 1 - 0.14 * o.flinch
        }
        p.up = up; let quick = (34 * fear + 26 * o.quick) * (1 - h * 0.5), rate = mix(26, 7, h) * (doing == .nap ? 0.55 : 1) * (1 - 0.45 * o.calm) + quick + (rig.speed / rig.run) * 20; breathed = breath.step(dt, rate: rate)
        let deep = doing == .nap ? 1.5 : 1 + 0.9 * max(o.quick, o.calm, fear)
        return (Asked(pose: p, look: see, noseAt: noseAt, blocks: now.blocks, breath: breathed * deep + o.sigh * 1.8, wind: now.wind, tremble: max(fear > 0.5 ? 1 : 0, o.tremble), slow: o.slow, signs: o, most: doing == .nuzzle ? 0.42 : 9), Mood(fear: fear, joy: joy, tired: tired, shut: shut, open: max(open, 0), smile: smile, worry: o.worry, hurt: o.hurt, looking: see != nil))
    }
}
