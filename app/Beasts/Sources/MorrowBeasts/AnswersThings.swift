// What it does about a thing that a finger has: a ball, something to eat, a blanket. It sees for itself what that is and where it goes (`Stuff.finger`), so nobody
// has to tell it. Like everything in Answers.swift it is the body's own, comes at once, and ends as soon as life has it do something.
//
// Eyes first, then ears and head, then all of it. How far it goes depends on who it is: who is lively creeps up, hops for it and is taken in by a feint; who is
// tired only looks; who doesn't trust you stays a body's length away and makes a long neck. And everybody has seen enough of it after a while.
import Foundation

/// What it knows of the thing in somebody's hand.
struct Attention: Sendable {
    /// Which it is, what, where, how fast it goes, and for how long it has been in the hand. Since when it isn't any more.
    var id: Int?, kind = Stuff.Kind.other, at = V3.zero, v = V3.zero, s = 0.0, gone = 99.0
    /// How much it still cares, 0 to 1. For how long its nose has been at it, and for how long it has been turning away from it.
    var cares = 1.0, near = 0.0, no = 0.0
    /// How fast it went at most a moment ago, and which way; and how long ago that came to nothing.
    var peak = 0.0, way = V3.zero, feint = 99.0
    /// When it last hopped for it, and how often it has.
    var hopped = 99.0, hops = 0
    /// It wriggles its rump before it pounces; it pounces; it pulls, and for how long in all it will; and since when it sits there on its behind.
    var stalks = 0.0, pounces = -1.0, pulls = -1.0, pulled = 0.0, most = 4.0, fell = 99.0
    /// The thing was in the hand just now.
    var held: Bool { id != nil && gone == 0 }
    /// It is about that, and about nothing else.
    var busy: Bool { held && (cares > 0.3 || near > 0.2) || gone < 1.8 || feint < 2.6 || pounces >= 0 || pulls >= 0 || fell < 2 }
    var over: Bool { !held && gone > 3 && feint > 3 && pounces < 0 && pulls < 0 && fell > 2.5 }
}

/// What one plays with: fetching it, pushing it, sniffing at it. As long as a finger has that, it can't be done.
private let games: Set<String> = ["Action_PlayCatch", "Action_Push", "Action_ChaseTogether", "Action_Investigate"]

extension Beast {
    /// Keeps up with what is in the hand.
    mutating func notice(_ now: Now, _ st: [Stuff], _ dt: Double) {
        var h = performing.held; h.feint += dt; h.hopped += dt; h.fell += dt
        if let j = st.firstIndex(where: { $0.finger != nil && $0.cloth?.isWorn != true }) {
            let o = st[j], at = o.cloth.map(\.trail) ?? o.at; if h.id != o.id || h.gone > 0.6 { let fell = h.fell; h = Attention(id: o.id, kind: o.kind, at: at, gone: 0); h.fell = fell; performing.settling = true }; h.gone = 0; h.s += dt
            h.v = lerp(h.v, (at - h.at) / max(dt, 1e-3), 1 - exp(-dt * 14)); h.at = at; let speed = length(h.v), S = rig.P.S; h.peak *= exp(-dt * 4); if speed > h.peak { h.peak = speed; h.way = h.v / max(speed, 1e-9) }
            // It cares for what moves. What just hangs there is soon only a thing, unless it can be eaten.
            let m = nature(now), bores = o.kind == .food && hungry(now) > 0.15 ? 60 : mix(9, 24, m.eager); h.cares = clamp(h.cares + dt * (min(speed / S, 3) * 0.3 - 1 / bores))
        } else { h.gone += dt; if let k = st.firstIndex(where: { $0.id == h.id }), st[k].cloth == nil { h.at = st[k].at; h.v = st[k].speed } }
        performing.held = h
    }
    /// How much it would like to eat now. What the game knows goes before what it feels.
    private func hungry(_ now: Now) -> Double { now.hungry ?? max(0.3, now.feel[.hunger]) * (1 - max(now.feel[.nausea], now.feel[.queasy])) }
    /// What it does with that thing can wait as long as a finger has it.
    func waits(_ now: Now) -> Bool { performing.held.held && now.performance.map { games.contains($0.action) && $0.thing == performing.held.id } == true }

    /// All of that, laid over what is asked already.
    mutating func attend(_ c: inout Cue, _ now: Now, _ st: inout [Stuff], free: Bool) {
        under(&c, now, free); let h = performing.held; if h.over || now.doing == .nap || ["Action_Sleep", "Action_Nap"].contains(now.performance?.action) { return }; let m = nature(now)
        guard free else {
            if performing.held.pulls >= 0 { letGo(&st); performing.held.pulls = -1 }
            // It has something to do, and only glances over.
            if h.held, now.performance?.thing != h.id, h.s.truncatingRemainder(dividingBy: 4.5) < 1.1, h.cares > 0.3 { c.see = h.at; c.add(.raise, 0.4) }; return
        }
        if h.fell < 2 { sitsThere(&c, now); return }; if h.pulls >= 0 { tug(&c, m, now, &st); return }
        if h.feint < 2.6 { fooled(&c, now); return }; if !h.held { after(&c, m, now, st); return }
        if h.cares < 0.3 && h.near < 0.2 { return }; if h.kind == .cloth { stalkEnd(&c, m, &st) } else { follow(&c, m, now) }
    }

    /// Its eyes and its head are on it, it turns round for it, comes nearer, stands up for it, hops, or begs.
    private mutating func follow(_ c: inout Cue, _ m: Manner, _ now: Now) {
        var h = performing.held; defer { performing.held = h }; let S = c.S, at = h.at, to = way(rig.pos, at), off = angle(atan2(to.x, to.z) - rig.heading), far = gap(at, rig.pos) - rig.foremost, high = (at.y - rig.head.y) / S, food = h.kind == .food || h.kind == .crumbs, appetite = food ? hungry(now) : 0, shy = m.wary, tired = m.tired, upright = rig.P.leaning < 0.45 || rig.P.long
        let soon = smooth(0.05, 0.3, h.s), all = smooth(0.25, 0.7, h.s) * (1 - smooth(0.5, 0.85, tired)), likes = food ? clamp(appetite * 1.6) : m.eager, over = smooth(0.2, 0.75, high) * smooth(1.7 * S, 0.5 * S, far) * all * (1 - shy); c.see = at
        c.set([.look: 1, .headUp: clamp(0.3 + 0.55 * high, -0.5, 1), .raise: 0.75 * soon * (1 - 0.7 * shy), .flatten: 0.5 * shy, .crouch: 0.25 * shy, .wag: 0.55 * likes * all * (1 - shy), .droop: 0], soon); c.smile = 0.4 * likes * (1 - shy)
        // What is behind it makes it turn round.
        if all > 0.3 { if rig.P.long { if abs(off) > 0.9 { rig.go(at.x, at.z, speed: 0.5, near: rig.foremost + 0.6 * S) } else { c.add(.bend, 0.3 * clamp(off, -1, 1)) } } else if abs(off) > 0.5 || rig.goal != nil && abs(off) > 0.25 && far < 0 { turn(to: atan2(to.x, to.z)) } }

        // It comes nearer: low and slowly to a toy, straight to what it would like to eat. Who doesn't trust you keeps its distance.
        let keeps = shy > 0.45 ? 1.2 * S : food ? 0 : 0.55 * S, comes = all > 0.5 && abs(off) < 0.8 && h.s > mix(1.5, 0.45, likes) && likes > 0.25 && h.cares > 0.35
        if comes, far > keeps + (food ? 0.08 : 0.3) * S { _ = walk(to: at, before: rig.foremost + keeps, speed: food && shy < 0.45 ? mix(0.55, 1.15, likes) : 0.5); if !food { c.add(.crouch, 0.3); c.set([.headUp: -0.05], 0.6) } } else if shy > 0.45, far < 0.5 * S, all > 0.3 { back(c.dt * S * 0.8) } else if rig.goal != nil, abs(off) < 0.25 { rig.stop() }
        if shy > 0.45 { c.thrust += to * (0.2 * S * smooth(2.2 * S, 1.1 * S, far) * (food ? 1 : 0.4)) }

        // Above it: it stretches, and stands up on its hind feet. And it hops for it, once or twice.
        if over > 0.02 {
            c.set([.pitch: upright ? 0 : -0.8, .tall: 0.9, .headUp: 1, .reach: upright ? 0.3 : 0, .crouch: 0], over); if spareFoot, !upright || !rig.P.legless { c.paws = [1.0, -1].map { s in .init(side: s, at: paw(s) + UP * (0.5 * S) + to * (0.2 * S), much: 0.8 * over) } }
            if over > 0.75, likes > 0.4, h.s > 1.2, h.hops < 2, h.hopped > 2.2, rig.goal == nil { h.hopped = 0; h.hops += 1; leap(S * mix(0.34, 0.07, rig.P.heavy) * (rig.P.legless ? 0.4 : 1)) }
        } else if !food {
            // Ready: low in front, its rump up, and that can't keep still while it moves.
            let ready = smooth(0.35, 0.75, m.eager) * smooth(0.35, 0.6, h.cares) * smooth(2.6 * S, 1.2 * S, far) * all * (1 - shy), stirs = smooth(0.3, 1.5, length(h.v) / S); c.set([.pitch: upright ? 0 : 0.5, .crouch: 0.3, .reach: 0.3, .wag: 1], ready); c.add(.sway, 0.5 * ready * stirs * c.beat(1.6)); c.open = 0.25 * ready
        }
        nosed(&c, m, now, &h, appetite, food)

        // The hand went fast, and the thing is still in it. That was a feint, and who is lively is taken in by it.
        if !food, h.peak > 4.5 * S, length(h.v) < 0.25 * h.peak, h.feint > 4, likes > 0.35, shy < 0.5, tired < 0.5 { h.feint = 0; h.peak = 0; performing.target = nil }
    }

    /// Its nose is at it, or nearly.
    private mutating func nosed(_ c: inout Cue, _ m: Manner, _ now: Now, _ h: inout Attention, _ appetite: Double, _ food: Bool) {
        let S = c.S, d = length(h.at - front), q = smooth(1.3 * S, 0.45 * S, d) * (1 - 0.8 * smooth(0.45, 0.7, m.wary)), to = way(rig.pos, h.at), least = 0.12 * S; h.near = d < (food && appetite <= 0.15 ? 1.7 : 0.55) * S ? h.near + c.dt : max(0, h.near - 2 * c.dt); if q <= 0.02 && h.near <= 0 { h.no = 0; return }
        // It smells it: small quick nods, and a long neck. Its nose goes along with it.
        if h.no == 0 { c.nose = q > 0.25 ? h.at - to * least : nil; c.thrust += to * (min(0.24 * S, max(0, d - least)) * q); c.jab.x += 0.06 * sin(h.s * 25) * q }
        if food, appetite > 0.15 { // Now? It opens its mouth for it. The bite itself is for life to say.
            let wants = smooth(0.5, 0.9, h.near) * smooth(0.15, 0.4, appetite); c.open = 0.5 * wants * c.beat(1.5); c.smile = 0.6; if !hasMouth { c.add(.sway, 0.6 * wants) }
            // It comes no nearer. Then it asks: sitting, one foot and then the other.
            if h.near < 0.3, h.s > 3 { let asks = smooth(3, 3.8, h.s), u = h.s.truncatingRemainder(dividingBy: 3.2); c.see = u < 2 ? h.at : now.you ?? h.at; c.set([.pitch: rig.P.leaning < 0.45 || rig.P.long ? 0 : -0.5, .tilt: 0.3 * performing.side], asks); if spareFoot { c.paws = [1.0, -1].map { s in let up = max(0, sin(h.s * 5 + (s > 0 ? 0 : .pi))); return .init(side: s, at: paw(s) + UP * (0.3 * S * up) + to * (0.1 * S * up), much: asks) } } }
        } else if food { // It isn't hungry, or is ill from that: it smells it, and really not. If it stays there it is pushed away.
            if h.near > 0.7 || h.no > 0 { h.no += c.dt }; let a = h.no; if a <= 0 { return }; let s = performing.side, off = smooth(0, 0.4, a), u = a.truncatingRemainder(dividingBy: 3.6), push = smooth(2.5, 2.65, u) * (1 - smooth(2.75, 3.05, u)), ill = max(now.feel[.nausea], now.feel[.queasy]); c.nose = nil; if h.near <= 0, a > 1 { h.no = 0 }
            c.see = push > 0.1 ? h.at : rig.pos + (left * s + ahead * 0.3) * (3 * S) + UP * (rig.P.H * 0.5); c.jab.y = 0.4 * s * off * (1 - push) - 0.85 * s * push; c.lean -= to * (0.14 * S * off); c.set([.headUp: 0.3, .bend: 0.3 * s, .away: 0.3 * s, .flatten: 0.7, .raise: 0, .wag: 0, .look: push > 0.1 ? 1 : 0.3], off); c.open = 0; c.smile = -0.85 * off; c.shut = max(0.35, 0.9 * ill) * off * (1 - push); c.worry = 0.4 * off
        } else if h.near > 0.4 { c.open = 0.3 * c.beat(1.2) }
    }

    /// It has run off after nothing. It stops, looks for it there, and comes to think who has it.
    private mutating func fooled(_ c: inout Cue, _ now: Now) {
        let h = performing.held, a = h.feint, S = c.S, there = rig.pos + h.way * (4 * S), flat = V3(h.way.x, 0, h.way.z), l = length(flat), to = l > 0.1 ? flat / l : ahead
        if a < 0.6 { rig.go(rig.pos.x + to.x * S, rig.pos.z + to.z * S, speed: 1.6, near: 0.1); c.see = there; c.set([.headUp: 0.1, .raise: 0.4, .wag: 0.6]); c.open = 0.35 } else if a < 1.6 { if rig.goal != nil { rig.stop() }; c.see = V3(there.x, rig.head.y, there.z) + left * (2.5 * S * sin((a - 0.6) * 7)); c.set([.headUp: 0.45, .raise: 1, .tall: 0.3, .wag: 0]) } else {
            let asks = smooth(1.7, 2, a); let d = way(rig.pos, h.at); turn(to: atan2(d.x, d.z)); c.see = a < 2.1 ? now.you ?? h.at : h.at; c.set([.tilt: 0.4 * performing.side * asks, .headUp: 0.4, .raise: 0.7, .flatten: 0]) }
    }

    /// Somebody has let go of it. Its eyes stay on it; and if it flies, who is lively is after it before life has said so.
    private mutating func after(_ c: inout Cue, _ m: Manner, _ now: Now, _ st: [Stuff]) {
        let h = performing.held; guard h.gone < 2.5, let k = st.firstIndex(where: { $0.id == h.id }), st[k].much > 0.02 else { return }; let S = c.S, flies = length(h.v) > 1.1 * S; c.see = st[k].cloth?.middle ?? h.at; c.set([.raise: 0.7 * (1 - m.wary), .headUp: 0.3, .look: 1])
        if st[k].cloth == nil, h.kind == .ball, m.eager > 0.35, m.wary < 0.5, m.tired < 0.6, h.gone < 1.7, flies || rig.goal != nil { _ = walk(to: h.at, before: rig.nosing * 0.95, speed: mix(1, 1.7, m.eager)); c.open = 0.3; c.set([.wag: 0.4, .headUp: 0.05], 0.8) } else if h.gone > 1.7, h.gone < 1.9, h.kind == .ball { rig.stop() } else if gap(h.at, rig.pos) > 0.2 * S, m.tired < 0.7, rig.goal == nil { face(h.at) }
    }

    // ---- The blanket ----

    /// An end of it drags over the ground. It looks at that, creeps up, its rump wriggles, and it is on it, and has it.
    private mutating func stalkEnd(_ c: inout Cue, _ m: Manner, _ st: inout [Stuff]) {
        var h = performing.held; defer { performing.held = h }; let S = c.S, end = h.at, to = way(rig.pos, end), far = gap(end, rig.pos) - rig.foremost, low = end.y - c.ground.y(end.x, end.z) < 0.55 * S + 0.1, plays = m.eager > 0.35 && m.wary < 0.5 && m.tired < 0.6, off = angle(atan2(to.x, to.z) - rig.heading), upright = rig.P.leaning < 0.45 || rig.P.long
        c.see = end; let k = smooth(0.05, 0.3, h.s); c.set([.look: 1, .raise: 0.7 * (1 - m.wary), .flatten: 0.5 * m.wary, .headUp: 0.2, .crouch: 0.3 * m.wary], k); if h.s < 0.35 { return }
        if h.pounces >= 0 {
            h.pounces += c.dt; let a = h.pounces; if a < 0.3 { rig.shift(to * min(max(0, far + 0.25 * S), 2.6 * S * c.dt)) }; c.down = a > 0.12 ? end : nil; c.open = 0.6; c.set([.pitch: upright ? 0 : 0.3, .reach: 0.6, .headUp: -0.3, .raise: 0.5])
            if a > 0.34 { h.pounces = -1; h.stalks = 0; if let i = st.firstIndex(where: { $0.id == h.id }), far < 1.2 * S, low { take(i, &st); performing.happened.append(.bite); h.pulls = 0; h.pulled = 0; h.most = performing.chance.next(3, 6) } }; return
        }
        // It is held above it. Then it keeps still and looks up, a little smaller than before.
        if let f = st.first(where: { $0.id == h.id })?.finger, isUnder(f) { h.stalks = 0; if rig.goal != nil { rig.stop() }; c.see = f; c.set([.headUp: 0.7, .crouch: 0.25, .raise: 0.3, .wag: 0]); return }
        if abs(off) > 0.5, !rig.P.long { turn(to: atan2(to.x, to.z)); return }; guard plays, low else { h.stalks = 0; if rig.goal != nil { rig.stop() }; return }
        if far > 0.75 * S { h.stalks = max(0, h.stalks - c.dt); _ = walk(to: end, before: rig.foremost + 0.5 * S, speed: mix(0.5, 1, m.eager)); c.set([.crouch: 0.45, .headUp: -0.1, .flatten: 0.3]) } else {
            if rig.goal != nil { rig.stop() }; h.stalks += c.dt; let w = smooth(0, 0.2, h.stalks); c.set([.crouch: 0.4, .pitch: upright ? 0 : 0.4, .headUp: 0, .wag: 0.8], w); c.add(.sway, 0.9 * w * sin(h.stalks * 17)); if h.stalks > mix(1, 0.5, m.eager) { h.pounces = 0; leap(S * mix(0.2, 0.04, rig.P.heavy) * (rig.P.legless ? 0.3 : 1)) }
        }
    }
    /// It has one end and you have the other. It sets its feet, leans back, shakes its head; and after a few seconds one of the two lets go.
    private mutating func tug(_ c: inout Cue, _ m: Manner, _ now: Now, _ st: inout [Stuff]) {
        var h = performing.held; defer { performing.held = h }; let S = c.S; h.pulls += c.dt; guard let hold = performing.hold, let i = st.firstIndex(where: { $0.id == hold.id }), let cloth = st[i].cloth else { h.pulls = -1; return }; let upright = rig.P.leaning < 0.45 || rig.P.long
        guard let f = st[i].finger else { // You have let go. Down it goes; and then it has won, and shakes what it has won.
            if h.gone < 0.05, h.pulled > 0.3 { h.fell = 0.0; h.pulls = -1; letGo(&st); return }; let a = h.gone, k = smooth(0, 0.2, a) * (1 - smooth(0.9, 1.2, a)); c.jab.y = 0.6 * sin(a * 22) * k; c.set([.headUp: 0.4, .wag: 1, .raise: 0.6]); c.open = 0.2; c.see = now.you; if a > 1.3 { letGo(&st); h.pulls = -1 }; return
        }
        let pull = cloth.pull.much, to = way(rig.pos, f), b = smooth(0, 0.3, h.pulls), u = h.pulls.truncatingRemainder(dividingBy: 1.7), shake = smooth(0.9, 1, u) * (1 - smooth(1.45, 1.6, u)); h.pulled += pull * c.dt
        if !rig.P.long { face(f) }; c.see = f; c.open = 0.22; c.lean -= to * (0.2 * S * b); c.set([.crouch: 0.42 + 0.15 * pull, .pitch: upright ? 0 : 0.22, .headUp: -0.05, .flatten: 0.5, .raise: 0, .wag: 0.7 * m.eager, .tuck: 0, .spread: 0.2], b); c.jab.y += 0.5 * sin(h.pulls * 21) * shake; c.smile = 0.3; if pull < 0.1, h.pulls > 0.5 { back(c.dt * S * 0.55) }
        if h.pulled > h.most || h.pulls > 9 {
            // Who is heavy has it. Who is light loses it, and both end on their behinds.
            if performing.chance.next() < mix(0.25, 0.9, rig.P.heavy) { st[i].drop() }; letGo(&st); h.pulls = -1; h.fell = 0; h.cares = 0.9
        }
    }
    /// There it sits, all of a sudden. It is surprised; and then it was fun.
    private mutating func sitsThere(_ c: inout Cue, _ now: Now) {
        let a = performing.held.fell, down = smooth(0, 0.16, a) * (1 - smooth(1.3, 1.9, a)), back = smooth(0, 0.1, a) * (1 - smooth(0.12, 0.3, a)), glad = smooth(0.8, 1.1, a), upright = rig.P.leaning < 0.45 || rig.P.long, to = way(rig.pos, performing.held.at); if a < 0.25 { self.back(c.dt * c.S * 1.3) } else if rig.goal != nil { rig.stop() }
        c.lean -= to * (0.14 * c.S * back); c.set([.pitch: upright ? 0 : -0.85, .crouch: upright ? 0.6 : 0.35, .splay: 0.5, .headUp: 0.35, .raise: 0.9, .flatten: 0, .wag: 0.8 * glad, .tilt: 0.3 * performing.side * glad], down); c.see = a < 0.7 ? performing.held.at : now.you ?? performing.held.at; c.open = 0.3 * smooth(0, 0.1, a) * (1 - glad); c.smile = mix(-0.2, 0.9, glad); if a < c.dt * 1.5 { performing.happened.append(.thump) }
    }

    /// A blanket has come down over it. It ducks, sinks, wriggles; there is its head, and it looks at you.
    private mutating func under(_ c: inout Cue, _ now: Now, _ free: Bool) {
        guard let k = performing.cape, k.laid, k.off == nil, k.worn < 4, now.doing != .nap else { return }; if let a = now.performance?.action, a != "Action_WrapUp" { return }; let a = k.worn, duck = smooth(0, 0.25, a) * (1 - smooth(2, 2.35, a)), works = smooth(1, 1.25, a) * (1 - smooth(2.1, 2.4, a)), out = smooth(2.1, 2.4, a) * (1 - smooth(3.4, 4, a)), one = rig.P.one
        rig.stop(); c.set([.crouch: 0.85, .headUp: -0.7, .flatten: 1, .tuck: 0.6, .raise: 0, .pitch: 0], duck); c.add(.sway, 1.3 * works); c.add(.roll, 0.16 * sin(a * 13) * works); c.add(.bend, one ? 0 : 0.35 * sin(a * 9) * works); c.shut = max(c.shut ?? 0, 0.9 * duck); c.nose = nil
        if out > 0 { c.see = now.you ?? now.performance?.other?.head ?? c.see; c.thrust += ahead * (0.13 * c.S * out); c.set([.headUp: 0.75, .tall: 0.4, .crouch: 0.35, .look: 1, .tilt: 0.3 * performing.side, .raise: 0.6, .flatten: 0], out); c.shut = (1 - out) * 0.5; c.smile = 0.85 * out }
    }
}
