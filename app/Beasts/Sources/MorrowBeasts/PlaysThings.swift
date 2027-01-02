// What is played with things. The blanket has its own page, in Plays.swift.
import Foundation

/// The way from here to there, over the ground. Ahead, if there is none.
func way(_ a: V3, _ b: V3) -> V3 { let d = V3(b.x - a.x, 0, b.z - a.z), l = length(d); return l < 1e-6 ? AHEAD : d / l }
func gap(_ a: V3, _ b: V3) -> Double { hypot(a.x - b.x, a.z - b.z) }

extension Beast {
    /// Somebody brings it something. It watches that come, sniffs at it, and is glad.
    mutating func receive(_ c: inout Cue, _ st: inout [Stuff]) {
        guard let o = c.p.other else { marvel(&c); return }; face(o.at); let near = smooth(3.5, 1.6, gap(rig.pos, o.at) / (c.S + o.large)); c.see = o.head; c.set([.headUp: 0.45, .raise: 0.5, .tilt: 0.22 * sin(c.s * 1.3), .crouch: 0.3 * near, .tuck: 0.4 * near, .wag: 0.5 * near]); c.smile = 0.4 + 0.4 * near
    }

    /// It goes there, smells it, bites, chews with its head up, and one sees every bite go down. Crumbs it picks up one by one.
    mutating func eat(_ c: inout Cue, _ st: inout [Stuff]) {
        guard let i = thing(c, st) else { graze(&c); return }; let food = st[i].at, o = st[i], m = c.m, few = o.kind == .crumbs, soft = !hasMouth
        switch c.stage {
        case -1: c.go(1)
        case 0: c.see = food; c.set([.headUp: 0.3, .raise: 0.7 * m.eager, .tilt: 0.2 * performing.side]); c.jab.x = -0.12 * c.beat(3.2); if c.s > 0.9 / c.k { c.go(1) }
        case 1: c.see = food; c.set([.headUp: -0.1, .raise: 0.4 * m.eager, .wag: 0.5 * m.eager]); if walk(to: food, before: rig.nosing * 0.96, speed: mix(0.6, 1.5, m.eager) * c.k) { c.go(2) }
        case 2: // It smells it first. Who is wary does so for longer.
            c.down = food + UP * (o.size * 0.5); c.see = food; c.set([.look: 0.3, .raise: 0.3]); c.jab.x = 0.07 * sin(c.s * 24) * smooth(0.3, 0.5, c.s); if c.s > 0.7 + 1.6 * m.wary { c.go(3) }
        case 3:
            let T = (few ? 1.15 : 2.5) / c.k, u = c.round(T) / T, low = smooth(0, 0.16, u) * (1 - smooth(few ? 0.34 : 0.26, few ? 0.5 : 0.42, u)), chew = smooth(0.36, 0.46, u) * (1 - smooth(0.78, 0.86, u))
            if c.each(T, 0.22 * T) { let share = T / max(T, min(60, c.p.left ?? 24) - 2); st[i].much = max(0, st[i].much - share * (few ? 1 : 1.05)); performing.happened.append(.bite) }; if c.each(T, 0.84 * T) { performing.happened.append(.swallow) }; if chew > 0.5 && c.each(0.28) { performing.happened.append(.chew) }
            c.down = low > 0.05 || few ? food + UP * (o.size * (few ? 0.1 : 0.5)) : nil; c.see = food; c.set([.look: 0.3, .headUp: few ? 0 : 0.22 * (1 - low), .crouch: 0.15 + (soft ? 0.6 * low : 0), .tuck: 0.2, .raise: 0.15, .flatten: m.wary * 0.5, .wag: 0.35 * m.eager, .droop: 0.2])
            // It pulls a piece off, and works at it with all of its head.
            let pull = smooth(0.2, 0.25, u) * (1 - smooth(0.27, 0.36, u)); c.thrust -= ahead * (pull * c.S * 0.1); c.jab.x = -0.3 * pull + 0.13 * chew * sin(c.s * 22); c.jab.z = 0.1 * chew * sin(c.s * 11); if soft { c.add(.sway, 0.7 * low) }
            c.open = max(0.75 * smooth(0.06, 0.17, u) * (1 - smooth(0.2, 0.25, u)), chew * (0.12 + 0.18 * max(0, sin(c.s * 22)))); c.shut = 0.35 * chew; if u > 0.74 { c.gulp = (u - 0.74) / 0.26 } else if u < 0.1 && c.s > T { c.gulp = nil }
            if st[i].much <= 0.01 || (c.ends && u < 0.05) { c.go(4) }
        default: // Is that all? It looks, and then it has had enough.
            let a = smooth(0, 0.3, c.s) * (1 - smooth(1.2, 1.5, c.s)); c.down = a > 0.3 ? rig.pos + ahead * rig.nosing + left * (0.25 * c.S * sin(c.s * 3)) : nil; c.see = c.p.other?.head; c.set([.headUp: 0.35 * (1 - a), .wag: 0.5 * (1 - a), .crouch: 0.2, .droop: 0.15]); c.smile = 0.9; c.open = 0.22 * c.pulse(1.8, 1.9, 2, 2.1) + 0.22 * c.pulse(2.2, 2.3, 2.4, 2.5); c.shut = 0.5 * smooth(2.6, 3.4, c.s)
        }
    }
    /// It eats off the ground, a little here and a little there.
    mutating func graze(_ c: inout Cue) {
        let T = 5.5 / c.k, u = c.round(T); if u < T * 0.75 { c.down = rig.pos + ahead * rig.nosing; c.set([.look: 0, .raise: 0.2, .bend: 0.25 * sin(c.s * 0.9)]); c.open = 0.2 + 0.2 * sin(c.s * 8); c.jab.x = 0.08 * sin(c.s * 16) } else { c.set([.headUp: 0.35, .raise: 0.5]); c.jab.x = 0.07 * sin(c.s * 20); c.open = 0.12; c.gulp = (u / T - 0.75) * 4 }
    }

    /// It gives a ball a push with its head, looks after it, and is after it. Never so far that nobody can see it. Two share one.
    mutating func push(_ c: inout Cue, _ st: inout [Stuff]) {
        guard let i = thing(c, st) else { hopAbout(&c); return }; let m = c.m, S = c.S, ball = st[i].at, home = performing.home, r = max(st[i].size, 0.1 * S), off = gap(ball, home), to = off > 1.9 * S ? way(ball, home) : off < 0.3 * S ? ahead : way(home, ball), reach = rig.nosing * 0.72 + st[i].size, both = c.p.action == "Action_ChaseTogether", stand = ball - to * reach
        switch c.stage {
        case -1: c.go(1)
        case 0: // Down in front, its rump in the air, and it wriggles.
            face(ball); c.see = ball; let k = smooth(0, 0.35, c.s); c.set([.pitch: 0.55 * k, .crouch: 0.25 * k, .reach: 0.3 * k, .headUp: 0.35, .raise: 0.8, .sway: 0.6 * m.eager * smooth(0.5, 0.7, c.s), .wag: 0.9]); c.open = 0.3; c.smile = 0.9; if c.s > 1.3 / c.k { c.go(1) }
        case 1:
            c.see = ball; c.set([.headUp: 0.05, .raise: 0.55, .wag: 0.6]); c.smile = 0.8; c.open = 0.25; let there = walk(onto: stand, facing: atan2(to.x, to.z), speed: mix(0.9, 1.7, m.eager) * c.k, near: 0.05)
            if there || (gap(front, ball) < r * 1.35 && dot(way(rig.pos, ball), ahead) > 0.7 && (rig.P.long || dot(ahead, to) > 0.4)) { c.go(2) } else if c.ends { c.go(4) }
        case 2: // It misses it now and then, if it is new at this.
            rig.stop(); let p = c.pulse(0.06, 0.16, 0.2, 0.45); c.see = ball; c.nose = V3(ball.x, ball.y, ball.z); /* somebody long doesn't get behind it and hits it aside with its head */ let aim = rig.P.long ? normalize(ahead * 0.35 + to) : ahead; c.thrust += aim * (p * S * 0.3); if rig.P.long { c.jab.y = 0.8 * p * sign(dot(aim, left)) * (1 - clamp(dot(aim, ahead))) }; c.jab.x = 0.35 * p; c.set([.headUp: -0.1, .crouch: 0.2, .raise: 0.6]); let misses = m.sure < 0.5 && performing.tries % 3 == 1
            if c.at(0.13) { performing.tries += 1; if !misses { let v = (1.5 + 1.2 * m.strong) * (S + r) * (both ? 1.25 : 1), turn = (1 - m.skill) * 0.7 * performing.chance.next(-1, 1); st[i].speed = rotate(aim, axis: UP, by: turn) * v + UP * (0.5 * m.strong); performing.happened.append(.thump) } }; if misses { c.add(.pitch, 0.6 * p); c.thrust += ahead * (p * S * 0.15) }
            if c.s > 0.5 { c.go(3) }
        case 3: // It looks after it.
            c.see = ball; if !rig.P.long && c.s > 0.25 { face(ball) }; c.set([.headUp: 0.5, .tilt: 0.3 * performing.side, .raise: 1, .wag: 0.9, .tall: 0.3]); c.smile = 1; c.open = 0.3; if both ? c.s > 0.35 : c.s > 0.7 && (length(st[i].speed) < 0.9 || c.s > 1.5) { c.go(c.ends ? 4 : m.tired > 0.6 && performing.tries % 2 == 0 ? 5 : 1) }; if c.at(0.1) && m.eager > 0.5 && !rig.P.legless { leap(0.22 * S * (1 - rig.P.heavy)) }
        case 5: c.pant = 1; c.see = ball; c.set([.crouch: 0.5, .headUp: 0.1, .droop: 0.4]); if c.s > 2 { c.go(1) } // out of breath
        default: // That was good. It lies down with it between its paws, or its chin on it.
            c.see = c.s < 1 ? ball : c.p.other?.head ?? ball; c.pant = 0.8 * (1 - smooth(2, 5, c.s)); c.set([.crouch: 0.7 * smooth(0, 1, c.s), .tuck: 0.6 * smooth(0, 1, c.s), .headUp: 0.25, .wag: 0.5, .raise: 0.4]); c.smile = 1
        }
    }

    /// Somebody rolls it a ball. It waits, is after it, brings it back, lays it down, and can't wait for the next.
    mutating func fetch(_ c: inout Cue, _ st: inout [Stuff]) {
        guard let i = thing(c, st), let o = c.p.other else { push(&c, &st); return }; let m = c.m, S = c.S, ball = st[i].at, place = way(o.at, performing.home) * (0.5 * S) + o.at; c.smile = 0.9
        if st[i].finger != nil { // A finger has it, also if that was out of its mouth just now. All eyes, lower and lower in front, it turns along with it; and if that hangs over it, it stretches.
            if performing.hold?.id == st[i].id { letGo(&st) }; performing.tries = 0; if c.stage != 0 { c.go(0) }; let k = smooth(0.1, 1.4, c.s), high = smooth(0.5, 1.3, (ball.y - rig.pos.y) / max(0.2, rig.P.H + rig.P.headR)) * smooth(2.4 * S + rig.nosing, S + rig.nosing * 0.6, gap(ball, rig.pos)); face(ball); c.see = ball; c.open = 0.35 * k
            c.set([.pitch: (rig.P.long ? 0 : 0.5 * k * (1 - high) - 0.3 * high), .crouch: 0.3 * k * (1 - high), .reach: 0.3 * k, .tall: 0.6 * high, .headUp: 0.4 + 0.4 * high, .raise: 0.9, .wag: 1, .sway: 0.6 * m.eager * k * c.beat(0.9)]); if high > 0.7, c.each(2.2, 1.4) { leap(0.35 * S * (1 - 0.7 * rig.P.heavy) * mix(0.6, 1.1, m.strong)) }; return
        }
        switch c.stage {
        case -1, 0: // Ready: low in front, its eyes on the ball and on you. Then it rolls.
            if gap(rig.pos, o.at) < 1.2 * S + rig.nosing { face(ball) } else { face(o.at) }; let k = smooth(0, 0.4, c.s); c.see = c.round(1.6) < 1 ? ball : o.head; c.set([.pitch: 0.5 * k, .crouch: 0.22 * k, .reach: 0.3 * k, .headUp: 0.4, .raise: 0.9, .wag: 1, .sway: 0.5 * m.eager * c.beat(0.7)]); c.open = 0.35
            // Whoever plays throws it themselves, and it only waits, and looks at the ball and at them. But a ball that doesn't lie before them has to be fetched. Where it rolls away again and again, on a bank, that is enough after a few times.
            if !o.player || performing.tries < 4, length(st[i].speed) > 0.5 || gap(ball, rig.pos) > 2.6 * S + rig.nosing || o.player && performing.tries == 0 && gap(ball, o.at) > 1.3 * S + rig.nosing { c.go(1) } else if !o.player && c.s > 1.7 && !c.ends { let from = way(o.at, rig.pos), a = performing.chance.next(-0.7, 0.7); st[i].speed = rotate(from, axis: UP, by: a) * (2.9 * S.squareRoot() * performing.chance.next(0.85, 1.25)) + UP * 0.9; c.go(1) }
        case 1:
            c.see = ball; c.set([.headUp: 0, .raise: 0.5, .wag: 0.3, .droop: 0.1]); c.open = 0.4; if walk(to: ball, before: rig.nosing * 0.9, speed: mix(1.4, 2.3, m.eager) * c.k) && length(st[i].speed) < 0.7 { c.go(2) }
        case 2: // Got it. The first time it may slip away.
            let slips = m.sure < 0.5 && performing.tries % 3 == 0; c.down = V3(ball.x, ball.y, ball.z); c.see = ball; c.open = c.s < 0.35 ? 0.7 : 0.3; c.set([.crouch: 0.25, .look: 0.3, .raise: 0.5]); if c.at(0.4) { performing.tries += 1; performing.happened.append(.bite); if slips { st[i].speed = ahead * (0.9 * S) + left * (performing.side * 0.5) } else { take(i, &st) } }; if c.s > 0.6 { c.go(slips ? 1 : 3) }
        case 3: c.see = o.head; c.open = 0.35; c.set([.headUp: 0.55, .tall: 0.2, .raise: 0.7, .wag: 0.9]); if walk(to: place, before: rig.nosing * 0.95, speed: mix(1, 1.6, m.eager) * c.k) { c.go(4) }
        default: c.down = c.s < 0.8 ? rig.pos + ahead * rig.nosing : nil; c.see = o.head; c.open = 0.5; c.set([.raise: 0.7, .wag: 1, .headUp: 0.3]); if c.at(0.45) { letGo(&st) }; if c.s > 0.9 { back(c.dt * S * 0.5) }; if c.s > 1.4 { c.go(0) }
        }
    }

    /// It comes near with a long neck, smells at it, starts back, comes again, prods it, and looks at it from the other side.
    mutating func investigate(_ c: inout Cue, _ st: inout [Stuff]) {
        let i = thing(c, st), m = c.m, S = c.S, at = i.map { st[$0].at } ?? c.p.spot ?? performing.home + V3(sin(0.6), 0, cos(0.6)) * (2 * S), size = i.map { st[$0].size } ?? 0.1 * S, high = i.map { [.cloth, .crumbs].contains(st[$0].kind) ? 0.06 : [.ball, .food, .quick].contains(st[$0].kind) ? size : st[$0].high * 0.7 } ?? 0.05, near = V3(at.x, c.ground.y(at.x, at.z) + high, at.z) - way(rig.pos, at) * (size * 0.85), jumpy = m.wary > 0.35 || (performing.tries == 0 && m.trusting < 0.75)
        // Something with an opening it goes round to, and looks in there.
        let open = i.flatMap { st[$0].kind == .box ? V3(sin(st[$0].heading), 0, cos(st[$0].heading)) : nil }, side = open.map { _ in performing.side * (performing.tries % 2 == 0 ? 0.12 : 0.35) } ?? 0, from = open.map { rotate($0, axis: UP, by: side) } ?? -way(rig.pos, at), fits = rig.P.headR < size * 0.6 && rig.P.headR * 1.7 < (i.map { st[$0].high } ?? 9), edge = open.map { at + $0 * (fits ? size * 0.75 : size + rig.P.headR * 0.5) + UP * min(high * 0.6, 0.5 * (rig.P.H + rig.P.headR)) } ?? near, stand = at + from * (size + rig.nosing * (fits ? 0.95 : 1) + (fits ? 0 : rig.P.headR * 0.6))
        if open != nil { c.blocks = [Block(x: at.x, z: at.z, r: size * 1.35)] }
        // Who stands behind it goes round it in a bow, and not along its side. And somebody long, who doesn't turn on the spot, goes out before the opening first and comes back from there.
        if open != nil, c.stage == 1 {
            let x = V3(from.z, 0, -from.x), me = way(at, rig.pos), outside = at + from * (size + rig.nosing + 2.2 * S), beside = at + x * ((dot(me, x) < 0 ? -1 : 1) * (size * 1.5 + rig.P.R * 2 + 0.5 * S)) + from * (size * 0.6)
            if dot(me, from) < 0.35 && gap(rig.pos, at) < size * 2 + rig.foremost + 2 * S { c.see = at; c.set([.headUp: 0.15, .raise: 0.4]); _ = walk(onto: beside, speed: 0.9 * c.k, near: 0.2); if c.s < 12 { return } }
            if rig.P.long, performing.mark != outside, dot(me, from) < 0.75 || dot(ahead, -from) < 0.5 { c.see = at; c.set([.headUp: 0.2, .raise: 0.4]); if walk(onto: outside, speed: 0.9 * c.k, near: 0.3) || c.s > 12 { performing.mark = outside }; return }
        }
        switch c.stage {
        case -1: c.go(1)
        case 0: c.see = at; c.set([.headUp: 0.5, .raise: 0.9, .tilt: 0.3 * performing.side]); if c.s > 0.9 { c.go(1) }
        case 1: // Nearer, and every few steps it stops with one foot in the air.
            let halt = c.round(1.9) > 1.9 - 1.1 * max(0.3, m.wary); c.see = at; c.set([.headUp: -0.15, .crouch: 0.2 + 0.4 * m.wary, .raise: 0.4 * (1 - m.wary), .flatten: 0.6 * m.wary, .reach: 0.15]); if halt && (open == nil || gap(rig.pos, stand) < S) { rig.stop(); c.nose = edge; if !rig.P.long { c.paws = [.init(side: performing.side, at: rig.pos + ahead * (rig.P.L * 0.5 + S * 0.12) + left * (performing.side * rig.P.R * 0.7) + UP * (S * 0.14), much: 0.9)] }; return }
            if open != nil ? walk(onto: stand, facing: atan2(at.x - stand.x, at.z - stand.z), speed: mix(0.8, 0.45, m.wary) * c.k) || c.s > 14 : walk(to: edge, before: rig.nosing * 1.02, speed: mix(0.75, 0.4, m.wary) * c.k) { c.go(2) }
        case 2: // Its nose goes all over it. Then it prods it.
            let u = c.s, prod = c.pulse(2.5, 2.65, 2.75, 3), over = V3(0.3 * size * sin(u * 2.1), 0.3 * high * sin(u * 1.3), 0); c.nose = edge + over; c.see = at; c.set([.headUp: -0.1, .reach: 0.25, .crouch: 0.15, .raise: 0.3, .look: 0.4, .flatten: 0.4 * m.wary, .wag: 0.25]); c.jab.x = 0.08 * sin(u * 26) * (1 - prod); c.open = 0.06
            if spareFoot { if u > 2.1 { c.paws = [.init(side: performing.side, at: lerp(rig.pos + ahead * (rig.P.L * 0.5) + UP * (S * 0.25), edge, smooth(2.3, 2.6, u)) + UP * (0.06 * S * sin(u * 14)), much: 1 - smooth(3, 3.3, u))] } } else { c.thrust += ahead * (prod * S * 0.2) }
            if c.at(2.65), let i { if st[i].kind == .ball { st[i].speed = ahead * 0.5 }; performing.happened.append(.thump) }; if u > 3.1 { performing.tries += 1; c.go(c.ends ? 6 : jumpy || performing.tries == 1 ? 3 : 4) }
        case 3: // Did that move? All of it goes back at once.
            let b = c.pulse(0, 0.08, 0.3, 0.9); if c.s < 0.28 { back(c.dt * S * 3.2) }; if c.at(0.02) && !rig.P.legless { leap(0.16 * S * (1 - 0.8 * rig.P.heavy)) }; c.thrust -= ahead * (b * S * 0.2); c.see = at; c.set([.crouch: 0.5 * b + 0.2, .flatten: b, .headUp: 0.3 * b, .spread: 0.6 * b, .raise: 0]); c.shut = 0; c.worry = b; if c.s > 1.3 + m.wary { c.go(1) }
        case 4 where open != nil: c.go(c.ends ? 6 : 1)
        case 4: // From the other side.
            let a = atan2(rig.pos.x - at.x, rig.pos.z - at.z) + 0.9 * performing.side, far = size + rig.nosing * 1.2; c.see = at; c.set([.headUp: 0.1, .raise: 0.4]); if c.at(0.01) { performing.mark = at + V3(sin(a), 0, cos(a)) * far }; if walk(onto: performing.mark, facing: atan2(at.x - performing.mark.x, at.z - performing.mark.z), speed: 0.7 * c.k) || c.s > 6 { c.go(c.ends ? 6 : 1) }
        default: c.see = at; c.set([.headUp: 0.35, .tilt: 0.35 * sin(c.s * 0.9), .raise: 0.6, .crouch: 0.25, .tuck: 0.2])
        }
    }
    var spareFoot: Bool { !rig.P.long && rig.spare(0) != nil }

    /// In, round, and as small as it can. Now and then only its head comes up and looks out.
    mutating func hide(_ c: inout Cue, _ st: inout [Stuff]) {
        guard let i = thing(c, st) else { curlUp(&c, awake: 1); return }; let o = st[i], out = V3(sin(o.heading), 0, cos(o.heading)), mouth = o.at + out * (o.size + rig.P.L * 0.5 + 0.3 * c.S), w = c.m.wary
        switch c.stage {
        case -1: c.go(gap(rig.pos, o.at) < o.size ? 3 : 1)
        case 0: c.see = c.p.spot ?? rig.pos + ahead * 3 + left * (4 * sin(c.s * 4)); c.set([.headUp: 0.3, .crouch: 0.35, .flatten: 0.6 + 0.4 * w]); if c.s > 0.9 { c.go(1) }
        case 1: c.see = o.at; c.set([.headUp: -0.3, .crouch: 0.35 * w, .flatten: 0.5 + 0.5 * w, .droop: 0.4]); if walk(onto: mouth, facing: nil, speed: mix(1, 1.8, w) * c.k, near: 0.15) { c.go(2) }
        case 2: c.see = o.at; c.set([.headUp: -0.5, .crouch: 0.55, .flatten: 0.9]); if walk(onto: o.at - out * (rig.P.long ? o.size * 0.45 : 0), facing: nil, speed: 0.9 * c.k, near: 0.05) || c.s > (rig.P.long ? 12 : 6) { c.go(3) }
        case 3: c.set([.crouch: 0.6, .headUp: -0.4, .flatten: 0.8]); if rig.P.long ? walk(onto: o.at + out * (o.size * 0.55), speed: 0.7) || c.s > 5 : turn(to: o.heading) || c.s > 3 { c.go(4) }
        case 4: let T = 7.0, u = c.round(T), peek = smooth(4.2, 4.8, u) * (1 - smooth(6.1, 6.4, u)); curlUp(&c, awake: 1); c.set([.headUp: mix(-0.5, 0.75, peek), .curl: curlMost * (1 - 0.75 * peek), .look: peek, .raise: 0.25 * peek, .flatten: 1 - 0.5 * peek, .tall: 0.3 * peek]); c.see = mouth + left * (1.6 * c.S * sin(c.s * 1.9)) + UP * (0.6 * c.S); if c.ends { c.go(5) }
        case 5: c.see = mouth + left * (2.5 * c.S * sin(c.s * 2.4)) + UP * c.S; c.set([.headUp: 0.5, .crouch: 0.5, .raise: 0.4, .flatten: 0.3]); if c.s > 1.5 { c.go(6) }
        default: c.see = mouth + out * 3; c.set([.headUp: 0.1, .crouch: 0.3, .flatten: 0.3]); if c.s < 5 { _ = walk(onto: mouth, facing: nil, speed: 0.6) }
        }
    }

    /// Up with its front feet first; the rest is work. Who isn't good at it slides down once. On top it stands as tall as it gets.
    mutating func climb(_ c: inout Cue, _ st: inout [Stuff], _ ground: Ground) {
        guard let i = thing(c, st) else { scramble(&c); return }; let o = st[i], S = c.S, top = o.at + UP * o.high, d = gap(rig.pos, o.at)
        switch c.stage {
        case -1: c.go(1)
        case 0: c.see = top; face(o.at); c.set([.headUp: 0.7, .raise: 0.6, .tilt: 0.2 * performing.side]); c.add(.nod, -0.15); if c.s > 1.1 { c.go(1) }
        case 1: c.see = top; c.set([.headUp: 0.25, .raise: 0.4]); performing.on = d > o.size * 1.45 ? nil : performing.on; if walk(to: o.at, before: o.size * (rig.P.long ? 1.05 : 1.28) + (rig.P.long ? 0 : rig.P.L * 0.4), speed: 0.9 * c.k) || (c.s > 1 && d < o.size * 1.25 + rig.P.L * 0.45) { performing.on = o.id; c.go(2) }
        case 2 where rig.P.long: c.see = top + UP * S; c.coilAt = o.at; c.coilWide = o.size * 0.62; let k = smooth(0, 1.6, c.s); c.set([.headUp: 0.5, .curl: 0.95 * k, .raise: 0.3]); if c.each(1.1) { performing.happened.append(.scrape) }; if c.s > 3 { c.go(3) }
        case 2: if scaling(&c, o) { c.go(3) } else if c.m.skill < 0.4 && performing.tries == 0 && d < o.size * 0.95 { performing.tries = 1; c.go(6) }
        case 6: // It hangs on, and slides back down.
            c.set([.crouch: 0.9, .spread: 1, .flatten: 0.8, .pitch: -0.3, .headUp: 0.3]); c.worry = 1; c.see = top; if c.s > 0.3 && c.s < 1.1 { if rig.P.long { c.thrust -= ahead * (S * 0.2) } else { back(c.dt * o.size * 0.7) } }; if c.each(0.25) && c.s < 1 { performing.happened.append(.scrape) }; if c.s > 1.9 { c.go(2) }
        case 3: // King of all it sees.
            rig.stop(); proud(&c); if rig.P.long { c.coilAt = o.at; c.coilWide = o.size * 0.62; c.set([.curl: 0.95, .headUp: 1.1, .tall: 0.9]) }; if c.ends || (c.p.left == nil && c.s > 60) { c.go(4) }
        case 4: let a = atan2(c.p.other.map { $0.at.x - rig.pos.x } ?? sin(rig.heading), c.p.other.map { $0.at.z - rig.pos.z } ?? cos(rig.heading)); c.see = rig.pos + V3(sin(a), -0.3, cos(a)) * (2 * S); c.down = rig.pos + ahead * rig.nosing; c.set([.crouch: 0.4, .headUp: -0.2]); if (turn(to: a) && c.s > 0.5) || c.s > 2 { c.go(5) }
        default: if c.at(0.02) { leap(0.14 * S) }; if d < o.size * 1.5 + rig.P.L * 0.4 && c.s < 3 { rig.slide(c.dt * S * 2.1) } else { performing.on = nil }; c.set([.pitch: 0.3, .reach: 0.5, .raise: 0.8, .headUp: 0.3])
        }
    }
    /// The way up. True once it is there.
    private mutating func scaling(_ c: inout Cue, _ o: Stuff) -> Bool {
        let S = c.S, d = gap(rig.pos, o.at), heave = c.beat(mix(0.8, 1.3, c.m.skill)), start = smooth(0.5, 0.9, c.s), edge = o.at - way(rig.pos, o.at) * (o.size * 0.8) + UP * (o.high * 1.02); rig.stop(); c.see = o.at + UP * (o.high + S); c.set([.pitch: -0.55 * smooth(0, 0.4, c.s) * smooth(0.2, 0.8, d / o.size), .crouch: 0.35 * (1 - heave), .headUp: 0.35, .spread: 0.5, .reach: 0.5, .raise: 0.3]); c.shut = 0.3 * heave
        if d > o.size * 0.5 { let x = left * (rig.P.R * 0.7); c.paws = [.init(side: 1, at: edge + x + UP * (0.1 * S * heave), much: 0.9), .init(side: -1, at: edge - x + UP * (0.1 * S * (1 - heave)), much: 0.9)] }
        if start > 0 { rig.slide(c.dt * S * mix(0.35, 0.95, c.m.skill) * c.k * mix(0.25, 1.4, heave) * start) }; if c.each(1.1) { performing.happened.append(.scrape) }; return d < o.size * 0.22 || c.s > 12
    }
    /// It stands there as tall as it gets, and looks over everything.
    mutating func proud(_ c: inout Cue) {
        let k = smooth(0, 0.8, c.s), a = rig.heading + 1.1 * sin(c.s * 0.55); c.see = rig.pos + V3(sin(a) * 6, 1.4, cos(a) * 6) * c.S; c.set([.headUp: 0.9 * k, .tall: 0.9 * k, .raise: 0.9 * k, .wag: 0.45 * c.beat(0.15), .crouch: 0, .spread: 0.2]); c.smile = 1; c.deep = 0.5; if c.s < 3 { c.pant = 0.7 * (1 - k) + 0.3 }
    }

    /// From something high: it gathers itself, leaps, and everything it has that holds air opens. Then it runs out.
    mutating func glide(_ c: inout Cue, _ st: inout [Stuff], _ ground: Ground) {
        guard let i = thing(c, st) else { withTheWind(&c); return }; let o = st[i], S = c.S, d = gap(rig.pos, o.at)
        switch c.stage {
        case -1, 0, 1: c.see = o.at + UP * o.high; c.set([.headUp: 0.4, .raise: 0.6]); if walk(to: o.at, before: o.size * 1.28 + (rig.P.long ? 0 : rig.P.L * 0.4), speed: 1.2 * c.k) || d < o.size * 1.1 { performing.on = o.id; c.go(2) }
        case 2: if scaling(&c, o) { c.go(3) }
        case 3: // To the wind, low, and it looks where it will come down.
            let to = c.p.spot.map { way(rig.pos, $0) } ?? c.p.other.map { way(rig.pos, $0.at) } ?? ahead, there = turn(to: atan2(to.x, to.z)); c.see = rig.pos + to * (4 * S); let k = smooth(0.5, 1, c.s); c.set([.crouch: 0.7 * k, .pitch: 0.2 * k, .headUp: 0.3, .raise: 0.7, .sway: 0.5 * k, .spread: -0.3]); if there && c.s > 1.5 { performing.mark = V3(0, rig.pos.y + 0.05, 0); c.go(4) }
        case 4 where !airy: // Nothing holds it. It jumps down, as far as it can.
            let u = c.s, y = performing.mark.y + 1.5 * S.squareRoot() * u - 3.75 * u * u, h = y - ground.y(rig.pos.x, rig.pos.z); c.afloat = max(0, h); c.flight = 1; rig.slide(c.dt * (S + o.size) * 2.2); c.set([.pitch: clamp(-0.3 + 1.1 * u, -0.3, 0.4), .raise: 0.3, .headUp: 0.3, .spread: 0.5, .crouch: 0]); c.smile = 1; c.open = 0.5; if u > 0.25 && h < 0.04 * S { performing.on = nil; performing.happened.append(.thump); performing.knees = 0.7; c.go(5) }
        case 4: // It sails: up a little, and then down and ahead.
            let u = c.s, up = 0.7 * S * sin(min(1, u / 0.7) * .pi * 0.5), sink = 0.42 * S.squareRoot() * max(0, u - 0.5), y = performing.mark.y + up - sink, h = y - ground.y(rig.pos.x, rig.pos.z); c.afloat = max(0, h); rig.slide(c.dt * S * 2.3 * smooth(0, 0.3, u)); sailing(&c, 1, tilt: sin(u * 1.7)); if u > 0.6 && h < 0.06 * S { performing.on = nil; performing.happened.append(.thump); performing.knees = 0.6; c.go(5) }
        default: // Down, and some steps more than it meant to. Then up again.
            if c.s < 0.6 { rig.slide(c.dt * S * 1.5 * (1 - c.s / 0.6)) }; c.set([.pitch: 0.4 * (1 - smooth(0.2, 0.7, c.s)), .raise: 0.8, .headUp: 0.5 * smooth(0.5, 1, c.s), .wag: 1]); c.smile = 1; c.open = 0.35; if c.s > 1.4 && c.at(1.45) { leap(0.25 * S * (1 - rig.P.heavy)) }; if c.s > 2.6 && !c.ends { c.go(1) }
        }
    }
    /// In the air: stretched out from its nose to its hind feet, and it leans into its curves. What it has that holds air is open.
    func sailing(_ c: inout Cue, _ k: Double, tilt: Double) {
        c.flight = k; c.set([.fly: airy ? 0.85 * k : 0, .spread: k, .raise: 0.25 * k, .headUp: 0.35 * k, .lie: rig.P.one ? 0 : 0.45 * k, .pitch: 0.12 * k, .roll: 0.55 * tilt * k, .wag: 0.1, .bend: 0.3 * tilt * k, .tuck: 0, .crouch: 0, .splay: 0]); c.smile = 0.9; c.open = 0.3; c.see = rig.pos + ahead * (5 * c.S)
    }
    /// One long low leap, in so many seconds and so far, for whoever has nothing that holds air. u: seconds since it left the ground.
    mutating func bound(_ c: inout Cue, _ u: Double, in T: Double, far: Double, high: Double) {
        let v = clamp(u / T), h = rig.P.legless ? 0.35 : 1 - 0.7 * rig.P.heavy; c.flight = 1; c.afloat = max(1e-3, 4 * v * (1 - v) * high * c.S * h); rig.slide(c.dt * c.S * far / T * (1 - 0.35 * rig.P.heavy)); c.set([.raise: 0.1, .flatten: 0.5, .headUp: 0.2, .pitch: -0.3 + 0.65 * v, .lie: rig.P.one ? 0 : 0.35, .spread: 0.3, .crouch: 0, .tuck: 0]); c.smile = 1; c.open = 0.4; c.see = rig.pos + ahead * (4 * c.S); if v >= 1 { performing.knees = 0.6; performing.happened.append(.thump) }
    }

    /// It scrapes, with one front foot and then the other, turns round, scrapes there, and lies down in it to see whether it fits. Without feet it winds round and round and presses it out.
    mutating func nest(_ c: inout Cue, _ st: inout [Stuff]) {
        let i = thing(c, st), at = i.map { st[$0].at } ?? performing.home, S = c.S; if let i { let n = c.p.left.map { performing.total / max(1, performing.total + $0 - 3) } ?? performing.total / 40; st[i].much = max(st[i].much, min(1, n)) }
        switch c.stage {
        case -1, 0: c.see = at; c.set([.headUp: -0.1, .tilt: 0.2, .raise: 0.3]); if c.s > 0.6, walk(onto: at, speed: 0.8 * c.k, near: 0.08) || c.s > 9 { c.go(1) }
        case 1: // Scrape.
            let hz = mix(1.6, 2.6, c.m.eager) * (1 - 0.3 * rig.P.heavy), low = smooth(0, 0.4, c.s); c.see = at + ahead * (rig.nosing * 0.7); c.down = rig.pos + ahead * rig.nosing + UP * (0.25 * S); c.set([.crouch: 0.25 * low, .pitch: 0.3 * low, .look: 0.3, .wag: 0.3, .raise: 0.2, .droop: 0.15])
            if spareFoot { c.paws = [1.0, -1].map { s in let u = (c.s * hz + (s > 0 ? 0 : 0.5)).truncatingRemainder(dividingBy: 1), back = clamp(smooth(0.25, 0.75, u) - smooth(0.8, 1, u)); return .init(side: s, at: rig.pos + ahead * (rig.P.L * 0.5 * rig.P.leaning + S * mix(0.42, -0.02, back)) + left * (s * rig.P.R * 0.55) + UP * (S * 0.16 * (1 - smooth(0.1, 0.3, u) * (1 - smooth(0.72, 0.85, u)))), much: low) }; c.thrust += ahead * (S * 0.05 * sin(c.s * hz * 2 * .pi)); c.add(.roll, 0.07 * sin(c.s * hz * 2 * .pi)) } else { c.add(.sway, 1.6); c.add(.crouch, 0.5); c.add(.bend, 0.5 * sin(c.s * 2.6)) }
            if c.each(0.5 / hz) { performing.happened.append(.scrape) }; if c.s > 3.2 { performing.tries += 1; performing.mark.y = rig.heading + 1.9 * performing.side; c.go(c.ends ? 3 : performing.tries % 3 == 0 ? 3 : 2) }
        case 2: // Round.
            c.set([.headUp: -0.2, .crouch: 0.2, .bend: 0.4 * performing.side]); c.see = at; if rig.P.long { let a = c.s * 1.6, r = 0.5 * S; rig.go(at.x + sin(a) * r, at.z + cos(a) * r, speed: 0.8); if c.s > 3.5 { c.go(0) } } else if turn(to: performing.mark.y) || c.s > 2.5 { c.go(1) }
        default: // Does it fit? It wriggles down into it, curls up in it, and looks over its edge.
            if c.s < 2 && rig.P.long { _ = walk(onto: at, speed: 0.6) }; let k = smooth(0, 0.9, c.s), off = V3(at.x - rig.mid.x, 0, at.z - rig.mid.z); if rig.P.long { c.coilAt = at } else { /* curled up, its middle is elsewhere than it stood: that is to be in the nest */ rig.shift(off * min(1, c.dt * 3)) }
            c.set([.crouch: k, .tuck: k, .sway: 1.3 * c.pulse(0.7, 0.9, 1.6, 2), .headUp: 0.35, .curl: (rig.P.long ? 0.62 : rig.P.one ? 0.2 : 0.95) * k, .wrap: 0.6 * k, .droop: 0.3, .raise: 0, .wag: 0]); c.see = c.s < 2.2 ? at : c.p.other?.head; c.shut = 0.5 * smooth(2.5, 4, c.s); c.smile = 0.8; if c.s > 4 && !c.ends && (c.p.left ?? 99) > 6 { c.go(1) }
        }
    }

    /// From so far off it leaps at something.
    public var leapsFrom: Double { rig.nosing + 1.25 * rig.P.S }
    /// Flat on the ground and slow, a wriggle, a leap: and it is gone. It looks under itself, and then after it.
    mutating func stalk(_ c: inout Cue, _ st: inout [Stuff]) {
        guard let i = thing(c, st) else { hopAbout(&c); return }; let q = st[i].at, S = c.S, far = leapsFrom
        switch c.stage {
        case -1, 0: face(q); c.see = q; c.set([.headUp: 0.25, .raise: 0.9, .tall: 0.3]); if c.s > 0.7 { c.go(1) }
        case 1: let halt = c.round(1.5) > 1.05; c.see = q; c.set([.crouch: 0.72, .flatten: 0.55, .headUp: -0.35, .raise: 0, .reach: 0.2, .wag: 0]); c.shut = 0; if length(st[i].speed) > 0.5 { rig.stop(); c.go(5); return }; if halt { rig.stop(); return }
            // Near enough is near enough. Only if it has sat down right under somebody they shuffle back first.
            if gap(q, rig.pos) < rig.nosing * 0.8 && c.s < 2.5 && !rig.P.long { rig.stop(); back(c.dt * S * 1.1) } else if gap(q, rig.pos) < far * 1.08 { rig.stop(); if face(q) { c.go(2) } } else if walk(to: q, before: far, speed: 0.7 * c.k) { c.go(2) }
        case 2: let k = smooth(0.1, 0.4, c.s); c.see = q; c.set([.crouch: 0.75, .flatten: 0.5, .headUp: -0.2, .pitch: 0.35 * k, .sway: 1.5 * k, .wag: 0.3]); if c.s > 1.25 { c.go(3) }
        case 3: // There!
            if c.at(0.01) { leap((rig.P.legless ? 0.1 : 0.5) * S * (1 - 0.75 * rig.P.heavy) * mix(0.7, 1.1, c.m.strong)) }; if c.s < 0.5 { rig.slide(c.dt * S * 2.3) }; c.see = q; c.set([.crouch: 0, .reach: 1, .spread: 0.9, .raise: 0.5, .pitch: -0.35 * (1 - smooth(0.2, 0.4, c.s)), .headUp: 0.2]); c.open = 0.7 * (1 - smooth(0.4, 0.5, c.s)); if !rig.P.long { c.paws = [1.0, -1].map { .init(side: $0, at: rig.pos + ahead * (rig.P.L * 0.5 + 0.55 * S) + left * ($0 * rig.P.R * 0.6) + UP * (performing.lift + 0.1 * S), much: 1 - smooth(0.4, 0.55, c.s)) } }
            if c.at(0.12) { st[i].speed = rotate(ahead, axis: UP, by: 0.7 * performing.side) * (2.6 * S.squareRoot() + 1) + UP * 1.7 }; if c.s > 0.75 { c.go(4) }
        case 4: // Under here?
            let u = smooth(0.2, 0.5, c.s) * (1 - smooth(1.5, 1.8, c.s)); c.down = u > 0.3 ? rig.pos + ahead * (rig.nosing * 0.9) + left * (0.2 * S * sin(c.s * 3)) : nil; c.set([.look: 1 - u, .crouch: 0.3 * u, .raise: 0.2, .headUp: 0.4 * (1 - u)]); c.jab.y = 0.3 * sin(c.s * 4) * u; c.see = q; if c.s > 2 { c.go(5) }
        default: if c.s > 0.3 { face(q) }; c.see = q; c.set([.headUp: 0.7, .tilt: 0.3 * performing.side, .raise: 0.6, .tall: 0.3, .crouch: 0.3 * smooth(1.5, 2.5, c.s), .droop: 0.3 * smooth(1, 2, c.s)]); c.smile = 0; if c.s > 2.4 && !c.ends && st[i].speed == .zero && gap(q, rig.pos) < 9 * S { performing.side *= -1; c.go(0) }
        }
    }
}
