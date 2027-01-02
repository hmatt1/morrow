// Nothing happens, and it is there. Two with the same body are told apart here: by how near they stand to you, how often and how they look at you, how
// they wait, and what their ears do. All of it comes from what they have become (`Temper`), and never from a name.
//
// Everything is small, and nothing comes round like a clock. What somebody feels always goes before this: who is ill or afraid has no time for it.
import Foundation

/// What somebody has become, each from 0 to 1. Who was met kindly looks at you for long, and who wasn't looks often, and away again.
public struct Temper: Sendable, Equatable {
    /// From shy to bold; from calm to lively; from wary of you to trusting you.
    public var bold = 0.5, lively = 0.5, trusting = 0.5
    public init(bold: Double = 0.5, lively: Double = 0.5, trusting: Double = 0.5) { self.bold = clamp(bold); self.lively = clamp(lively); self.trusting = clamp(trusting) }
}

/// What it is about just now, while nothing happens.
struct Being: Sendable {
    /// Where its eyes are: on you, or somewhere; which way from ahead, and how high. For how long already, and for how long in all.
    var onYou = false, way = 0.0, high = 0.5, s = 0.0, lasts = 0.0
    /// Until an ear moves again, and since it has. Until it does some small thing, which, and since when.
    var ear = 1.0, heard = 9.0, due = 3.0, what = 0, since = 99.0
    /// For how long it has been on this spot, and until it thinks about standing somewhere else. It is on its way there.
    var rests = 0.0, moves = 3.0, steps = false
    /// Which side it turns to you, if it turns one to you. Where it is going by itself: if it is on its way anywhere else, somebody has sent it.
    var side = 0.0, goes: SIMD2<Double>?
}

extension Beast {
    /// It stands there. `you`: where you look from. `blocks`: what it isn't to walk into.
    mutating func beThere(_ c: inout Cue, _ T: Temper, _ you: V3, _ feel: Feelings, stays: Bool = false, blocks: [Block] = []) {
        let S = c.S, dt = c.dt, shy = 1 - T.bold, wary = smooth(0.62, 0.2, T.trusting), near = smooth(0.45, 0.85, T.trusting), calm = 1 - T.lively, one = rig.P.one, long = rig.P.long, h = rig.P.heavy, side = performing.side; var b = performing.being
        // What it feels goes before all of this.
        let w = 1 - max(feel.stillness, smooth(0.3, 0.8, feel[.hunger]), smooth(0.4, 0.9, feel[.tiredness]), smooth(0.4, 0.8, feel[.flattened])), to = way(rig.pos, V3(you.x, 0, you.z)); if c.stage < 1 { c.go(1) }; if b.side == 0 { b.side = sin(rig.heading - atan2(to.x, to.z)) < 0 ? -1 : 1 }
        /// Somebody has sent it somewhere, and it is no business of this.
        let sent = rig.goal.map { SIMD2($0.x, $0.z) != b.goes } ?? false; if sent { b.rests = 0; b.steps = false; b.goes = nil; b.moves = 3; performing.home = rig.pos; performing.target = nil } else { b.rests += dt }; defer { if !sent { b.goes = rig.goal.map { SIMD2($0.x, $0.z) } }; performing.being = b }; if w < 0.02 { if b.steps { rig.stop(); b.steps = false }; return }

        // Where it looks. Whoever trusts you looks for long, with soft eyes; whoever doesn't has to know where you are, and is found out doing it.
        b.s += dt; if b.s > b.lasts {
            let was = b.onYou, r = performing.chance.next(), often = wary > 0.3 ? 0.62 : 0.24 + 0.42 * near + 0.12 * T.bold; b.onYou = !was && r < often; b.s = 0; func t(_ x: Double, _ y: Double) -> Double { performing.chance.next(x, y) }
            b.lasts = b.onYou ? t(0.45, 0.8) * mix(1, 1.6, 1 - wary) * mix(1, 4.2, near) : mix(t(0.8, 2.1), t(3.5, 8), calm) * mix(1, 0.55, wary)
            // Who is bold looks far round, and up; who is shy looks at the ground before it, and now and then behind itself.
            let back = !b.onYou && wary > 0.3 && t(0, 1) < 0.22; b.way = back ? 2.2 * (t(0, 1) < 0.5 ? -1 : 1) : t(-1, 1) * mix(0.6, 1.5, T.bold); b.high = mix(t(0.05, 0.5), t(0.3, 1.6), T.bold)
        }
        let on = b.onYou ? smooth(0, 0.16, b.s) * (1 - smooth(b.lasts - 0.16, b.lasts, b.s)) : 0, a = rig.heading + b.way; c.see = b.onYou ? you : rig.pos + V3(sin(a) * 5 * S, rig.P.H * 0.6 + b.high * S, cos(a) * 5 * S)
        let soft = near * on * smooth(0.9, 1.4, b.s), blink = soft * smooth(1.5, 1.8, b.s) * (1 - smooth(2.05, 2.4, b.s))

        // How it waits. Who is calm sits down, and lies down after a while. Who is lively can't. And who doesn't trust this stays on its feet, its weight behind them.
        let sit = sent ? 0 : smooth(mix(5, 110, T.lively), mix(8, 115, T.lively), b.rests) * (1 - wary), lies = sent ? 0 : smooth(mix(16, 300, T.lively), mix(20, 306, T.lively), b.rests) * (1 - wary) * near, up = mix(-0.2, 0.42, T.bold), sits = sit * (1 - lies), upright = rig.P.leaning < 0.45 || long
        c.set([.headUp: up + 0.18 * on * T.bold - 0.28 * wary * on - 0.25 * lies, .tall: (0.35 * T.bold - 0.1) * (1 - sit), .crouch: max(0.3 * wary + 0.14 * shy, upright ? 0.35 * sits : 0.16 * sits, 0.9 * lies), .pitch: upright ? 0 : -0.4 * sits, .tuck: 0.7 * lies, .lie: one || long ? 0 : 0.35 * lies, .wrap: 0.28 * wary + 0.12 * shy, .spread: 0.25 * T.bold - 0.35 * wary, .look: mix(1, 0.55, wary), .arch: long ? 0 : 0.14 * wary, .droop: 0.18 * calm + 0.2 * lies], w)
        c.lean = to * (S * w * (0.07 * near * on - 0.11 * wary * (1 - 0.4 * sit))); c.smile = mix(0.25 - 0.55 * wary, 0.85, max(soft, 0.3 * near)) * w; c.shut = w * max(0.2 * calm * (1 - wary) * (1 - on), 0.16 * soft, 0.95 * blink, 0.3 * lies); c.worry = 0.45 * wary * w; c.deep = 0.35 * calm * (1 - wary)
        c.set([.tilt: 0.26 * side * soft * (1 - calm * 0.4) - 0.1 * side * wary * on, .wag: max(0.7 * on * near * mix(0.35, 1, T.lively), 0.12 * T.lively * (1 - wary))], w)

        // Its ears, or whatever it has up there: up and round if it is bold, back if it is wary, and one sound after the other makes them move.
        b.ear -= dt; b.heard += dt; if b.ear <= 0 { b.heard = 0; b.ear = performing.chance.next(1, 2.4) * mix(4.5, 1, max(T.lively, wary)) }; let flick = smooth(0, 0.07, b.heard) * (1 - smooth(0.16, 0.42, b.heard))
        c.set([.raise: mix(0.05, 0.5, T.bold) * (1 - wary) + 0.3 * on * near + 0.45 * flick * (1 - 0.5 * wary), .flatten: 0.62 * wary - 0.4 * flick * wary], w); c.jab.z = 0.05 * flick * side * w

        // Some small thing, often if it is lively.
        b.due -= dt; b.since += dt; if b.due <= 0, !b.steps { b.since = 0; b.what = Int(performing.chance.next() * 6); b.due = mix(performing.chance.next(11, 24), performing.chance.next(2.8, 6), T.lively); if b.what % 2 == 0 { performing.side *= -1 } }
        if b.since < 2.4 && !sent {
            let e = b.since; func p(_ a: Double, _ q: Double, _ r: Double, _ z: Double) -> Double { smooth(a, q, e) * (1 - smooth(r, z, e)) * w }
            if wary > 0.5 { // it makes itself a little smaller, or licks its lips
                let k = p(0, 0.15, 0.5, 1.2); c.add(.crouch, 0.22 * k); c.open = b.what % 2 == 0 ? 0.22 * p(0.2, 0.3, 0.45, 0.6) : nil
            } else if T.lively > 0.55 { switch b.what {
                case 0, 1: // it treads: when does it begin?
                    let k = p(0, 0.2, 1.5, 2); if spareFoot { c.paws = [1.0, -1].map { s in .init(side: s, at: paw(s) + UP * (0.16 * S * max(0, sin(e * 11 + (s > 0 ? 0 : .pi)))), much: 0.9 * k) } } else { c.add(.bend, 0.3 * sin(e * 8) * k) }; c.add(.wag, 0.5 * k)
                case 2: if e < dt * 1.01, !rig.P.legless, lies < 0.1 { leap(0.2 * S * (1 - 0.9 * h)) }; c.add(.raise, 0.4 * p(0, 0.1, 0.5, 0.9))
                case 3: let k = p(0, 0.15, 0.6, 0.9); c.add(.sway, 1.3 * k); c.jab.y = 0.25 * sin(e * 26) * k
                default: c.lean += left * (side * 0.12 * S * p(0, 0.3, 1.6, 2.2)); c.add(.bend, 0.22 * side * p(0, 0.3, 1.6, 2.2)) }
            } else { switch b.what {
                case 0, 1: c.deep += 1.4 * p(0.2, 0.9, 1.1, 1.8); if e >= 1 && e - dt < 1 { performing.happened.append(.sigh) }
                case 2: let k = p(0, 0.7, 1.2, 1.9); c.open = 1.05 * k; c.shut = max(c.shut ?? 0, 0.95 * k); c.add(.headUp, 0.3 * k)
                default: c.lean += left * (side * 0.09 * S * p(0, 0.8, 1.6, 2.4)) }
            }
        }

        // How near it stands. A few steps, and it is where it likes to be: beside you, or where there is room behind it.
        if stays { if b.steps { rig.stop(); b.steps = false }; b.moves = max(b.moves, 1.5) }; guard !sent, !stays, lies < 0.1 else { return }; b.moves -= dt; let likes = clear(performing.home + to * (S * (0.95 * near - 0.8 * wary)), blocks), turned = atan2(to.x, to.z) + b.side * (wary * 1.05 + (1 - near) * 0.3)
        if b.steps { b.rests = min(b.rests, 2); if walk(onto: performing.mark, facing: long ? nil : turned, speed: mix(0.55, 0.85, T.lively) * (1 + 0.35 * wary), near: 0.08) || b.moves < -4 { rig.stop(); b.steps = false; b.moves = performing.chance.next(6, 14) } } else if b.moves <= 0 {
            if gap(rig.pos, likes) > max(0.3 * S, rig.wide * 0.6) || !long && abs(angle(turned - rig.heading)) > 0.5 { performing.mark = likes; performing.target = nil; b.steps = true } else { b.moves = performing.chance.next(6, 14); if performing.chance.next() < 0.2 { b.side *= -1 } }
        }
    }

    /// It would touch them if it turned round where it stands.
    func inReach(_ b: Block) -> Bool { hypot(b.x - rig.pos.x, b.z - rig.pos.z) < b.r + max(rig.wide, rig.foremost, rig.P.size) + 0.6 * rig.P.S }
    /// As near to there as one comes without standing in anybody. If there is no room at all, where it is.
    private func clear(_ p: V3, _ beside: [Block]) -> V3 {
        func least(_ b: Block) -> Double { b.r + max(rig.wide, rig.P.R) + 0.35 * rig.P.S }; var q = p
        for _ in 0..<4 { for b in beside { let d = V3(q.x - b.x, 0, q.z - b.z), l = length(d); if l < least(b) { q += (l > 1e-3 ? d / l : way(V3(b.x, 0, b.z), rig.pos)) * (least(b) - l) } } }
        return beside.contains { hypot(q.x - $0.x, q.z - $0.z) < least($0) - 0.02 } ? rig.pos : q
    }
    /// Whoever is larger doesn't stand before the smaller one: seen from `you` it goes round behind them, as slowly as one makes room.
    mutating func makeRoom(_ dt: Double, _ o: Performance.Other, _ you: V3) {
        guard !o.solid.isEmpty, performing.flipping == 0 else { return }; let S = rig.P.S, v = way(o.at, V3(you.x, 0, you.z)), x = V3(v.z, 0, -v.x); func across(_ l: [SIMD4<Double>]) -> (Double, Double, Double) { let d = l.map { dot(V3($0.x, $0.y, $0.z), x) }; return (zip(d, l).map { $0 - $1.w }.min()!, zip(d, l).map { $0 + $1.w }.max()!, l.map { $0.y + $0.w }.max()!) }
        let mine = across(solid), theirs = across(o.solid); if mine.2 < theirs.2 * 1.15 || grown.size < o.large { return }
        /// How much of them is behind it, and how far it is before them.
        let hides = clamp((min(mine.1, theirs.1) - max(mine.0, theirs.0)) / max(1e-6, theirs.1 - theirs.0)), m = solid, before = m.map { dot(V3($0.x, 0, $0.z) - o.at, v) }.max()! + 0.1 * S; if hides < 0.15 || before <= 0 { return }
        let s = dot(rig.mid - o.at, x) < 0 ? -1.0 : 1, aside = (x * s * 0.8 - v * 0.6); rig.shift(aside * (smooth(0.15, 0.5, hides) * min(1.3 * S, 0.3 * S + before * 1.5) * dt))
    }
}

extension Components {
    /// What it has become. trust: how far it expects well of whoever plays, 0 to 1, if the game knows that. Otherwise how far it trusts anybody.
    public func temper(at second: Double, trust: Double? = nil) -> Temper {
        func trait(_ n: String, _ or: Double) -> Double { let x = traits["life:" + n] ?? traits[n] ?? or; return x.isFinite ? clamp(x) : or }
        let day = hatched.map { max(0, second - $0) / 86400 } ?? 40, age = Age(day: day), f = feelings, t = trait("Trait_Trustfulness", 0.5); func stretched(_ x: Double) -> Double { smooth(0.1, 0.9, x) }
        // Who has kept well is quick on its feet. The young always are, and who is large or old takes its time.
        let lively = 0.5 + 1.1 * (trait("Trait_Vigor", 0.45) - 0.45) + 0.45 * (trait("Trait_Curiosity", 0.5) - 0.5) + 0.3 * age.young - 0.35 * age.aged - 0.35 * (trait("Trait_BodySize", 0.4) - 0.4) - 0.4 * f[.tiredness] + 0.2 * f[.delight]
        return Temper(bold: stretched(trait("Trait_Curiosity", 0.5)), lively: lively, trusting: stretched(trust.map { mix(t, clamp($0), 0.7) } ?? t))
    }
}
