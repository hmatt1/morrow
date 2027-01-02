// What is played with others. Each of the two plays its own part. They keep time by the age of what they do, which is the same for both, and see each
// other in `Performance.other`.
import Foundation

extension Beast {
    /// How near it comes to somebody with its nose.
    func close(to o: Performance.Other) -> Double { rig.foremost + o.reach(toward: rig.pos) + 0.08 * rig.P.S }

    /// It has missed somebody. It runs, can't stop in time, and nudges them again and again, now from this side and now from that.
    mutating func meet(_ c: inout Cue) {
        guard let o = c.p.other else { hopAbout(&c); return }; let m = c.m, shy = m.wary * 0.6; c.see = o.head; c.smile = 1
        switch c.stage {
        case -1: c.go(1)
        case 0: face(o.at); let k = smooth(0.15, 0.4, c.s); c.set([.headUp: 0.9 * k, .tall: 0.6 * k, .raise: 1, .wag: k]); c.open = 0.3 * k; if c.s > 0.6 { c.go(1) }
        case 1: c.set([.headUp: 0.2, .raise: 0.7, .wag: 1, .droop: 0, .flatten: shy]); c.open = 0.45; if walk(to: o.at, before: close(to: o), speed: mix(1.1, 1.85, m.eager) * c.k) { c.go(2) }
        default: nudges(&c, o); if !o.player && gap(rig.pos, o.at) > close(to: o) * 1.5 { c.go(1) }
        }
    }
    /// Nudge, nudge, look up. Then over to the other side, with a hop.
    mutating func nudges(_ c: inout Cue, _ o: Performance.Other) {
        let S = c.S, m = c.m, u = c.round(3.3), s = performing.side, n = smooth(0.15, 0.28, u) * (1 - smooth(0.34, 0.55, u)) + smooth(0.75, 0.88, u) * (1 - smooth(0.94, 1.2, u)) + smooth(1.3, 1.42, u) * (1 - smooth(1.5, 1.75, u)); rig.stop(); let to = way(rig.pos, o.at), p = o.player ? rig.pos + to * rig.nosing * 1.1 + UP * (rig.P.long ? 1.6 * (rig.P.H + rig.P.headR) : 0.5 * S) : o.solid.min { length(V3($0.x, $0.y, $0.z) - front) - $0.w < length(V3($1.x, $1.y, $1.z) - front) - $1.w }.map { V3($0.x, $0.y, $0.z) } ?? o.at + UP * (o.large * 0.35)
        c.nose = n > 0.2 ? p : nil; c.thrust += to * (n * 0.26 * S); c.jab.x = -0.35 * n; c.jab.z = 0.3 * s * n; c.set([.headUp: 0.55 * (1 - n), .wag: 1, .raise: 0.7, .sway: 0.9 * m.eager * (1 - n), .tilt: 0.25 * s * (1 - n), .tall: 0.3 * (1 - n), .bend: 0.25 * s]); c.shut = 0.6 * n; c.open = 0.35 * (1 - n)
        if u > 2 { c.lean = left * (0.18 * S * s * smooth(2, 2.4, u)) }; if c.each(3.3, 2.1) && m.tired < 0.7 && !rig.P.legless { leap(0.3 * S * (1 - 0.85 * rig.P.heavy) * m.eager) }; if u > 3.3 - c.dt * 1.5 { performing.side *= -1 }
    }
    /// Somebody comes running, and it is for them.
    mutating func welcome(_ c: inout Cue) {
        guard let o = c.p.other else { marvel(&c); return }; face(o.at); let n = smooth(1.6, 1.1, gap(rig.pos, o.at) / close(to: o)), u = c.beat(0.9); c.see = o.head; c.set([.headUp: 0.5 - 0.5 * n * u, .raise: 0.8, .wag: 0.5 + 0.5 * n, .tilt: 0.25 * sin(c.s * 1.9), .crouch: o.small ? 0.5 * n : 0.1]); c.smile = 1; c.open = 0.2; if n > 0.5 { c.thrust += way(rig.pos, o.at) * (0.1 * c.S * u * n) - way(rig.pos, o.at) * (0.05 * c.S * n); c.shut = 0.4 * u }
    }

    /// One runs and the other is after it, and then the other way round. In between both lie low in front of each other and can't wait.
    mutating func romp(_ c: inout Cue) {
        guard let o = c.p.other else { hopAbout(&c); return }; let S = c.S, m = c.m, T = 8.0, n = Int(c.p.age / T), u = c.p.age - Double(n) * T, hunts = (n % 2 == 0) == c.p.itself, large = max(S, o.large); if c.stage <= 0 { performing.mark = o.player ? performing.home : (performing.home + o.at) / 2; c.go(1) }; c.see = o.head; c.smile = 1
        if c.ends { c.pant = 1; rig.stop(); face(o.at); c.set([.crouch: 0.6, .tuck: 0.4, .headUp: 0.2, .wag: 0.7, .raise: 0.4]); return }
        if u < 1.9 { // Will you?
            rig.stop(); face(o.at); let k = smooth(0.1, 0.45, u), w = c.beat(0.55); c.set([.pitch: rig.P.long ? 0 : 0.62 * k, .crouch: 0.3 * k, .reach: 0.4 * k, .headUp: 0.5 * k + 0.25 * w, .raise: 1, .wag: 1, .sway: 0.7 * k * w, .tilt: 0.3 * performing.side * w, .tall: rig.P.long ? 0.6 * k * w : 0]); c.open = 0.45; if !hunts && u > 1.5 && u - c.dt <= 1.5 && !rig.P.legless { leap(0.3 * S * (1 - 0.8 * rig.P.heavy)) }; return
        }
        c.open = 0.45; c.set([.raise: 0.5, .wag: 0.4, .headUp: hunts ? -0.1 : 0.15, .droop: 0])
        if hunts { // Until it has it. Then it pounces, and they are quits.
            if walk(to: o.at + way(rig.pos, o.at) * 0.01, before: close(to: o) * 1.05, speed: mix(1.1, 1.8, m.eager) * c.k) { c.set([.pitch: -0.3, .reach: 0.8, .spread: 0.6]); let k = c.beat(1.3); c.thrust += way(rig.pos, o.at) * (0.22 * S * k); c.jab.z = 0.3 * k; if c.each(1.5) && !rig.P.legless { leap(0.2 * S * (1 - 0.85 * rig.P.heavy)) } }
        } else { // Round in a bow, and it looks back.
            let a = atan2(rig.pos.x - performing.mark.x, rig.pos.z - performing.mark.z) + 0.95 * performing.side, r = large * 2.6, near = gap(rig.pos, o.at) < close(to: o) * 1.6; let to = performing.mark + V3(sin(a), 0, cos(a)) * r; if rig.goal == nil || c.each(0.5) { rig.go(to.x, to.z, speed: (near ? 1.8 : 1.15) * mix(0.8, 1.1, m.eager) * c.k, near: 0.3) }; if u > T - c.dt * 1.5 { performing.side *= -1 }; if u > T - 1 { c.set([.crouch: 0.4, .flatten: 0.5]); c.shut = 0.5 }
        }
    }

    /// Upset. It gets larger and larger, with everything on end, and draws back. Then its whole front shoots out, mouth wide open, and stops short of them. One sees it coming.
    mutating func snapAt(_ c: inout Cue) {
        guard let o = c.p.other else { marvel(&c); return }; let S = c.S, T = 3.3, u = c.round(T), to = way(rig.pos, o.at), lunge = smooth(1.9, 1.99, u) * (1 - smooth(2.2, 2.7, u)), wind = smooth(0.7, 1.6, u) * (1 - smooth(1.86, 1.94, u)), far = close(to: o) + 0.62 * S; c.brave = 0.95; c.smile = -1; c.worry = 0; c.see = o.head; c.shut = 0.35 * (1 - lunge) * (1 - wind)
        if c.ends { // Enough. It turns its back on them, still puffed up.
            turn(to: atan2(-to.x, -to.z)); c.see = nil; c.set([.raise: 0.5, .headUp: 0.5, .tall: 0.4, .droop: 0, .look: 0]); return }
        if gap(rig.pos, o.at) > far * 1.2 && u < 1.2 { _ = walk(to: o.at, before: far, speed: 0.7) } else { rig.stop(); face(o.at) }
        c.chest = 0.8 * wind; c.set([.tall: 0.5 + 0.9 * wind - 0.5 * lunge, .arch: rig.P.long ? 0 : 0.45 * (1 - lunge) * (1 - wind), .spread: 0.9, .raise: 1, .flatten: 0.5 * lunge, .headUp: 0.1 + 0.55 * wind - 0.15 * lunge, .pitch: rig.P.long ? 0 : -0.5 * wind + 0.3 * lunge, .reach: 0.5 * lunge, .crouch: 0.2 * lunge, .wag: 0, .droop: 0])
        c.thrust += to * (S * (0.62 * lunge - 0.22 * wind)) + UP * (0.08 * S * wind); c.jab.x = -0.35 * lunge + 0.1 * wind; c.open = max(0.15, 1.6 * smooth(1.68, 1.8, u) * (1 - smooth(2.14, 2.2, u)), 0.4 * wind); c.tremble = 1.1 * wind; if c.each(T, 2.09) { performing.happened.append(.snap) }
    }
    /// It wants no quarrel: smaller at every snap, and back, and in the end it goes, low, and looks round once more.
    mutating func giveWay(_ c: inout Cue) {
        guard let o = c.p.other else { curlUp(&c, awake: 1); return }; let S = c.S, u = c.round(3.3), hit = smooth(1.95, 2.03, u) * (1 - smooth(2.3, 3, u)), from = way(o.at, rig.pos), leaves = c.stage > 0 || (c.p.left.map { $0 < 5 } ?? false) || c.s > 13; c.brave = 0.5; c.worry = 1; c.smile = -0.9; c.tremble = 0.6; c.see = o.head; if leaves && c.stage < 1 { c.go(1) }
        if c.stage < 1 { face(o.at); if u > 1.97 && u < 2.3 { back(c.dt * S * 1.5) }; c.thrust += from * (0.24 * S * hit); let k = min(1, 0.4 + c.s * 0.05); c.lean = from * (0.14 * S * k); c.set([.crouch: 0.35 * k + 0.45 * hit, .flatten: 1, .headUp: -0.3 - 0.3 * hit, .droop: 0.6, .raise: 0, .wrap: 0.3, .tilt: 0.2 * performing.side, .spread: -0.4]); c.jab.y = 0.5 * performing.side * hit; c.shut = 0.9 * hit; return }
        let halt = c.s > 2.2 && c.s < 3.4; c.set([.crouch: 0.4, .flatten: 1, .headUp: -0.5, .droop: 0.9, .raise: 0, .look: halt ? 1 : 0]); if halt { rig.stop() } else { _ = walk(onto: performing.home + from * (3.2 * S), facing: nil, speed: 0.85) }
    }

    /// It lies down beside somebody, leans on them, and after a while lays its head on them. Round an egg or somebody small it lies like a wall. Who promise each
    /// other something stand forehead to forehead first, quite still, and breathe together.
    mutating func besides(_ c: inout Cue, promise: Bool) {
        guard let o = c.p.other else { curlUp(&c, awake: 0.3); return }; let S = c.S, m = c.m, to = way(rig.pos, o.at), mine = o.small && o.large < grown.size * 0.9, k = c.stage == 2 ? smooth(0, 1.6, c.s) : 0, vows = promise && !o.player && !mine; c.smile = 0.8; c.see = o.head
        switch c.stage {
        case -1: c.go(gap(rig.pos, o.at) < close(to: o) * 1.2 ? 2 : 1)
        case 0: if !c.p.itself { c.set([.headUp: 0.35, .tilt: 0.2, .raise: 0.5, .wag: 0.4]); if vows { face(o.at); if gap(rig.pos, o.at) < close(to: o) * 1.12 || c.s > 9 { c.go(10) } } else if gap(rig.pos, o.at) < rig.wide + o.wide + 0.9 * S || c.s > 9 { rig.stop(); c.go(2) }; return }
            c.set([.headUp: 0.3, .raise: 0.5, .wag: 0.5, .flatten: 0.4 * m.wary]); if c.s > 0.8 { c.go(vows ? 9 : 1) }
        case 9: c.set([.headUp: 0.1, .raise: 0.3]); if walk(to: o.at, before: close(to: o), speed: 0.6 * c.k) || performing.touches || c.s > 10 { rig.stop(); c.go(10) }
        case 10: // Forehead to forehead. Who is larger comes down to the other, who reaches up.
            rig.stop(); let n = smooth(0, 1, c.s) * (1 - smooth(5, 5.8, c.s)), breath = sin(c.p.age * 1.25); if !rig.P.long { face(o.at) }; c.nose = V3(o.head.x, (rig.head.y + o.head.y) / 2, o.head.z); c.thrust += to * (0.4 * S * n); c.jab.x = 0.3 * n; c.set([.raise: 0, .flatten: 0.3 * n, .wag: 0, .droop: 0.3, .look: 1 - n, .tall: 0.1 * breath * n]); c.shut = n; c.smile = 1; c.deep = 0.6 * n; if c.s > 6 { c.go(c.p.itself ? 1 : 11) }
        case 11: rig.stop(); c.set([.headUp: 0.1, .crouch: 0.3 * smooth(0, 2, c.s)]); if c.s > 2 { c.go(2) }
        case 1: c.set([.headUp: 0, .raise: 0.3, .flatten: 0.4 * m.wary, .crouch: 0.2 * m.wary]); let there = o.player || mine ? walk(to: o.at, before: mine ? rig.P.R * 1.3 + o.wide * 1.3 + 0.15 * S + rig.foremost * 0.35 : close(to: o) * 0.9, speed: mix(0.6, 0.95, m.eager) * c.k) : walk(onto: beside(o), facing: o.heading, speed: mix(0.6, 0.95, m.eager) * c.k); if there || c.s > 12 || (mine && performing.touches) { rig.stop(); c.go(2) }
        default:
            let u = c.round(11), up = smooth(7, 7.6, u) * (1 - smooth(9.4, 10, u)), deep = smooth(5, 15, c.s), side = dot(to, left), breath = sin(c.p.age * (promise ? 1.25 : 1.5))
            if mine { // Round them, so that they lie in the hollow of it, its head beside them. Now and then it licks them.
                let s = rig.side, lick = smooth(3, 3.3, u) * (1 - smooth(5.5, 5.8, u)); if rig.P.long { c.coilAt = o.at; c.coilWide = max(rig.P.R * 2.2, o.wide + rig.P.R * 1.6) } else if c.s < 4 { if c.s < c.dt * 1.5 { performing.mark.y = atan2(-s * to.z, s * to.x) }; turn(to: performing.mark.y) }
                c.nose = lick > 0.3 ? o.at + UP * (o.large * 0.6) : nil; c.jab.x = -0.28 * lick * c.beat(1.5); c.open = 0.25 * lick * c.beat(1.5); c.set([.crouch: 0.9 * k, .tuck: 0.9 * k, .curl: (rig.P.long ? 0.6 : rig.P.one ? 0.1 : 0.42) * k, .bend: rig.P.one ? 0.35 * s * k : 0, .lie: rig.P.one || rig.P.long ? 0 : 0.5 * k, .wrap: 0.3 * k, .raise: 0.2, .droop: 0.25, .wag: 0.2, .look: 0.5 + 0.5 * up, .headUp: 0.35 * up, .flatten: 0]); c.shut = mix(0.45, 0.1, up); c.see = up > 0.5 ? c.p.spot ?? o.head : o.head; return
            }
            // Beside whoever plays it lies so that one sees that it lies.
            if o.player && !rig.P.long && c.s < 4 { if c.s < c.dt * 1.5 { performing.mark.y = atan2(to.x, to.z) + 1.05 * performing.side }; turn(to: performing.mark.y) }
            c.lean = to * (S * 0.24 * k); c.set([.crouch: 0.95 * k, .tuck: 0.95 * k, .roll: rig.P.long ? 0 : 0.14 * side * k, .bend: (rig.P.long ? 0.6 : 0.25) * side * k, .headUp: mix(promise ? 0.1 : -0.25, 0.4, up) * k, .lie: rig.P.one || rig.P.long ? 0 : 0.6 * k, .tilt: (promise ? -0.4 : -0.3) * side * k, .wrap: 0.35 * k * deep, .droop: 0.35, .wag: 0.2 * (1 - deep), .raise: 0.1, .flatten: 0.15 * k, .look: promise ? 0.55 + 0.45 * up : up]); c.jab.z = 0.06 * breath; c.add(.tall, 0.12 * breath); c.shut = mix(mix(0.35, promise ? 0.7 : 0.95, deep), 0.1, up); c.deep = 0.5 * deep; c.smile = 1
            if promise { c.jab.x = 0.12 * smooth(3, 3.4, u) * (1 - smooth(3.6, 4.2, u)) }; if o.player && gap(rig.pos, o.at) > close(to: o) * 2 { c.go(1) }; if c.ends { c.set([.headUp: 0.45, .look: 1]); c.shut = 0.1 }
        }
    }
    /// The place beside somebody, on the side where it is.
    private func beside(_ o: Performance.Other) -> V3 { let x = V3(cos(o.heading), 0, -sin(o.heading)), s = dot(rig.pos - o.at, x) < 0 ? -1.0 : 1; return o.at + x * (s * (o.wide + rig.P.R * 1.15 + 0.04 * rig.P.S)) + V3(sin(o.heading), 0, cos(o.heading)) * (o.ahead - rig.nosing) * (o.large > 1.6 * grown.size ? 0.8 : 0.5) }

    /// Nobody is angry. It looks at them for a while, gets up, goes, stops, and looks back once.
    mutating func part(_ c: inout Cue) {
        guard let o = c.p.other else { wanderOff(&c); return }; let S = c.S, from = way(o.at, performing.home); c.brave = 0.8; c.smile = -0.2; c.see = o.head
        switch c.stage {
        case -1, 0: face(o.at); c.set([.headUp: 0.15, .crouch: 0.35, .tuck: 0.3, .droop: 0.5, .raise: 0.1, .tilt: 0.15 * sin(c.s * 0.6), .wag: 0]); if c.s > (c.p.itself ? 4.5 : 6.5) { c.go(1) }
        case 1: c.nose = c.s < 1.4 ? o.head : nil; c.set([.headUp: -0.1, .droop: 0.5]); c.shut = 0.7 * c.pulse(0.3, 0.6, 1, 1.4); if c.s > 1.8 { c.go(2) }
        case 2, 4: c.see = nil; c.set([.look: 0, .headUp: -0.35, .droop: 0.7, .raise: 0]); if walk(onto: performing.home + from * (S * (c.stage == 2 ? 2.2 : 5)), speed: 0.55 * c.k) { c.go(c.stage + 1) }
        case 3: c.set([.headUp: 0.45, .droop: 0.5, .raise: 0.3]); if c.s > 2.2 { c.go(4) }
        default: c.see = nil; c.set([.crouch: 0.5, .headUp: 0, .droop: 0.6, .look: 0]); if c.at(0.8) { performing.happened.append(.sigh) }
        }
    }

    /// Side by side, low, ready. Then there and back as fast as it can. Who has won is beside itself, and who hasn't is out of breath.
    mutating func race(_ c: inout Cue) {
        // Both start from the middle between them, each in its own lane.
        let S = c.S, m = c.m; if performing.total < c.dt * 1.5 { let was = performing.home; if let o = c.p.other, !o.player { performing.home = (was + o.at) / 2 }; let side = c.p.other.map { o -> V3 in if o.player { return way(was, o.at) }; let d = way(was, o.at); return c.p.itself ? V3(-d.z, 0, d.x) : V3(d.z, 0, -d.x) } ?? ahead; performing.mark = c.p.spot ?? performing.home + side * (7 * S); let f = way(performing.home, performing.mark), a = c.p.other.map { dot(was - $0.at, V3(f.z, 0, -f.x)) } ?? 0; performing.side = abs(a) > 0.1 * S ? sign(a) : c.p.itself ? 1 : -1 }
        let home = performing.home
        let end = performing.mark, f = way(home, end), x = V3(f.z, 0, -f.x) * (c.p.other.map { $0.player ? 0 : performing.side * (max(rig.wide, rig.P.R * 1.3) + 0.35 * S + 0.3 * $0.wide) } ?? 0), won = c.p.won.map { $0 ? 1.0 : 0 } ?? 0.5, L = gap(home, end), left = c.p.left ?? max(3, 2 * L / rig.pace - performing.total)
        /// So fast that it is back when the time is up. Who wins is a little ahead at the end.
        func pace(_ rest: Double) -> Double { let t = max(0.6, left - 3 - (1 - won) * 1); return clamp(rest / t / rig.pace, 0.7, 1.95) }
        c.smile = 0.7
        switch c.stage {
        case -1: c.go(2)
        case 0: if walk(onto: home + x, facing: atan2(f.x, f.z), speed: 0.8) || c.s > 2.5 { c.go(1) }; c.set([.headUp: 0.3, .raise: 0.6]); c.see = end
        case 1: turn(to: atan2(f.x, f.z)); let k = smooth(0, 0.5, c.s); c.see = c.s < 1 ? c.p.other?.head ?? end : end; c.set([.crouch: 0.35 * k, .pitch: 0.3 * k, .reach: 0.35 * k, .headUp: 0.25, .raise: 0.7, .sway: 0.7 * k * m.eager, .flatten: 0.2]); if performing.total > 2.8 { c.go(2) }
        case 2: c.see = end; c.set([.headUp: -0.15, .flatten: 0.55, .raise: 0, .droop: 0, .reach: 0.15]); c.open = 0.35; if walk(onto: end + x, speed: pace(gap(rig.pos, end) + L), near: 0.4 * S) { c.go(3) }
        case 3: c.see = home; c.set([.headUp: -0.15, .flatten: 0.55, .raise: 0, .droop: 0, .reach: 0.15]); c.open = 0.45; if walk(onto: home + x - f * (0.5 * S * (won - 0.5)), speed: pace(gap(rig.pos, home)) * mix(0.95, 1.05, won), near: 0.3) { c.go(4) }
        default: face(c.p.other?.at ?? home - f); c.see = c.p.other?.head; c.pant = 1 - 0.6 * smooth(3, 8, c.s)
            if won > 0.6 { c.set([.tall: 0.8, .headUp: 0.8, .raise: 1, .wag: 1, .sway: 0.6]); c.smile = 1; if c.each(1.15, 0.3) && c.s < 5 { leap((rig.P.legless ? 0.08 : 0.42) * S * (1 - 0.85 * rig.P.heavy)) } } else { let k = smooth(0.2, 1, c.s); c.set([.crouch: 0.75 * k, .tuck: 0.5 * k, .headUp: -0.15, .droop: 0.5, .flatten: 0.2, .wag: 0.25]); c.smile = won < 0.4 ? 0 : 0.7 }
        }
    }

    /// Look at me! Head first, over, and up again. Who is new at it falls on its side halfway and has to sit for a moment.
    mutating func tumbling(_ c: inout Cue) {
        let S = c.S, m = c.m, o = c.p.other, time = mix(0.62, 1.25, rig.P.heavy) * mix(1.25, 1, m.skill) * (rig.P.long ? 1.25 : clamp(((rig.P.len.reduce(0, +) + 2 * rig.P.headR) / (1.7 * S)).squareRoot(), 1, 1.7)), fails = m.skill < 0.35 && performing.tries % 2 == 0; c.smile = 1; c.see = o?.head
        switch c.stage {
        case -1, 0: // Do you see?
            if let o { let a = atan2(o.at.x - rig.pos.x, o.at.z - rig.pos.z) + 1.5 * performing.side; turn(to: a) }; let k = smooth(0, 0.3, c.s); c.set([.headUp: 0.8 * k, .tall: 0.5 * k, .raise: 1, .wag: 0.9]); c.open = 0.3; if c.s > 1 { c.go(1) }
        case 1: let k = smooth(0, 0.35, c.s); c.see = rig.pos + ahead * S; c.down = k > 0.5 && !rig.P.long ? rig.pos + ahead * rig.nosing : nil; c.set([.crouch: 0.5 * k, .pitch: 0.5 * k, .headUp: -0.5 * k, .curl: rig.P.long ? 0 : 0.25 * k, .sway: 0.5 * k]); if c.s > 0.75 / c.k { c.go(fails ? 4 : 2) }
        case 2: if c.at(0.01) { tumble(in: time); if !rig.P.legless { leap(0.2 * S * m.skill * (1 - rig.P.heavy)) } }; let u = c.s / time; /* somebody in its way: then it rolls on the spot */ let free = o.map { w in w.player || dot(way(rig.pos, w.at), ahead) < 0.25 || gap(rig.pos, w.at) > rig.P.len.reduce(0, +) + w.reach(toward: rig.pos) } ?? true; if u < 1 { rig.slide(c.dt * S * (rig.P.long ? rig.P.len.reduce(0, +) / S : 1.5) / time * (free ? rig.P.long ? 1.05 : 1 : 0.1)) }; c.set([.tuck: 1, .curl: rig.P.long ? 0 : 0.55, .crouch: 0.35, .flatten: 0.7, .headUp: -0.7, .look: 0], 1 - smooth(0.75, 1, u)); c.shut = u < 0.9 ? 0.8 : 0; if u > 1.02 { performing.happened.append(.thump); performing.knees = 0.5; performing.tries += 1; c.go(m.skill > 0.7 && performing.tries % 3 != 0 && !c.ends ? 2 : 3) }
        case 3: // There!
            if let o, c.s > 0.3 { face(o.at) }; let k = smooth(0.1, 0.4, c.s); c.set([.tall: k, .headUp: 0.9 * k, .raise: 1, .spread: 0.8 * k, .wag: 1]); c.open = 0.45; if c.s > 1.9 && !c.ends { c.go(0) }
        case 4: // Halfway over, and then sideways.
            let u = c.pulse(0, 0.35, 0.55, 0.8), f = smooth(0.4, 0.75, c.s) * (1 - smooth(1.9, 2.6, c.s)); rig.fellSide = performing.side; c.stand = 1.5 * u; c.set([.pitch: 0.3 * u, .headUp: -0.7 * u, .tuck: 0.5 * u, .fell: rig.P.long ? 0 : 0.95 * f, .over: rig.P.long ? 0.8 * f : 0, .crouch: max(0.4 * u, f), .splay: 0, .look: 1 - f]); c.thrust += ahead * (0.18 * S * u); if c.at(0.72) { performing.happened.append(.thump) }; c.open = 0.3; c.shut = 0.6 * u; if c.s > 2.8 { performing.tries += 1; c.go(5) }
        default: let k = 1 - smooth(1.2, 2.4, c.s); c.set([.crouch: 0.45, .tuck: 0.4, .roll: 0.25 * sin(c.s * 4) * k, .headUp: 0.1, .wag: 0.4]); c.jab.z = 0.4 * sin(c.s * 4 + 1) * k; c.jab.y = 0.25 * cos(c.s * 4) * k; c.shut = 0.4 * k; if c.s > 2.6 && !c.ends { c.go(0) }
        }
    }
    /// One of them goes over, and then the other. Whoever plays isn't asked to.
    mutating func tumblesToo(_ c: inout Cue) -> Bool { guard let o = c.p.other, !o.player, c.p.age > 2.6, c.m.tired < 0.8 else { return false }; if !performing.comes { performing.comes = true; c.go(0); return false }; return true }
    /// Somebody shows it something. It sits, follows that with its head, and can hardly sit still.
    mutating func watchTrick(_ c: inout Cue) {
        let u = c.round(5); if let o = c.p.other { if gap(rig.pos, o.at) < 40 { face(o.at) }; c.see = o.head; if !o.player && gap(rig.pos, o.at) < close(to: o) * 1.25 { back(c.dt * c.S * 1.1) } }; let joy = smooth(3.2, 3.5, u) * (1 - smooth(4.5, 4.9, u)); c.set([.crouch: 0.45 * (1 - joy), .tuck: 0.4 * (1 - joy), .headUp: 0.45 + 0.3 * joy, .tilt: 0.34 * (u < 2.5 ? 1 : -1) * performing.side * (1 - joy), .raise: 0.7 + 0.3 * joy, .wag: 0.4 + 0.6 * joy, .tall: 0.5 * joy, .sway: 0.6 * joy]); c.smile = 0.6 + 0.4 * joy; c.open = 0.15 + 0.35 * joy; c.shut = 0; if c.each(5, 3.4) && c.m.tired < 0.7 && !rig.P.legless { leap(0.25 * c.S * (1 - 0.85 * rig.P.heavy) * c.m.eager) }
    }
}
