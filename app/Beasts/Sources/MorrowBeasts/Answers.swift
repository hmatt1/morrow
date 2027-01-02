// What it does when a hand is on it. None of this is an action of the game: it is the body's own, comes at once, needs nobody's leave, and lies over whatever
// it is doing just then. Life may answer a second later with an action of its own, and then that goes on from here.
//
// Three things decide what comes: where it was touched, how often, and who it is. Who trusts you leans into it, who doesn't shrinks from it first; who is
// lively does it all larger, who is tired with its eyes and its head alone; who is heavy is slower. What it hasn't got it does with what there is.
import Foundation

/// Where on somebody a finger is.
public enum Touched: String, Sendable, CaseIterable {
    case nose, cheek, crown, ear, back, belly, tail, foot
    /// A horn, a shell, a beak: something that sounds.
    case hard
}

/// What a hand has done to it, as long as anything of that is left to be seen.
struct Hands: Sendable {
    /// For how long ago it was tapped in the last seconds, and what came of the last time: where, which of its parts, the place, how long ago, and how often in a row.
    var taps: [Double] = [], spot = Touched.back, part: Int?, at = V3.zero, s = 99.0, count = 0
    /// It has had enough of that: for so long already. And its rest is broken: how awake it is.
    var sulks = -1.0, woken = 0.0
    /// A hand that lies on it: where, for how long, for how long without moving, and how long ago it went. Where that was from its own middle.
    var palm: V3?, under = 0.0, still = 0.0, gone = 99.0, last = V3.zero, from = V3.zero
    /// Somebody has sent it somewhere just then, and it goes on.
    var sent = false
    /// How far its coat stands up because it was stroked against it.
    var ruffled = 0.0, shakes = 99.0
    /// It goes round after its tail: how far it has come.
    var round = -1.0
    /// Its feet are its own for this, and not for whatever else it may be about while nothing happens.
    var moves: Bool { sulks >= 0 || round >= 0 || (s < 1.4 && (spot == .tail || spot == .foot)) || palm != nil || gone < 2.6 }
    var over: Bool { s > 4 && sulks < 0 && palm == nil && gone > 3 && ruffled < 0.01 && shakes > 2 && woken < 0.01 && round < 0 }
}

/// One part of it goes out from under a finger.
struct Flick: Sendable, Equatable { var part: Int, way: V3, much: Double }

extension Beast {
    /// A finger has tapped it there, as a place in the world. It answers from the next step on. What it returns is where that was on its body: a horn sounds otherwise than a nose.
    @discardableResult public mutating func tapped(at p: V3) -> Touched {
        let (w, i) = spot(at: p); var h = performing.hands; h.count = h.spot == w && h.s < 1.6 ? h.count + 1 : 1; h.spot = w; h.part = i; h.at = p; h.s = 0; h.sent = rig.goal != nil && !(performing.action == Beast.being && performing.being.steps); h.taps.append(0); if w == .back || w == .belly { touched = true }
        performing.hands = h; performing.settling = true; return w
    }
    /// A place on it, for a hand that comes without a finger: a word, or a switch. Nil: it has nothing like that.
    public func somewhere(_ w: Touched) -> V3? {
        let P = rig.P, n = P.NT / 2, c = lerp(rig.spine[n], rig.spine[n + 1], 0.5), up = rig.headM.y, R = P.headR; func part(_ f: (Part) -> Bool) -> V3? { let l = rig.hanging.filter { h in h.q.drawn && f(h.q) && !P.eyes.contains { $0.part == h.n } }; return l.first.map { $0.pts[max(1, $0.pts.count / 2)] } }
        switch w {
        case .nose: return front; case .crown: return rig.head + up * R; case .cheek: return rig.head + rig.headM.x * (R * 0.95) + rig.headM.z * (R * 0.25); case .back: return c + rig.D[n] * P.r[n]; case .belly: return c - rig.D[n] * P.r[n]
        case .ear: return part { $0.region == .crown && $0.hardness <= 0.6 }; case .tail: return part { $0.tail }; case .hard: return part { $0.hardness > 0.6 && !$0.tail && !$0.limb }; case .foot: return rig.legs.max { $0.i < $1.i }.map { $0.w + UP * (0.05 * P.S) }
        }
    }
    /// Where on its skin a finger is that points there from somebody's eye: on whatever of it is foremost, an ear before a back. misses: how far it goes past all of it,
    /// and then the place is where that is nearest, and by: where the finger is there, beside it. finger: how broad that is there. What is thin is found also right beside it, and a back isn't.
    public func skin(from eye: V3, along ray: V3, finger: Double = 0) -> (at: V3, by: V3, misses: Double) {
        let P = rig.P; var on: (far: Double, at: V3)?, by = (misses: 1e9, at: rig.mid, q: rig.mid)
        func ball(_ c: V3, _ r: Double, _ thin: Bool) {
            let t = dot(c - eye, ray), q = eye + ray * t, d = length(q - c), R = r + (thin ? finger : 0); if t <= 0 { return }
            if d < R { let far = t - (R * R - d * d).squareRoot(); if on == nil || far < on!.far { let e = eye + ray * far - c; on = (far, c + e * (r / max(1e-9, length(e)))) } } else if d - r < by.misses { by = (d - r, c + (q - c) * (r / d), q) }
        }
        func tube(_ a: V3, _ b: V3, _ r: Double, _ thin: Bool) { let n = min(12, max(2, Int((length(b - a) / max(1e-6, r * 0.7)).rounded(.up)))); for k in 0...n { ball(lerp(a, b, Double(k) / Double(n)), r, thin) } }
        for s in 0..<P.NT { tube(rig.spine[s], rig.spine[s + 1], P.r[s], false) }; ball(rig.head, P.headR * 1.02, false); ball(lerp(rig.head, front, 0.75), length(front - rig.head) * 0.25 + 0.06 * P.headR, true)
        for h in rig.hanging where h.q.drawn && h.pts.count > 1 && !P.eyes.contains(where: { $0.part == h.n }) { for k in 1..<h.pts.count { tube(h.pts[k - 1], h.pts[k], max(0.004 * P.S, h.q.broad((Double(k) - 0.5) / Double(h.pts.count - 1)) * 0.8), true) } }
        for g in rig.legs { let a = rig.hip(g); tube(lerp(a, g.w, 0.4), g.w, (P.legs.first?.rad ?? 0.05 * P.S) * 1.2, true) }
        return on.map { ($0.at, $0.at, 0) } ?? (by.at, by.q, by.misses)
    }
    /// What of it is there.
    public func place(at p: V3) -> Touched { spot(at: p).0 }

    /// Everything it has is asked how far off that is. What stands out is what one means.
    func spot(at p: V3) -> (Touched, Int?) {
        let P = rig.P, S = P.S; var best = 1e9, what = Touched.back, part: Int?
        for s in 0..<P.NT { let a = rig.spine[s], b = rig.spine[s + 1], v = b - a, t = clamp(dot(p - a, v) / max(1e-9, dot(v, v))), o = p - lerp(a, b, t), d = length(o) - P.r[s]; if d < best { best = d; what = dot(o, rig.D[s]) < -0.45 * length(o) ? .belly : .back } }
        let o = p - rig.head, l = length(o), d = l - P.headR * 1.02; if d < best || (P.one && dot(o, rig.headM.z) > 0.55 * l) { best = min(best, d); what = length(p - front) < 0.5 * P.headR ? .nose : dot(o, rig.headM.y) > 0.5 * l ? .crown : .cheek }
        for (i, h) in rig.hanging.enumerated() where h.q.drawn && h.pts.count > 1 && !P.eyes.contains(where: { $0.part == h.n }) {
            var near = 1e9; for k in 1..<h.pts.count { let a = h.pts[k - 1], v = h.pts[k] - a, t = clamp(dot(p - a, v) / max(1e-9, dot(v, v))), broad = h.q.broad((Double(k) - 0.5) / Double(h.pts.count - 1)); near = min(near, length(p - a - v * t) - broad * 0.8) }
            near -= 0.03 * S; if near >= best { continue }; best = near; part = i; let q = h.q; what = q.limb ? .foot : q.tail ? .tail : q.plate || q.hardness > 0.6 ? .hard : q.region == .muzzle ? .nose : q.region == .crown || q.region == .brow ? .ear : q.under ? .belly : .back
        }
        for g in rig.legs { let a = rig.hip(g), b = g.w, t = clamp(dot(p - a, b - a) / max(1e-9, dot(b - a, b - a))), d = length(p - lerp(a, b, t)) - (P.legs.first?.rad ?? 0.05 * S) * 1.2; if t > 0.35, d < best { best = d; what = .foot; part = nil } }
        return (what, part)
    }

    /// Who it is, for a hand. What it has become says that, or else the way it does what it does.
    func nature(_ now: Now) -> Manner {
        var m = now.performance?.manner ?? Manner(); if let T = now.temper { m.trusting = T.trusting; m.wary = max(now.performance == nil ? 0 : m.wary, smooth(0.5, 0.1, T.trusting)); if now.performance == nil { m.eager = T.lively } }
        m.wary = max(m.wary, now.feel[.cowering]); m.trusting *= 1 - now.feel[.cowering]; m.tired = max(m.tired, now.feel[.tiredness], now.feel[.listless]); return m
    }

    /// All of it, laid over what is asked already. free: it does nothing else, and may use its feet.
    mutating func answer(_ c: inout Cue, _ now: Now, free: Bool) {
        var h = performing.hands; let dt = c.dt, m = nature(now), sleeps = now.doing == .nap || ["Action_Sleep", "Action_Nap"].contains(now.performance?.action); h.s += dt; h.taps = h.taps.map { $0 + dt }.filter { $0 < 4 }; h.shakes += dt
        feel(now.palm, &h, dt); performing.hands = h
        // Life has an answer of its own to a hand that lies on it, and to one that it doesn't want.
        let played = ["Action_Cuddle", "Action_HoldClose", "Action_BrushCoat", "Action_DressWounds", "Action_Praise"].contains(now.performance?.action)
        if let a = now.performance?.action, Self.toATap.contains(a), performing.action == a { performing.hands.sulks = -1; performing.hands.round = -1; coat(&c, m); return } // what life says to a tap counts, also if the body had begun something else
        if sleeps { stir(&c, m) } else { if !played { lean(&c, m, now, free) }; if h.s < 2.6 { flinch(&c, m, now, free) }; sulk(&c, m, now, free && !played) }; coat(&c, m)
    }
    /// Keeps up with the hand on it.
    private func feel(_ palm: V3?, _ h: inout Hands, _ dt: Double) {
        if let p = palm {
            let was = h.from, from = p - rig.mid, v = (from - was) / max(dt, 1e-3), fresh = h.palm == nil, speed = fresh ? 0 : length(v); if fresh { h.under = 0; h.still = 0 }; h.palm = p; h.last = p; h.from = from; h.under += dt; h.gone = 0; h.still = speed > 0.25 * rig.P.S ? 0 : h.still + dt
            // From its head to its tail lies its coat.
            let along = dot(v, ahead) / rig.P.S; if speed < 12 * rig.P.S { h.ruffled = clamp(h.ruffled + (along > 0 ? along * 0.9 : along * 2.5) * dt) }
        } else { h.palm = nil; h.gone += dt; if h.ruffled > 0.35, h.gone > 0.5, h.shakes > 2 { h.shakes = 0 } }
        h.ruffled *= exp(-dt * (h.shakes < 1 ? 5 : 0.12)); if h.ruffled < 0.01 { h.ruffled = 0 }
    }
    /// Stroked against it, its coat stands up behind the finger; once the hand is gone it shakes that into place.
    private func coat(_ c: inout Cue, _ m: Manner) {
        let h = performing.hands; c.puffed = h.ruffled; let a = h.shakes; if a > 1 { return }; let k = smooth(0, 0.12, a) * (1 - smooth(0.6, 1, a)); c.set([.sway: 1.7 * k, .flatten: 0.4 * k], k); c.jab.y += 0.3 * sin(a * 28) * k; c.shut = max(c.shut ?? 0, 0.7 * k)
    }

    // ---- A hand that stays ----

    /// It gives way a little, and then pushes back into the hand; its eyes close, and it goes along with it. And when the hand is gone it looks for that.
    private mutating func lean(_ c: inout Cue, _ m: Manner, _ now: Now, _ free: Bool) {
        let h = performing.hands, S = c.S
        if let p = h.palm {
            let to = way(rig.mid, p), gives = smooth(0, 0.05, h.under) * (1 - smooth(0.08, 0.3, h.under)); if free { cuddle(&c, m, for: h.under) } else { let k = smooth(0.1, 0.5, h.under) * (1 - m.wary); c.lean += to * (0.08 * S * k); c.shut = max(c.shut ?? 0, 0.45 * k); c.smile = max(c.smile ?? 0, 0.7 * k); c.add(.wag, 0.3 * k * m.trusting); c.add(.crouch, 0.35 * m.wary * smooth(0, 0.3, h.under)) }
            c.thrust -= to * (0.06 * S * gives)
            // The longer it lies there without moving, the heavier whoever is under it gets.
            let heavy = smooth(2.5, mix(14, 6, m.tired), h.still) * (1 - m.wary); if free, heavy > 0 { c.set([.crouch: 0.95, .tuck: 0.8, .headUp: -0.35, .tilt: 0.35 * performing.side, .droop: 0.7, .raise: 0], heavy); c.deep = max(c.deep, heavy); c.nose = heavy > 0.3 ? nil : c.nose; c.jab *= 1 - heavy }
        } else if h.gone < 2.6, h.under > 0.5, free {
            let g = h.gone, out = smooth(0, 0.2, g) * (1 - smooth(1, 1.35, g)), ask = smooth(1.2, 1.5, g) * (1 - smooth(2.2, 2.6, g)), at = rig.mid + h.from, to = way(rig.pos, at), glad = (1 - m.wary) * (1 - 0.5 * m.tired)
            c.see = g < 1.25 ? at : now.you ?? now.see ?? at; c.shut = mix(0.9, 0, smooth(0.05, 0.3, g)); c.smile = 0.5 * glad; c.thrust += to * (0.15 * S * out * glad)
            let up = 0.5 * out + 0.35 * ask; c.set([.headUp: up, .tall: 0.35 * out, .raise: 0.7 * out + 0.4 * ask, .look: 1, .tilt: 0.35 * performing.side * ask, .wag: 0.5 * m.trusting * ask], glad)
            // Once more? Who trusts you nudges you.
            let n = smooth(1.5, 1.62, g) * (1 - smooth(1.75, 2, g)) * m.trusting * glad; c.jab.x -= 0.35 * n; c.lean += (now.you.map { way(rig.pos, $0) } ?? ahead) * (0.14 * S * n); if m.wary > 0.5 { let k = smooth(0.1, 0.3, g) * (1 - smooth(0.7, 1, g)); c.set([.sway: 1.2 * k, .crouch: 0.3], k) }
        }
    }

    // ---- A tap ----

    /// Each place its own.
    private mutating func flinch(_ c: inout Cue, _ m: Manner, _ now: Now, _ free: Bool) {
        var h = performing.hands; defer { performing.hands = h }; let S = c.S, slow = mix(1.15, 0.72, rig.P.heavy), a = h.s * slow, from = h.at - rig.mid, away = way(h.at, rig.mid), big = mix(0.75, 1.25, m.eager) * (1 - 0.5 * m.tired), shy = m.wary, legless = rig.P.legless
        func p(_ q: Double, _ r: Double, _ s: Double, _ t: Double) -> Double { smooth(q, r, a) * (1 - smooth(s, t, a)) }
        let start = p(0, 0.05, 0.16, 0.4), side = dot(from, left) < 0 ? -1.0 : 1
        // The place gives way, on everybody. Who is wary goes down and looks at the finger with its ears back, whatever it was.
        c.thrust += away * (0.07 * S * start); if shy > 0.3 { let k = shy * p(0, 0.08, 0.9, 1.7); c.set([.crouch: 0.5, .flatten: 0.9, .raise: 0, .headUp: -0.15], k); c.lean += away * (0.13 * S * k); c.see = h.at; c.worry = max(c.worry, 0.7 * k) }
        // And then it looks at whoever that was.
        let who = now.you ?? now.see; if a > 1.1, let who { c.see = who }
        switch h.spot {
        case .nose:
            if h.count >= 3, shy < 0.5 { // it nibbles at the finger
                let k = p(0.05, 0.2, 1, 1.3); c.nose = k > 0.1 ? h.at : nil; c.open = 0.35 * k * c.beat(4); c.jab.x = 0.08 * sin(a * 26) * k; c.smile = 0.8; c.see = h.at; if c.each(0.25), k > 0.5 { performing.happened.append(.chew) }
            } else { let back = p(0, 0.06, 0.25, 0.6), lick = p(0.6, 0.7, 1.2, 1.35); c.shut = max(c.shut ?? 0, back); c.thrust -= ahead * (0.13 * S * back * big); c.jab.x += 0.38 * back * big - 0.12 * lick * sin(a * 16); c.add(.sway, 0.5 * back); c.open = 0.24 * lick * (0.5 + 0.5 * sin(a * 16)); if a < 0.7 { c.see = h.at } }
        case .ear:
            let k = p(0, 0.04, 0.1, 0.24) + 0.8 * p(0.34, 0.39, 0.45, 0.6); if let i = h.part { let q = rig.hanging[i], mid = q.pts[q.pts.count / 2], off = mid - h.at, out = length(off) > 1e-6 ? off / length(off) : -ahead; c.flick = Flick(part: i, way: out * 0.6 - ahead * 0.7 - UP * 0.35, much: 0.9 * k * max(0.6, big)) }
            c.jab.z -= 0.24 * side * k * big; c.jab.y -= 0.12 * side * k; if a > 0.6, a < 1.1 { c.see = h.at }; c.add(.tilt, -0.22 * side * p(0.6, 0.8, 1.2, 1.7))
        case .crown:
            let down = p(0, 0.06, 0.16, 0.3), up = p(0.25, 0.5, 1.1, 1.6) * (1 - shy); c.jab.x += 0.3 * down; c.shut = max(c.shut ?? 0, max(down, 0.92 * up)); c.set([.headUp: 0.6 * up - 0.3 * down, .tall: 0.4 * up, .crouch: 0.25 * down, .flatten: 0.6 * down], max(up, down)); c.smile = 0.9 * up
        case .cheek:
            let k = p(0.05, 0.25, 0.9, 1.5) * (1 - 1.5 * shy); c.add(.tilt, -0.4 * side * k); c.jab.y += 0.28 * side * k; c.lean -= away * (0.08 * S * k); c.smile = 0.9 * max(0, k); c.shut = max(c.shut ?? 0, 0.5 * max(0, k)); if a < 0.5 { c.see = h.at }
        case .back:
            // A dip under the finger, a hop, and it is content.
            let dip = p(0, 0.06, 0.1, 0.22), well = p(0.6, 0.8, 1.5, 2) * (1 - shy); c.add(.crouch, 0.3 * dip); c.add(.arch, rig.P.long ? 0 : -0.25 * dip); if c.s >= 0, h.s >= 0.1, h.s - c.dt < 0.1, free, m.tired < 0.7, rig.v[.crouch] < 0.75 { leap(S * mix(0.34, 0.06, rig.P.heavy) * big * (legless ? 0.4 : 1)) }; c.add(.raise, 0.7 * p(0.02, 0.1, 0.5, 0.8)); c.shut = max(c.shut ?? 0, 0.92 * well); c.smile = well; c.add(.wag, 0.6 * well * m.trusting); if legless || m.tired >= 0.7 { c.add(.sway, 0.8 * p(0.05, 0.12, 0.35, 0.6)) }
        case .belly:
            if rig.v[.crouch] > 0.7, free, shy < 0.4 { let k = p(0.05, 0.4, 1.7, 2.5); if rolls, performing.cape == nil { c.set([.over: 0.85, .reach: 0.5, .splay: 0.4, .headUp: 0], k) } else { c.set([.roll: 0.6 * side, .reach: 0.4], k) }; c.jab.y = 0.25 * sin(a * 9) * k; c.smile = k; c.shut = max(c.shut ?? 0, 0.5 * k); c.add(.wag, 0.5 * k) } // all feet in the air
            else { let k = p(0, 0.07, 0.5, 0.9); c.set([.tuck: 0.3, .arch: rig.P.long ? 0 : 0.45, .headUp: -0.5], k); c.add(.sway, 1.1 * p(0.08, 0.2, 0.5, 0.8)); c.see = a < 1 ? h.at : who; c.smile = 0.5 * (1 - shy) }
        case .tail:
            c.see = a < 1.2 ? h.at : who ?? h.at; if let i = h.part { let k = p(0, 0.05, 0.14, 0.35), U = rig.hanging[i].pts.last! - rig.hanging[i].pts[0]; c.flick = Flick(part: i, way: normalize(cross(UP, U) * -side + UP * 0.4 * length(U) + U * 0.3), much: 0.5 * k) }; c.add(.raise, 0.6 * p(0.02, 0.1, 0.6, 1)); c.add(.bend, -0.45 * side * p(0.1, 0.35, 1, 1.5))
            let long = h.part.map { rig.hanging[$0].q.len > 0.7 * S } ?? false; if free, !rig.P.long, h.round < 0, h.s < 0.3, h.s - c.dt <= 0.25, h.s > 0.25, m.tired < 0.6, shy < 0.5 { if long, m.eager > 0.4 { h.round = 0; performing.mark.y = rig.heading; performing.side = side } else { turn(to: atan2(h.at.x - rig.pos.x, h.at.z - rig.pos.z)) } }
        case .foot:
            let k = p(0.03, 0.12, 0.55, 0.8), aside = left * (side * 0.16 * S); if spareFoot { let to = paw(side), j = rig.spare(side), mine = j.map { length(rig.legs[$0].w - h.at) < 0.6 * S } ?? false; c.paws = [.init(side: side, at: to + UP * (0.28 * S * k) - ahead * (0.05 * S * k), much: (mine ? 1 : 0.7) * p(0.02, 0.1, 0.7, 0.95))]; if free, h.s >= 0.72, h.s - c.dt < 0.72 { rig.shift(aside * 0.5) } }
            c.see = a < 1 ? h.at : who; c.add(.nod, 0.3 * k); c.jab.z += 0.15 * side * k; c.add(.roll, -0.12 * side * k); c.add(.raise, 0.4 * k)
        case .hard: // it holds quite still for that, and is rather proud
            let k = p(0.12, 0.35, 1.3, 1.9) * (1 - shy), knocked = p(0, 0.05, 0.1, 0.22); c.add(.raise, 0.5 * knocked); c.add(.crouch, 0.12 * knocked); c.set([.headUp: 0.55, .tall: 0.5, .sway: 0, .wag: 0, .raise: 0.3, .tilt: 0], k); c.shut = max(c.shut ?? 0, 0.55 * k); c.smile = 0.55 * k; if k > 0.5 { c.jab = .zero }
        }
        if h.round >= 0 { // once round after it
            h.round += c.dt * mix(3.6, 6.2, m.eager) * slow; if h.round > 2 * .pi + 0.3 { h.round = -1; rig.stop() } else { rig.go(rig.pos.x, rig.pos.z, speed: 1, near: 0.3, face: performing.mark.y + performing.side * min(h.round + 0.5, 2 * .pi)); c.add(.bend, 0.55 * performing.side); c.see = rig.hanging.first { $0.q.tail }?.pts.last ?? h.at; c.open = 0.25; h.s = min(h.s, 1) }
        }
    }

    /// Five times and more: that is enough. A few steps away, and it sits down with its back to you. One look round, and after eight seconds all is well.
    private mutating func sulk(_ c: inout Cue, _ m: Manner, _ now: Now, _ free: Bool) {
        var h = performing.hands; defer { performing.hands = h }; if h.sulks < 0 { if free, h.taps.count > 5 { h.sulks = 0; h.round = -1; performing.mark = h.at; h.taps = []; performing.target = nil } else { return } }; h.sulks += c.dt; let a = h.sulks, S = c.S; if a > 8 || !free { h.sulks = -1; rig.stop(); return }
        let you = now.you ?? performing.mark, from = way(V3(you.x, 0, you.z), rig.pos), off = atan2(from.x, from.z), sits = smooth(1.1, 1.7, a) * (1 - smooth(7.2, 8, a)), peek = smooth(4.6, 4.9, a) * (1 - smooth(5.9, 6.2, a)), upright = rig.P.leaning < 0.45 || rig.P.long; if a < 0.9 { back(c.dt * S * 0.9) } else { turn(to: off) }
        c.nose = nil; c.paws = []; c.flick = nil; c.see = a < 0.9 || peek > 0.2 ? you : rig.pos + from * (4 * S) + UP * (0.6 * S); c.set([.pitch: upright ? 0 : -0.4 * sits, .crouch: upright ? 0.4 * sits : 0.2 * sits, .headUp: 0.35 - 0.3 * sits + 0.25 * peek, .flatten: 0.65 * (1 - 0.5 * peek), .look: a < 0.9 ? 1 : peek, .wag: 0, .raise: 0, .tilt: 0]); c.smile = -0.45; c.shut = 0.3 * sits * (1 - peek); c.worry = 0; c.lean = .zero
    }

    /// Tapped while it sleeps: first an ear; at the second a look out of half an eye; at the third it is awake, with a yawn. Stroked, it sleeps on, and smiles.
    private mutating func stir(_ c: inout Cue, _ m: Manner) {
        var h = performing.hands; defer { performing.hands = h }; let a = h.s, n = h.taps.count; func p(_ q: Double, _ r: Double, _ s: Double, _ t: Double) -> Double { smooth(q, r, a) * (1 - smooth(s, t, a)) }
        if let palm = h.palm { let k = smooth(0.2, 0.8, h.under); c.smile = max(c.smile ?? 0, 0.95 * k); c.lean += way(rig.mid, palm) * (0.07 * c.S * k); c.deep = max(c.deep, 0.6 * k); c.add(.tilt, 0.15 * performing.side * k) }
        let ear = p(0, 0.05, 0.12, 0.3) + 0.7 * p(0.38, 0.44, 0.5, 0.65), i = h.spot == .ear ? h.part : rig.hanging.indices.filter { rig.hanging[$0].q.region == .crown && rig.hanging[$0].q.drawn && rig.hanging[$0].q.hardness < 0.6 }.min { length(rig.hanging[$0].pts.last! - h.at) < length(rig.hanging[$1].pts.last! - h.at) }
        if let i { c.flick = Flick(part: i, way: way(h.at, rig.head) + UP * 0.6, much: 0.6 * ear) } else { c.add(.sway, 0.5 * ear); c.jab.z += 0.15 * ear }
        // How awake that makes it. It falls asleep again, unless life has it get up.
        let wakes = a < 4 ? (n >= 3 ? 1.0 : n == 2 ? 0.45 : 0) : 0; h.woken = toward(h.woken, wakes, wakes > h.woken ? 7 : 1.1, c.dt); let w = h.woken; if w < 0.01 { h.woken = 0; return }; c.wakes = w; c.set([.headUp: n >= 3 ? 0.35 : 0.1, .look: 0.8], w * 0.9); c.see = h.at
        if w > 0.6 { let y = p(0.7, 1.3, 1.9, 2.5); c.open = 1.05 * y; c.wakes = w * (1 - 0.95 * y); c.add(.headUp, 0.35 * y); c.add(.reach, 0.5 * y); c.add(.crouch, -0.25 * w) }
    }
}
