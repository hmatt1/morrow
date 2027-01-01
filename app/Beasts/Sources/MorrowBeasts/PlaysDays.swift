// What fills a day between its great moments: looking out for somebody, dozing, lying about, keeping away from somebody, a guest, and being looked at.
// These go on for a quarter of an hour and more. So most of the time next to nothing happens, and nothing comes round like a clock.
import Foundation

extension Beast {
    /// Until something small happens again: between a and b seconds. True in the step in which it does.
    private mutating func now(and a: Double, _ b: Double, _ c: Cue) -> Bool { if c.s < c.dt * 1.5 { performing.due = performing.chance.next(a * 0.4, b * 0.6) }; if c.s < performing.due { return false }; performing.since = c.s; performing.due = c.s + performing.chance.next(a, b); performing.turnOf = Int(performing.chance.next() * 997); return true }
    /// Since that happened, in seconds.
    private func since(_ c: Cue) -> Double { performing.since > c.s ? 99 : c.s - performing.since }

    /// It is about the hour. It goes to where somebody always comes from, gets as tall as it can, and looks there. Something moves, and it is nobody; it sinks a little, and hopes again.
    /// As soon as `other` is there it has seen them: for a moment nothing of it moves. Then it can't contain itself, and runs. If nobody comes it goes away slowly, and looks back once.
    mutating func lookOutFor(_ c: inout Cue) {
        let S = c.S, m = c.m, h = rig.P.heavy, at = c.p.spot ?? performing.home + V3(sin(performing.mark.y), 0, cos(performing.mark.y)) * (4 * S), came = c.p.other; if performing.total < c.dt * 1.5 { performing.mark.y = rig.heading }; c.brave = 0.9
        if came != nil && c.stage < 10 { rig.stop(); c.see = came!.head; c.go(10); return }
        switch c.stage {
        case -1: c.go(1)
        case 0: // There it goes, and quicker the nearer it gets.
            c.see = at + UP * S; c.set([.headUp: 0.45, .raise: 0.7, .wag: 0.25 * m.eager]); c.smile = 0.5; if walk(to: at, before: rig.nosing + 0.3 * S, speed: mix(0.8, 1.35, m.eager) * c.k) || c.s > 25 { c.go(1) }
        case 1 where (c.p.left ?? 99) < 7: c.go(5)
        case 1:
            rig.stop(); face(at); if now(and: 6, 13, c), performing.turnOf % 3 == 0, spareFoot { performing.side *= -1 }
            /// Its hope: new each time, and a little less as the minutes go by.
            let e = since(c), hope = smooth(0, 0.35, e) * (1 - smooth(3.2, 5.5, e)), less = 1 - 0.45 * smooth(60, 400, performing.total), sit = smooth(1.5, 4, c.s) * (1 - hope), far = at + way(rig.pos, at) * (9 * S), x = V3(far.z - rig.pos.z, 0, rig.pos.x - far.x) * 0.22
            c.see = far + x * wander(c.s * 0.23, 3) + UP * (S * (1 + 0.5 * hope)); c.lean = ahead * (0.13 * S * hope)
            c.set([.headUp: (0.35 + 0.6 * hope) * less, .tall: (0.25 + 0.95 * hope) * less, .pitch: rig.P.long || rig.P.leaning < 0.45 ? 0 : -0.42 * sit - 0.3 * hope * (1 - h), .crouch: 0.16 * sit, .raise: 0.35 + 0.65 * hope, .tilt: 0.28 * performing.side * smooth(0.8, 1.1, e) * (1 - smooth(2.6, 3.1, e)), .wag: 0.55 * smooth(0.4, 0.8, e) * (1 - smooth(2, 3, e)), .droop: 0.3 * (1 - hope) * (1.4 - less)])
            c.smile = mix(0.05, 0.7, hope) * less; c.shut = 0.1 * (1 - hope); c.deep = 0.9 * smooth(3.4, 4, e) * (1 - smooth(4.6, 5.4, e)); if e >= 3.9 && e - c.dt < 3.9 { performing.happened.append(.sigh) }
            if hope > 0.5 && spareFoot && !rig.many && performing.turnOf % 3 == 0 { c.paws = [.init(side: performing.side, at: paw(performing.side) + ahead * (0.08 * S) + UP * (0.22 * S), much: 0.9 * hope)] }
        case 5: // Nobody. It lets its head hang, turns away, and looks back once.
            let u = c.s, back = smooth(3.9, 4.2, u) * (1 - smooth(5.6, 6, u)); c.see = at + UP * S; if c.s < c.dt * 1.5 { performing.mark = rig.pos + way(at, rig.pos) * (2 * S) }
            c.set([.headUp: -0.45 + 0.6 * back, .droop: 0.8, .raise: 0.3 * back, .wag: 0, .look: u < 0.8 ? 1 : back, .tall: 0]); c.smile = -0.5; c.shut = 0.25 * (1 - back); c.deep = 1.3 * c.pulse(0.1, 0.4, 0.6, 1.2); if c.at(0.4) { performing.happened.append(.sigh) }; if u > 1.2 && back < 0.2 && u < 5 { _ = walk(onto: performing.mark, speed: 0.5) } else { rig.stop() }
        case 10: // There!
            let k = smooth(0, 0.08, c.s); c.see = came?.head ?? at; c.set([.headUp: 1 * k, .tall: 1.1 * k, .raise: k, .wag: 0, .crouch: 0, .pitch: 0, .tilt: 0, .droop: 0, .sway: 0]); c.shut = 0; c.open = 0.12; c.smile = 0.3; c.deep = -0.9; if came == nil { c.go(1) } else if c.s > 0.55 + 0.35 * h { performing.happened.append(.call); c.go(11) }
        case 11: // It is really them. All of it, on the spot.
            guard let o = came else { c.go(1); return }; let T = mix(0.58, 0.85, h), u = c.round(T) / T, up = pow(sin(.pi * u), 0.7); face(o.at); c.see = o.head
            if c.each(T) && !rig.P.legless { leap(mix(0.5, 0.07, h) * S * mix(0.7, 1.1, m.eager)) }
            c.set([.headUp: 0.7, .tall: 0.5 + 0.5 * up, .raise: 1, .wag: 1, .sway: 1.5, .spread: 0.8 * up, .pitch: rig.P.long ? 0 : -0.6 * up, .reach: 0.6 * up, .crouch: 0.45 * (1 - up), .bend: rig.P.long ? 0.6 * sin(c.s * 9) : 0.25 * sin(c.s * 11)]); c.smile = 1; c.open = 0.8; c.shut = 0.4 * up; if c.s > 1.8 - 0.8 * m.tired { c.go(12) }
        case 12:
            guard let o = came else { c.go(1); return }; c.see = o.head; c.smile = 1; c.set([.headUp: 0.25, .raise: 0.7, .wag: 1]); c.open = 0.5; if walk(to: o.at, before: close(to: o), speed: mix(1.3, 1.9, m.eager) * c.k) { c.go(13) }
        default: guard let o = came else { c.go(1); return }; c.smile = 1; c.see = o.head; nudges(&c, o); if gap(rig.pos, o.at) > close(to: o) * 1.5 { c.go(12) }
        }
    }

    /// A nap, wherever it is just then. It sits down as it is, its head sinks, and once more, and then it lies there. An ear goes to every sound, and now and then one eye opens, to see whether all is well.
    mutating func doze(_ c: inout Cue) {
        c.brave = 0.85; c.smile = 0.35; rig.stop(); let S = c.S, one = rig.P.one, long = rig.P.long
        switch c.stage {
        case -1: c.go(1)
        case 0: // It doesn't want to sleep at all.
            let u = c.s / mix(3.6, 4.6, rig.P.heavy), nod = smooth(0.05, 0.3, u) * (1 - smooth(0.33, 0.37, u)) + smooth(0.45, 0.72, u) * (1 - smooth(0.75, 0.79, u)) * 1.1 + smooth(0.84, 1, u), down = smooth(0.1, 1, u); c.set([.crouch: 0.9 * down, .tuck: 0.8 * smooth(0.5, 1, u), .headUp: 0.15 - 0.85 * nod, .nod: 0.3 * nod, .droop: 0.5, .raise: 0, .flatten: 0.2, .look: 0.3, .wag: 0]); c.shut = 0.45 + 0.5 * nod; c.open = 0.9 * smooth(0.38, 0.41, u) * (1 - smooth(0.43, 0.47, u)); if u > 1 { c.go(1) }
        case 1 where (c.p.left ?? 99) < 6: c.go(2)
        case 1:
            if now(and: 9, 24, c) { performing.side = performing.turnOf % 2 == 0 ? 1 : -1 }; let e = since(c), hears = smooth(0, 0.12, e) * (1 - smooth(1.2, 1.6, e)), peeks = performing.turnOf % 3 == 0, peek = peeks ? smooth(0.5, 0.9, e) * (1 - smooth(2.8, 3.8, e)) : 0, moves = performing.turnOf % 5 == 1 ? smooth(1.6, 2, e) * (1 - smooth(2.8, 3.4, e)) : 0, k = smooth(0, 1.2, c.s)
            // Its chin on the ground or on its side, and not rolled up as at night.
            c.set([.crouch: 0.95, .tuck: 0.9, .curl: (long ? 0.5 : one ? 0.1 : 0.3) * k, .wrap: 0.45 * k, .lie: one || long ? 0 : 0.5 * k, .headUp: mix(-0.6, 0.15, peek), .nod: 0.12 * (1 - peek), .tilt: 0.25 * performing.side * k, .look: 0.8 * peek, .flatten: 0.3 * (1 - hears), .raise: 0.65 * hears, .droop: 0.4 * (1 - hears), .wag: 0, .sway: 0.7 * moves]); c.jab.z = 0.06 * hears * sin(e * 30) * (1 - smooth(0.3, 0.5, e))
            c.shut = mix(0.97, 0.4, peek); c.deep = 0.8; c.see = c.p.other?.head ?? rig.pos + ahead * (3 * S) + left * (2 * S * performing.side) + UP * S
        default: // Was it asleep? It looks as if it hadn't been.
            let u = c.s, up = smooth(0.2, 1, u), shake = c.pulse(2.1, 2.3, 2.7, 3.1); c.see = c.p.other?.head; c.set([.crouch: 0.9 - 0.7 * up, .tuck: 0.9 * (1 - up), .headUp: 0.4 * up, .raise: 0.4 * up, .flatten: 0, .look: up, .sway: 1.6 * shake, .droop: 0.3 * (1 - up)]); c.jab.y = 0.25 * shake * sin(u * 25); c.shut = mix(0.9, 0.1, up) + 0.6 * shake; c.open = 0.9 * c.pulse(1.1, 1.4, 1.7, 2)
        }
    }

    /// It lies there and has nothing to do. It looks at this and at that, lays its chin down, sighs, turns a foot over, and looks at the next thing. The weaker it is, the longer its chin stays where it is.
    mutating func lieAbout(_ c: inout Cue) {
        let S = c.S, m = c.m, one = rig.P.one, long = rig.P.long; c.brave = 0.75; c.smile = 0.35; rig.stop(); if c.stage < 1 { if c.stage < 0 { c.go(1) }; let k = smooth(0.2, 1.2, c.s); c.set([.crouch: 0.9 * k, .tuck: 0.6 * k, .headUp: 0.1, .raise: 0.2]); if c.s > 1.3 { c.go(1) }; return }
        if now(and: 4 + 5 * m.tired, 9 + 9 * m.tired, c) { let a = performing.chance.next(-1.2, 1.2); performing.mark = V3(a, performing.chance.next(0.1, 1.3), 0) }
        let e = since(c), what = performing.turnOf % 7, weak = max(m.tired, 0.6 * (1 - m.eager)), chin = smooth(2.2, 3.4, e) * mix(0.55, 1, weak), up = smooth(0, 0.5, e) * (1 - chin), a = rig.heading + performing.mark.x, k = smooth(0, 1.5, c.s)
        /// A sigh, a yawn, a stretched leg, its tail going once to and fro, a flick of an ear.
        let sighs = what == 0 ? smooth(3.4, 3.9, e) * (1 - smooth(4.2, 5, e)) : 0, yawns = what == 1 ? smooth(0.8, 1.3, e) * (1 - smooth(1.9, 2.3, e)) : 0, reach = what == 2 || what == 3 ? smooth(1, 1.8, e) * (1 - smooth(3, 4, e)) : 0, tail = what == 4 ? smooth(0.5, 0.8, e) * (1 - smooth(2, 2.5, e)) : 0, flick = smooth(0.1, 0.16, e) * (1 - smooth(0.25, 0.4, e))
        c.see = rig.pos + V3(sin(a), 0, cos(a)) * (5 * S) + UP * (S * performing.mark.y * (1 - chin))
        c.set([.crouch: 0.95, .tuck: 0.85 * (1 - 0.5 * reach), .lie: one || long ? 0 : 0.45 * k, .roll: long ? 0 : 0.2 * performing.side * k, .curl: long ? 0.3 * k : 0, .bend: 0.16 * performing.side * k, .headUp: mix(0.35 * (1 - 0.6 * weak), -0.65, chin) + 0.3 * yawns, .nod: 0.1 * chin - 0.2 * yawns, .tilt: 0.18 * performing.side * chin, .look: mix(0.9, 0.45, chin), .raise: 0.3 * up + 0.5 * flick, .droop: 0.35 + 0.2 * weak, .flatten: 0, .wag: 0.7 * tail, .reach: 0.5 * reach, .wrap: 0.15 * k])
        if reach > 0 && spareFoot { c.paws = [.init(side: -performing.side, at: paw(-performing.side) + ahead * (0.3 * S * reach), much: reach)] }
        c.shut = max(0.25 + 0.3 * chin + 0.2 * weak, 0.95 * yawns, 0.8 * sighs); c.open = 1.1 * yawns; c.deep = 0.3 + 1.3 * sighs; if what == 0 && e >= 3.9 && e - c.dt < 3.9 { performing.happened.append(.sigh) }; if c.ends { c.set([.headUp: 0.4, .crouch: 0.5]); c.shut = 0.1 }
    }

    /// Not near them. It has seen them, gets small, goes backward first and then away in a bow, always with one eye on them; and from there it watches. Whoever comes nearer makes it go farther.
    /// Who sulks isn't afraid. It goes as well, but upright, sits down with its back to them, and looks whether they have noticed.
    mutating func keepAway(_ c: inout Cue) {
        let S = c.S, sulks = performing.sulks > 0.4 && c.m.wary < 0.75, w = sulks ? 0 : max(0.55, c.m.wary), o = c.p.other, from = o.map { way($0.at, rig.pos) } ?? -ahead, mine = c.p.spot ?? performing.home + from * max(4.5 * S, 2.2 * (o?.large ?? 0)), near = o.map { gap($0.at, rig.pos) - $0.reach(toward: rig.pos) } ?? 99, x = V3(from.z, 0, -from.x) * performing.side; c.brave = 0.7; c.see = o?.head; c.worry = 0.9 * w; c.tremble = 0.35 * w; c.smile = -0.6
        switch c.stage {
        case -1: c.go(3)
        case 0: rig.stop(); let k = smooth(0, 0.15, c.s); c.set([.headUp: sulks ? 0.3 * k : -0.1 - 0.2 * w, .crouch: 0.5 * w * k, .flatten: (sulks ? 0.5 : 1) * k, .raise: 0, .wag: 0, .wrap: 0.3 * w]); c.lean = from * (0.16 * S * k); if c.s > 0.5 && c.s < 1.2 && !sulks { back(c.dt * S * 0.7) }; if c.s > 1.5 { c.go(1) }
        case 1: // Away. Its feet go there, and its head stays with them.
            let halt = w > 0 && c.round(2.7) > 2, to = mine + x * (min(1.2 * S, 0.25 * gap(rig.pos, mine))); c.set([.headUp: sulks ? 0.4 : -0.3, .crouch: 0.45 * w, .flatten: sulks ? 0.6 : 1, .raise: 0, .droop: 0.4, .wag: 0, .look: sulks ? 0 : 1, .wrap: 0.25 * w, .tall: sulks ? 0.3 : 0]); if halt { rig.stop() } else if walk(onto: gap(rig.pos, mine) < 1.3 * S ? mine : to, speed: sulks ? 0.75 : 1.1 * c.k, near: 0.2) || c.s > 25 { if gap(rig.pos, mine) < 1.6 * S || c.s > 25 { c.go(3) } }
        default:
            if near < 1.6 * S + rig.foremost && c.p.spot == nil && c.s > 1 { performing.home = rig.pos; c.go(1); return }
            rig.stop(); if let o { let a = atan2(o.at.x - rig.pos.x, o.at.z - rig.pos.z); turn(to: a + performing.side * (sulks ? 2.6 : 1.15)) }; let k = smooth(0.3, 1.6, c.s); _ = now(and: 5, 11, c); let e = since(c)
            if sulks { let peek = smooth(0, 0.3, e) * (1 - smooth(1.1, 1.3, e)); c.set([.crouch: 0.7 * k, .tuck: 0.5 * k, .headUp: -0.1 + 0.3 * peek, .look: peek, .away: 0.3 * performing.side * (1 - peek) * (rig.P.one ? 1 : 0.5), .flatten: 0.8 - 0.5 * peek, .droop: 0.5, .raise: 0, .wag: 0]); c.shut = 0.35 * (1 - peek); c.deep = 1.1 * smooth(2, 2.4, e) * (1 - smooth(3, 3.8, e)); if e >= 2.5 && e - c.dt < 2.5 { performing.happened.append(.sigh) }; return }
            // Every little thing makes it start. In between its eyes don't leave them.
            let start = smooth(0, 0.06, e) * (1 - smooth(0.2, 0.8, e)), round = performing.turnOf % 3 == 0 ? smooth(1.4, 1.6, e) * (1 - smooth(2.2, 2.4, e)) : 0; if round > 0.5 { c.see = rig.pos + from * (4 * S) + x * S + UP * S }
            c.set([.crouch: 0.62 * k + 0.25 * start, .tuck: 0.25 * k, .headUp: -0.15 + 0.35 * start, .flatten: 1 - 0.35 * round, .wrap: 0.4 * k, .spread: -0.4, .raise: 0, .wag: 0, .droop: 0.1, .look: 1]); c.lean = from * (0.1 * S * (1 + start)); c.shut = 0
        }
    }

    /// A guest. It runs there and stops, for it has been a while: nose to nose, is that you? It is. Then it nudges them again and again.
    mutating func greetGuest(_ c: inout Cue) {
        guard let o = c.p.other else { hopAbout(&c); return }; let S = c.S, m = c.m, to = way(rig.pos, o.at); c.see = o.head; c.smile = 1
        switch c.stage {
        case -1: c.go(1)
        case 0: face(o.at); let k = smooth(0.1, 0.4, c.s); c.set([.headUp: 0.8 * k, .tall: 0.5 * k, .raise: k, .tilt: 0.3 * performing.side * k, .wag: 0.5 * k]); if c.s > 0.9 { c.go(1) }
        case 1: c.set([.headUp: 0.2, .raise: 0.7, .wag: 0.8]); c.open = 0.35; if walk(to: o.at, before: close(to: o), speed: mix(0.95, 1.6, m.eager) * c.k) { c.go(2) }
        case 2: rig.stop(); let k = smooth(0, 0.3, c.s); c.nose = o.head; c.thrust += to * (0.16 * S * k); c.jab.x = 0.07 * sin(c.s * 25) * k; c.set([.headUp: 0.1, .raise: 0.5, .wag: 0.25, .look: 0.6, .crouch: 0.12 + 0.2 * m.wary]); c.smile = 0.4; c.open = 0.05; if c.s > 1.5 + m.wary { performing.happened.append(.call); c.go(3) }
        default: nudges(&c, o); if !o.player && gap(rig.pos, o.at) > close(to: o) * 1.5 { c.go(1) }
        }
    }

    /// Somebody is there and only looks, perhaps for an hour. It goes on with what it does, small things on the spot, and is a little different for that: now and then it looks whether they are
    /// still there. Who trusts them lies down nearer, and who doesn't keeps them at the edge of its eye.
    mutating func lookedAt(_ c: inout Cue) {
        let S = c.S, m = c.m; c.brave = 0.3; if c.stage < 1 { c.go(1) }; if now(and: mix(9, 5, max(m.wary, m.eager)), mix(18, 10, max(m.wary, m.eager)), c), let o = c.p.other, m.trusting > 0.55, m.wary < 0.3, performing.turnOf % 4 == 0, gap(rig.pos, o.at) > close(to: o) + 0.8 * S { performing.target = nil; performing.mark = rig.pos + way(rig.pos, o.at) * min(0.9 * S, gap(rig.pos, o.at) - close(to: o)); performing.comes = true }
        let e = since(c), what = performing.turnOf % 4, glance = smooth(0, 0.3, e) * (1 - smooth(1.6 + 1.6 * m.trusting, 2.1 + 1.6 * m.trusting, e)); c.smile = 0.3 + 0.5 * glance * m.trusting
        if performing.comes { c.see = c.p.other?.head; c.set([.headUp: 0.25, .raise: 0.4, .wag: 0.4]); if walk(onto: performing.mark, speed: 0.55 * c.k) || e > 4 { performing.comes = false }; return }
        rig.stop(); if glance > 0.05 { c.see = c.p.other?.head ?? c.p.spot; c.set([.look: 1, .headUp: 0.4 * (1 - m.wary), .raise: 0.6 * (1 - m.wary), .tilt: 0.3 * performing.side * smooth(0.6, 0.9, e) * m.trusting, .wag: 0.5 * m.trusting, .flatten: 0.6 * m.wary, .crouch: 0.3 * m.wary], glance) }
        let own = smooth(3.8, 4.4, e) * (1 - smooth(7, 7.8, e)); if own > 0.05 { switch what {
        case 1: c.down = own > 0.4 ? rig.pos + ahead * rig.nosing : nil; c.jab.x = 0.07 * sin(c.s * 25) * own; c.set([.look: 0, .bend: 0.25 * sin(c.s * 1.3)], own) // what is that in the grass
        case 2: c.set([.sway: 1.1 * c.beat(0.9), .crouch: 0.15, .raise: 0.3], own); c.shut = 0.8 * own // an itch
        case 3: c.see = rig.pos + ahead * (4 * S) + left * (4 * S * performing.side) + UP * (1.5 * S); c.set([.look: 1, .headUp: 0.4, .raise: 0.5], own)
        default: break
        } }
    }
}
