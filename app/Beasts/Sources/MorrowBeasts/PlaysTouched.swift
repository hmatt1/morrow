// What it does about a finger and about somebody who walks on: it leans in or shies away, goes to see what that was, starts, goes along, and comes along all the way.
// What one is to see of each is said in simulation/CHANGES.md, entry 19. To lean in and to shrink back the body can do already in the very moment of a tap (Answers.swift);
// here life has said which of the two it is, and that one counts.
import Foundation

extension Beast {
    /// Life has an answer of its own to a tap. From then on the body doesn't go on with the one it had begun.
    static let toATap: Set<String> = ["Action_LeanIn", "Action_ShyAway"]
    /// Where the finger was: what was tapped last, and when nobody has, before its face.
    private func tappedAt(_ c: Cue) -> (spot: Touched, part: Int?, at: V3) {
        let h = performing.hands; if h.s < 8 { return (h.spot, h.part.flatMap { rig.hanging.indices.contains($0) ? $0 : nil }, h.at) }
        let at = c.p.hand ?? somewhere(.cheek) ?? front, (w, i) = spot(at: at); return (w, i, at)
    }

    /// The spot that was tapped comes toward the finger and stays there, and its eyes go half shut.
    mutating func leanIn(_ c: inout Cue) {
        let S = c.S, m = c.m, (spot, part, at) = tappedAt(c), long = c.p.left.map { $0 + c.p.age } ?? 9, k = smooth(0.02, 0.4, c.s) * (1 - smooth(long - 0.6, long - 0.05, c.p.age)), to = way(rig.mid, at), side = dot(at - rig.mid, left) < 0 ? -1.0 : 1, slow = sin(c.s * 2.1), long1 = rig.P.long
        rig.stop(); c.brave = 0.7; c.see = c.s < 0.25 ? at : nil; c.shut = (0.76 + 0.06 * slow) * k; c.smile = 0.95 * k; c.deep = 0.5 * k; c.lean = to * (0.17 * S * k); c.set([.flatten: 0, .droop: 0.2 * k, .wag: 0.55 * m.trusting * k, .raise: 0.2 * k, .look: 1 - 0.6 * k])
        switch spot {
        case .nose: c.thrust += ahead * (0.12 * S * k); c.jab.x = 0.06 * slow * k; c.set([.headUp: 0.25 * k, .reach: 0.3 * k])
        case .cheek: c.set([.tilt: 0.42 * side * k, .headUp: 0.15 * k]); c.jab.y = (0.26 * side + 0.06 * slow) * k; c.jab.z = 0.1 * slow * k
        case .crown: c.set([.headUp: 0.65 * k, .tall: 0.5 * k]); c.jab.x = (0.12 + 0.05 * slow) * k
        case .ear: c.set([.tilt: 0.48 * side * k, .headUp: 0.2 * k]); c.jab.y = 0.12 * side * k; if let i = part { let q = rig.hanging[i].pts; c.flick = Flick(part: i, way: reached(at, from: q[q.count / 2], else: left * side + UP), much: 0.35 * k) }
        // All of its back comes up under the finger, and its tail with it.
        case .back, .hard: c.thrust += UP * (0.07 * S * k); c.set([.arch: long1 ? 0 : 0.45 * k, .tall: 0.45 * k, .raise: 0.65 * k, .headUp: 0.1 * k, .bend: 0.18 * side * k])
        case .belly: c.set([.roll: (rig.P.one ? 0.15 : 0.4) * side * k, .headUp: -0.1 * k, .reach: 0.35 * k, .crouch: 0.2 * k])
        case .tail: c.set([.bend: 0.3 * side * k, .raise: 0.8 * k]); if let i = part { let q = rig.hanging[i].pts; c.flick = Flick(part: i, way: reached(at, from: q[q.count / 2], else: UP), much: 0.4 * k) }; if !long1 { c.thrust -= ahead * (0.08 * S * k) }
        case .foot: if spareFoot { let s = side, p = paw(s); c.paws = [.init(side: s, at: p + UP * (S * (0.2 + 0.025 * slow)) + ahead * (0.1 * S), much: k)] }; c.set([.tilt: 0.2 * side * k, .nod: 0.15 * k])
        }
        // It would like more of that: a small push, and a second one.
        let n = c.pulse(1.1, 1.25, 1.35, 1.65) + c.pulse(1.9, 2.05, 2.15, 2.45); c.lean += to * (0.05 * S * n * k)
    }
    /// The way from there to the finger, if there is any.
    private func reached(_ p: V3, from: V3, else way: V3) -> V3 { let d = p - from, l = length(d); return l < 0.02 * rig.P.S ? normalize(way) : d / l }

    /// That spot goes back from the finger, the rest of it after that, half a step. One glance at the hand, and then away.
    mutating func shyAway(_ c: inout Cue) {
        let S = c.S, (spot, part, at) = tappedAt(c), from = way(at, rig.mid), w = max(0.35, c.m.wary), side = dot(at - rig.mid, left) < 0 ? -1.0 : 1, first = smooth(0, 0.12, c.s), rest = smooth(0.12, 0.5, c.s), glance = c.pulse(0.3, 0.42, 0.95, 1.15), gone = smooth(0.95, 1.3, c.s)
        rig.stop(); c.brave = 0.35; c.worry = 0.75 * (1 - 0.5 * gone); c.smile = -0.45; c.shut = 0.5 * c.pulse(0, 0.06, 0.16, 0.3); c.see = glance > 0.3 ? at : gone > 0.3 ? rig.pos + from * (4 * S) + UP * (0.5 * S) : nil
        // First the spot, and then all of it. Somebody long only draws that side in.
        c.lean = from * (S * (0.07 * first + 0.1 * rest)); c.thrust += from * (0.09 * S * first * (1 - 0.4 * rest)); if !rig.P.long, c.s > 0.14, c.s < 0.56 { rig.shift(from * (0.42 * S / 0.42 * c.dt * (1 - 0.4 * rig.P.heavy))) }
        c.set([.crouch: (0.1 + 0.18 * w) * rest, .flatten: 0.9 * first, .raise: 0, .wag: 0, .headUp: -0.15 * rest + 0.2 * glance, .look: max(glance, gone), .tuck: 0.2 * rest, .droop: 0.35 * rest])
        switch spot {
        case .nose: c.jab.x = 0.3 * first * (1 - 0.6 * rest); c.thrust -= ahead * (0.07 * S * first)
        case .cheek, .crown: c.set([.tilt: -0.3 * side * first]); c.jab.y = -0.22 * side * first
        case .ear: c.set([.tilt: -0.3 * side * first]); if let i = part { c.flick = Flick(part: i, way: normalize(from * 0.6 - ahead * 0.6 - UP * 0.5), much: 0.7 * first) }
        case .back, .hard: c.add(.arch, rig.P.long ? 0 : -0.25 * first); c.add(.crouch, 0.12 * first)
        case .belly: c.set([.arch: rig.P.long ? 0 : 0.4 * first])
        case .tail: c.add(.bend, -0.3 * side * first); if let i = part { c.flick = Flick(part: i, way: normalize(from + UP * 0.15), much: 0.45 * first) }
        case .foot: if spareFoot { c.paws = [.init(side: side, at: paw(side) + UP * (0.16 * S) - ahead * (0.06 * S), much: first * (1 - smooth(0.7, 1.1, c.s)))] }
        }
    }

    /// Something out there has answered a finger. It trots to where that was, stops a body length before it, its neck long, sniffs, and looks up to where it went.
    mutating func goAndSee(_ c: inout Cue) {
        let S = c.S, m = c.m, at = c.p.spot ?? performing.home + ahead * (3 * S), before = rig.nosing + S * (0.85 + 0.3 * m.wary); c.brave = 0.75; c.smile = 0.4
        switch c.stage {
        case -1: c.go(2)
        case 0: let k = smooth(0.02, 0.18, c.s); rig.stop(); c.see = at; c.set([.headUp: 0.7 * k, .tall: 0.35 * k, .raise: k, .tilt: 0.25 * performing.side * smooth(0.2, 0.4, c.s), .flatten: 0]); if c.s > 0.45 + 0.5 * m.wary { c.go(gap(rig.pos, at) < before ? 2 : 1) }
        case 1: c.see = at; c.set([.headUp: 0.15, .raise: 0.8, .wag: 0.35 * (1 - m.wary), .crouch: 0.2 * m.wary]); if walk(to: at, before: before, speed: mix(0.9, 1.45, m.eager) * (1 - 0.3 * m.wary) * c.k) || c.s > 9 { rig.stop(); c.go(2) }
        default: // First long and low toward it, and then up after it.
            rig.stop(); face(at); let long = smooth(0.05, 0.5, c.s) * (1 - smooth(1.9, 2.3, c.s)), up = smooth(2.1, 2.5, c.s) * (1 - smooth(4.3, 4.9, c.s)), sniff = long * (0.5 + 0.5 * sin(c.s * 24)), high = at + UP * (S * 2.6) + way(rig.pos, at) * (1.6 * S); c.see = up > 0.3 ? high : at
            c.set([.reach: 0.5 * long, .headUp: 0.9 * up + 0.04 * long, .tall: 0.45 * up + (rig.P.one ? 0.2 * long : 0), .crouch: 0.06 * long, .pitch: 0, .raise: 0.5 + 0.4 * up, .tilt: 0.3 * performing.side * up, .look: 1]); c.lean = way(rig.pos, at) * (0.13 * S * long); c.thrust += way(rig.pos, at) * (0.07 * S * long); c.jab.x = 0.06 * sniff; c.open = 0.1 * up
        }
    }

    /// All of it jerks up at once, a hand high, ears and tail up, eyes wide; then it stands quite still and looks there.
    mutating func startle(_ c: inout Cue) {
        let S = c.S, heavy = rig.P.heavy, at = c.p.spot ?? c.p.other?.head ?? front + ahead * (2 * S), jerk = smooth(0, 0.06, c.s) * (1 - smooth(0.25, 0.7, c.s)), still = smooth(0.35, 0.75, c.s); rig.stop(); c.brave = 0.3; c.see = at; c.shut = 0; c.smile = -0.2; c.worry = 0.5 * jerk
        if c.stage == 0 { leap(rig.P.legless ? 0.04 * S : min(0.14, 0.2 * S) * mix(1, 0.3, heavy)); c.go(1) }
        c.thrust += UP * (0.06 * S * jerk); c.jab.x -= 0.18 * jerk; c.tremble = 0.5 * jerk; c.puffed = 0.7 * max(jerk, 0.5 * (1 - smooth(0.7, 2, c.s)))
        c.set([.headUp: 0.95 * jerk + 0.5 * still, .tall: 0.9 * jerk + 0.35 * still, .raise: max(jerk, 0.9 * still), .flatten: 0, .spread: 0.6 * jerk, .arch: rig.P.long ? 0 : 0.35 * jerk, .crouch: 0.12 * still, .wag: 0, .sway: 0, .droop: 0, .look: 1]); c.open = 0.16 * jerk
    }

    /// Where it goes beside somebody who walks on: a step behind them, and to one side.
    private func beside(_ o: Performance.Other, _ c: Cue) -> V3 { let w = way(performing.home, o.at), r = V3(w.z, 0, -w.x) * performing.side; return o.at - w * (rig.nosing * 0.55 + 0.35 * c.S) + r * (rig.P.R + 0.45 * c.S) }
    /// Trotting, its head turned to them. True once it is there.
    private mutating func trots(_ c: inout Cue, _ o: Performance.Other) -> Bool {
        let m = c.m, step = abs(sin(c.s * 2 * .pi * mix(2.1, 1.3, rig.P.heavy))), on = smooth(0, 0.3, c.s); c.see = o.head; c.smile = 0.7 * (1 - m.wary); c.open = 0.22 * (1 - m.wary)
        c.set([.headUp: 0.35 - 0.25 * m.wary, .look: 1, .raise: 0.75 * (1 - 0.7 * m.wary), .wag: 0.6 * (1 - m.wary), .bend: -0.16 * performing.side * on, .tilt: 0.14 * performing.side * on, .droop: 0, .flatten: 0.4 * m.wary]); if !rig.P.long, !rig.P.legless { c.thrust += UP * (0.035 * c.S * step * (1 - 0.6 * rig.P.heavy)) }
        return walk(to: beside(o, c), before: 0.05 * c.S, speed: mix(0.95, 1.6, m.eager) * c.k * (c.ends ? 1.25 : 1)) || gap(rig.pos, beside(o, c)) < max(0.3 * c.S, rig.wide * 0.6)
    }

    /// Somebody walks on, and it goes along. At their place it stops, and looks up at them once.
    mutating func goAlong(_ c: inout Cue) {
        guard let o = c.p.other else { come(&c); return }; let m = c.m; c.brave = 0.75
        switch c.stage {
        case -1: c.go(2)
        case 0: let k = smooth(0, 0.2, c.s); c.see = o.head; c.set([.headUp: 0.7 * k, .raise: 0.9 * k, .tall: 0.3 * k]); if c.s > 0.3 + 0.4 * m.wary { c.go(1) }
        case 1: if trots(&c, o) || c.s > 14 { rig.stop(); performing.mark = o.at; c.go(2) }
        default: let up = c.pulse(0.25, 0.6, 2, 2.6), rest = smooth(2.2, 3, c.s); rig.stop(); c.see = rest < 0.5 ? o.head : rig.pos + ahead * (5 * c.S) + UP * (0.8 * c.S); c.set([.headUp: 0.35 + 0.5 * up - 0.15 * rest, .tall: 0.35 * up, .raise: 0.7, .wag: 0.7 * up * (1 - m.wary), .tilt: 0.28 * performing.side * up, .crouch: 0.15 * rest, .look: 1]); c.smile = 0.9 * up + 0.3; c.shut = 0.15 * up
        }
    }

    /// All the way to another country. It gets up, shakes itself once and walks off at their side. There it stands close to them, low, its ears up and turning, and smells at the ground to the left and to the right.
    mutating func comeAlong(_ c: inout Cue) {
        guard let o = c.p.other else { come(&c); return }; let S = c.S, m = c.m; c.brave = 0.6
        switch c.stage {
        case -1: c.go(2)
        case 0: let k = c.pulse(0.45, 0.6, 1, 1.2), up = smooth(0, 0.35, c.s); rig.stop(); c.see = o.head; c.set([.headUp: 0.5 * up, .tall: 0.3 * up, .raise: 0.7 * up, .sway: 2.1 * k, .spread: 0.3 * k, .crouch: 0.1 * k]); c.jab.y = 0.3 * sin(c.s * 25) * k; c.shut = 0.8 * k; if c.s > 1.25 { c.go(gap(rig.pos, beside(o, c)) < 1.2 * S ? 2 : 1) }
        case 1: if trots(&c, o) || c.s > 16 { rig.stop(); c.go(2) }
        default:
            let T = 7.0, u = c.round(T), l = smooth(0.7, 1.05, u) * (1 - smooth(2, 2.35, u)), r = smooth(2.7, 3.05, u) * (1 - smooth(4, 4.35, u)), down = max(l, r), side = l > r ? 1.0 : -1, looks = smooth(4.7, 5, u) * (1 - smooth(6.4, 6.8, u)), ground = rig.pos + ahead * (rig.nosing * 1.02) + left * (side * 0.3 * S * (1 - 0.6 * rig.P.heavy)), turns = sin(c.s * 2.6), calm = smooth(6, 20, performing.total)
            // Come there, it turns to them, and again whenever it looks up at them: a neck alone doesn't go that far round.
            rig.stop(); if c.s < mix(2, 4, rig.P.heavy) && down < 0.1 || looks > 0.1 { face(o.at) }; c.see = down > 0.2 ? ground : looks > 0.4 || c.s < 0.7 ? o.head : rig.pos + ahead * (5 * S) + left * (4 * S * turns) + UP * S; c.down = down > 0.35 && !rig.P.long ? V3(ground.x, c.ground.y(ground.x, ground.z) + 0.34 * S, ground.z) : nil
            c.set([.crouch: mix(0.36, 0.12, calm) * (1 - 0.8 * down) * (1 - 0.6 * rig.P.heavy), .headUp: 0.3 * (1 - down) + 0.3 * looks, .raise: 0.9, .flatten: 0, .tuck: 0.2 * (1 - calm), .wag: 0.3 * looks * m.trusting, .bend: 0.22 * side * down * (1 - 0.8 * rig.P.heavy), .tilt: 0.22 * turns * (1 - down), .look: 1]); c.jab.x = 0.07 * sin(c.s * 25) * down; c.tremble = 0.35 * (1 - calm) * max(0.2, m.wary); c.worry = 0.3 * (1 - calm)
            // Close: it leans to where they are.
            c.lean = way(rig.pos, o.at) * (0.08 * S)
        }
    }
}
