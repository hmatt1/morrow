// What somebody does by itself, and how it answers a voice.
import Foundation

extension Beast {
    /// How far it can roll up.
    var curlMost: Double { rig.ring ? 0.12 : rig.P.long ? 0.62 : 0.88 }

    /// As small as it gets. awake: its eyes are open, and go round.
    mutating func curlUp(_ c: inout Cue, awake: Double) {
        let k = smooth(0, mix(1.3, 2.6, rig.P.heavy), c.s), u = c.round(5.3), look = awake * (smooth(2, 2.3, u) * (1 - smooth(3.9, 4.3, u))), w = c.m.wary; rig.stop()
        c.set([.crouch: k, .curl: curlMost * k * (1 - 0.3 * awake * (1 - w)), .tuck: k, .wrap: (sheets ? 0.75 : 1) * k, .flatten: mix(0.5, 1, w) * k, .raise: 0, .droop: 0.45 * (1 - awake), .wag: 0, .headUp: -0.4 * k + 0.35 * look, .nod: 0.15 * k, .look: mix(1 - k, 1, look), .over: 0, .tilt: 0]); c.shut = mix(0.97 * k, 0.12 + 0.3 * (1 - w) * (1 - look), awake); c.tremble = 0.9 * w * awake; if awake > 0.5 { c.see = rig.pos + ahead * (3 * c.S) + left * (3 * c.S * sin(c.s * 1.25)) + UP * (0.7 * c.S); c.worry = 0.5 * w } else { c.deep = 0.7 * k }
    }

    /// Once round, a yawn, and down. It breathes, turns over, and dreams, so that now and then a foot runs. Then it wakes.
    mutating func sleep(_ c: inout Cue) {
        let long = (c.p.left ?? 0) + c.p.age > 7200; c.brave = 0.85; c.smile = 0.4
        switch c.stage {
        case -1: c.go(2)
        case 0: // Who is very tired doesn't look for the best place first.
            let yawn = c.pulse(0.3, 0.8, 1.5, 2); if c.at(0.01) { performing.mark.y = rig.heading }; if !rig.P.long && c.m.tired < 0.9 && c.s > 0.6 { let u = smooth(0.6, 3.1, c.s); turn(to: performing.mark.y + performing.side * (rig.P.heavy < 0.5 ? 2 * .pi * u : 0.9 * sin(.pi * u))) }; c.set([.headUp: 0.35 * yawn - 0.3, .droop: 0.5, .raise: 0, .bend: 0.35 * performing.side, .crouch: 0.15, .nod: -0.15 * yawn, .look: 0.2]); c.open = 1.2 * yawn; c.shut = 0.35 + 0.6 * yawn; if c.s > (rig.P.long ? 2.2 : 3.6) { rig.stop(); c.go(1) }
        case 1: curlUp(&c, awake: 0); let u = c.pulse(1.2, 1.5, 1.9, 2.3); c.add(.sway, 0.6 * u); if c.s > 3.4 { c.go(2) }
        case 2: // Night is deeper than a nap: lower, slower, and on its back, if nothing worries it.
            performing.s = max(performing.s, 3.4); curlUp(&c, awake: 0); let T = long ? 47.0 : 31, u = c.round(T), dream = smooth(12, 12.5, u) * (1 - smooth(15, 15.5, u)), turn = smooth(24, 24.4, u) * (1 - smooth(25, 25.5, u)), back = long && rolls && c.m.trusting > 0.6 && c.m.wary < 0.3 ? smooth(25, 27, u) * (1 - smooth(43, 45, u)) : 0
            if back > 0 { c.set([.over: 0.72 * back, .lie: rig.P.one ? 0 : 0.55 * back, .bend: 0.35 * performing.side * back, .tilt: 0.3 * performing.side * back, .curl: curlMost * (1 - back), .tuck: 1 - back, .wrap: 0.8 * (1 - back), .flatten: 0.5 * (1 - back)]) }; c.add(.sway, 0.9 * turn); c.jab.x = 0.07 * dream * sin(c.s * 17) * max(0, sin(c.s * 2.1)); c.thrust += ahead * (0.02 * c.S * dream * sin(c.s * 23)); c.open = 0.1 * dream * c.beat(4) + (long ? 0.08 : 0); c.add(.raise, 0.3 * dream * c.beat(1.3)); if spareFoot && dream > 0.1 && back < 0.5 { c.paws = [.init(side: performing.side, at: paw(performing.side) + ahead * (0.1 * c.S * sin(c.s * 19)) + UP * (0.05 * c.S), much: 0.7 * dream)] }
            if (c.p.left ?? 99) < 7 { c.go(3) }
        default: wake(&c)
        }
    }
    /// One eye, its head, and then all of it gets longer and longer. A yawn. It shakes itself, and there it is.
    mutating func wake(_ c: inout Cue) {
        let s = c.s, up = smooth(0.8, 1.6, s), long = c.pulse(1.8, 2.7, 3.5, 4.1), shake = c.pulse(4.3, 4.5, 5, 5.4); c.brave = 0.8; rig.stop(); c.see = s > 4 ? c.p.other?.head : nil; if s < 1.9 { c.set([.crouch: 1 - 0.5 * up, .curl: curlMost * (1 - up), .tuck: 1 - 0.6 * up, .wrap: 1 - up, .headUp: 0.4 * up, .droop: 0.4, .flatten: 0.4 * (1 - up)]) } else { c.set([.pitch: rig.P.long ? 0 : 0.5 * long, .arch: rig.P.long ? 0 : -0.5 * long, .reach: 0.6 * long, .headUp: 0.7 * long + 0.3 * smooth(4, 4.5, s), .raise: max(long, 0.4), .spread: 0.6 * long, .sway: 2.2 * shake, .tall: rig.P.long ? 0.9 * long : 0, .crouch: 0.1, .bend: rig.P.long ? 0.5 * long * sin(s * 2) : 0]) }; c.jab.y = 0.3 * shake * sin(s * 25); c.shut = max(mix(1, 0.45, smooth(0.2, 0.7, s)) * (1 - smooth(4, 4.6, s)), 0.95 * long); c.open = 1.15 * c.pulse(2.4, 2.9, 3.4, 3.8); c.smile = 0.5
    }

    /// Where the sun falls it lies down flat, lets everything go, turns over after a while, and does nothing else.
    mutating func bask(_ c: inout Cue) {
        c.smile = 1; if c.stage < 1 { c.see = c.p.spot; c.set([.headUp: 0.2, .raise: 0.3, .droop: 0.2]); if c.stage < 0 { c.go(1) } else if c.p.spot.map({ walk(onto: $0, speed: 0.6 * c.k) }) ?? true, c.s > 0.5 { c.go(1) } else if c.s > 15 { c.go(1) }; return }
        rig.stop(); let k = smooth(0, 2.4, c.s), T = 26.0, u = c.round(T), turned = smooth(9, 11, u) * (1 - smooth(21, 23, u)) * (1 - c.m.wary), over = rolls ? turned : 0, out = smooth(4, 4.8, u) * (1 - smooth(6, 7, u)), one = rig.P.one
        c.set([.crouch: k, .lie: one ? 0 : 0.85 * k, .splay: 0.75 * k * (1 - over), .over: 0.72 * over, .bend: rig.P.long ? 0.3 * sin(c.s * 0.25) : 0.4 * performing.side * over, .fell: 0, .spread: 0.6 * k, .reach: 0.5 * out, .droop: 0.75 * k, .headUp: -0.5 * k, .tilt: 0.25 * k * performing.side, .flatten: 0, .raise: 0.35 * out, .wag: 0.12 * c.beat(0.2), .look: 1 - k, .curl: 0, .tuck: 0]); if !rolls && !rig.P.legless { c.add(.roll, 0.35 * performing.side * turned); if spareFoot { c.paws = [.init(side: -performing.side, at: paw(-performing.side) + left * (-performing.side * 0.3 * c.S) + ahead * (0.2 * c.S), much: turned)] } }; c.shut = 0.95 * k; c.deep = 0.9 * k; c.open = 0.5 * out; if c.each(T, 6.5) { performing.happened.append(.sigh) }; if c.ends { c.set([.headUp: 0.4, .lie: 0, .over: 0]); c.shut = 0.3 }
    }

    /// Out of the weather: there quickly and low, a shake, round, and small. From in there it looks out at it.
    mutating func shelter(_ c: inout Cue) {
        let to = c.p.spot ?? performing.home
        switch c.stage {
        case -1: c.go(2)
        case 0: c.see = to; c.set([.headUp: -0.35, .crouch: 0.3, .flatten: 0.9, .droop: 0.3, .raise: 0]); c.shut = 0.2; c.worry = 0.8; if walk(onto: to, speed: 1.5 * c.k) || c.s > 20 { c.go(1) }
        case 1: let u = c.pulse(0.2, 0.4, 1.2, 1.5); c.set([.sway: 2.4 * u, .crouch: 0.2, .headUp: 0.1]); c.jab.y = 0.35 * sin(c.s * 24) * u; c.shut = 0.8 * u; if c.s > 1.7 { if c.at(1.75) { performing.mark.y = rig.heading + .pi * 0.9 }; if turn(to: performing.mark.y) || c.s > 4 { c.go(2) } }; c.worry = 0.7
        default: if c.ends { c.set([.headUp: 0.5, .crouch: 0.5]); c.see = rig.pos + ahead * 4; return }; curlUp(&c, awake: 1 - 0.8 * smooth(20, 40, c.s)); c.worry = max(c.worry, 0.8 * (1 - smooth(15, 35, c.s))); c.tremble = max(c.tremble, 0.8 * (1 - smooth(8, 30, c.s)))
        }
    }

    /// To somewhere else, and not the straight way: it stops, smells the ground, looks round, and goes on.
    mutating func wanderOff(_ c: inout Cue) {
        let T = 6.4, u = c.round(T), stop = u > 3.6, S = c.S, to = c.p.spot ?? performing.mark, m = c.m; if c.p.spot == nil && (c.stage <= 0 || (rig.goal == nil && u < 0.1)) { let a = performing.chance.next(0, 6.28); performing.mark = performing.home + V3(sin(a), 0, cos(a)) * (3 * S) }; if c.stage <= 0 { c.go(1) }
        if !stop { c.see = rig.pos + ahead * (3 * S) + left * (1.5 * S * sin(c.s * 0.8)); c.set([.headUp: 0.15 - 0.2 * m.tired, .raise: 0.35 * m.eager, .wag: 0.15, .droop: 0.15 + 0.3 * m.tired]); if walk(onto: to, speed: mix(0.5, 0.95, m.eager) * c.k, near: 0.3) { performing.target = nil }; return }
        rig.stop(); let v = u - 3.6; if Int(c.s / T) % 2 == 0 { let k = smooth(0.1, 0.4, v) * (1 - smooth(2, 2.5, v)); c.down = k > 0.3 ? rig.pos + ahead * rig.nosing + UP * 0.03 : nil; c.jab.x = 0.07 * sin(c.s * 25) * k; c.set([.look: 1 - k, .raise: 0.2, .bend: 0.3 * sin(v * 2) * k]) } else { c.see = rig.pos + ahead * (3 * S) + left * (4 * S * sin(v * 2.1)) + UP * S; c.set([.headUp: 0.65, .tall: 0.4, .raise: 0.7]) }
    }

    /// On rock, or over roots: one foot goes ahead and feels for hold, then the rest follows. A hop over the gap.
    mutating func scramble(_ c: inout Cue) {
        let S = c.S, m = c.m, T = mix(3.6, 2.3, m.skill), u = c.round(T), feel = smooth(0, 0.25, u) * (1 - smooth(1, 1.25, u)); if c.stage <= 0 || (c.stage == 1 && c.each(T, T - 0.02)) { let a = atan2(performing.home.x - rig.pos.x, performing.home.z - rig.pos.z), far = gap(rig.pos, performing.home) > 2 * S; performing.mark = rig.pos + V3(sin(far ? a : rig.heading + performing.chance.next(-1, 1)), 0, cos(far ? a : rig.heading + performing.chance.next(-1, 1))) * (1.3 * S); if c.stage <= 0 { c.go(1) } }
        c.see = performing.mark; let pull = smooth(0.9, 1.25, u) * (1 - smooth(1.6, 2.1, u)); c.down = feel > 0.3 ? rig.pos + ahead * (rig.nosing + 0.2 * S) + UP * (0.25 * S + rig.P.headR * 0.8) : nil; c.thrust += UP * (0.12 * S * pull); c.set([.crouch: 0.55 - 0.45 * pull, .spread: 0.9, .headUp: -0.2 + 0.5 * pull, .reach: 0.7 * feel + 0.5 * pull, .pitch: rig.P.long ? 0 : 0.2 * feel - 0.6 * pull, .raise: 0.35, .wag: 0.35 * sin(c.s * 2), .roll: 0.16 * sin(c.s * 2.3) * (1.5 - m.skill)]); if u < 1.1 { if c.ends { rig.stop() } else { turn(to: atan2(performing.mark.x - rig.pos.x, performing.mark.z - rig.pos.z)) }; if spareFoot { c.paws = [.init(side: performing.side, at: paw(performing.side) + ahead * (0.45 * S * feel) + left * (performing.side * 0.12 * S) + UP * (S * (0.28 + 0.1 * sin(u * 9))), much: feel)] } else { c.thrust += ahead * (0.18 * S * feel) } } else if !c.ends { _ = walk(onto: performing.mark, speed: mix(0.6, 1.1, m.skill) * c.k); if c.each(T, 1.25) && m.skill > 0.45 && !rig.P.legless { leap(0.18 * S * (1 - 0.8 * rig.P.heavy)) } }; if c.each(T) { performing.side *= -1; performing.happened.append(.scrape) }
        // A foot slips.
        if m.skill < 0.5 { let v = c.round(T * 3), q = smooth(1.7, 1.78, v) * (1 - smooth(1.95, 2.5, v)); c.thrust -= UP * (0.14 * S * q); c.add(.roll, 0.35 * performing.side * q); c.worry = q }
    }

    /// Here, there, round, with all it has. Nobody knows why, and it doesn't either.
    mutating func hopAbout(_ c: inout Cue) {
        let S = c.S, m = c.m, h = rig.P.heavy, T = mix(0.78, 1.5, h) * mix(1.25, 0.95, m.eager), n = Int(c.s / T), u = c.round(T) / T, rest = n % 7 >= 5; c.smile = 1; if c.ends || rest { c.pant = 0.9; rig.stop(); c.set([.headUp: 0.35, .raise: 0.7, .wag: 0.8, .crouch: 0.15, .tilt: 0.2 * performing.side]); c.see = c.p.other?.head; return }; if c.stage <= 0 { c.go(1) }
        if u * T < c.dt * 1.01 { leap((rig.P.legless ? 0.1 : mix(0.7, 0.08, h)) * S * mix(0.5, 1, m.eager) * performing.chance.next(0.7, 1.15)); let far = gap(rig.pos, performing.home) > 2.2 * S, a = far ? atan2(performing.home.x - rig.pos.x, performing.home.z - rig.pos.z) : rig.heading + performing.chance.next(-1.3, 1.3); performing.mark.y = a; if n % 7 == 0 { performing.side *= -1 } }
        if performing.lift > 0 { rig.slide(c.dt * S * mix(1.3, 0.6, h)) }; rig.go(rig.pos.x, rig.pos.z, speed: 0.4, near: 0.3, face: performing.mark.y); let air = performing.lift > 0 ? 1.0 : 0
        c.set([.crouch: 0.45 * (1 - air) * smooth(0.6, 1, u), .raise: 1, .spread: 0.9 * air, .wag: 1, .headUp: 0.35 + 0.3 * air, .reach: 0.5 * air, .pitch: h > 0.55 ? -0.6 * sin(.pi * u) : rig.P.long ? 0 : -0.2 * air, .sway: 0.5, .tall: rig.P.long ? 0.9 * sin(.pi * u) : 0, .bend: rig.P.long ? 0.5 * sin(c.s * 4) : 0]); c.open = 0.5
    }

    /// Rain, and it is warm. Its face to the sky, its mouth open, a drop caught; then it jumps about, and shakes, which helps nothing.
    mutating func bathe(_ c: inout Cue) {
        let T = 13.0, u = c.round(T); c.smile = 1; if c.stage <= 0 { c.go(1) }; if u < 5 { let v = c.round(1.7), snap = smooth(1.1, 1.2, v) * (1 - smooth(1.3, 1.5, v)); rig.stop(); c.see = rig.head + UP * 4 + ahead; c.set([.headUp: 1, .nod: -0.4, .tall: 0.5, .spread: 0.7, .raise: 0.5, .tilt: 0.25 * sin(c.s * 1.3), .sway: 0.35, .wag: 0.8, .look: 0.2, .flatten: 0]); c.open = 1.1 * (1 - snap); c.shut = 0.6; c.jab.x = -0.2 * snap; if c.at(1.15) || c.at(2.85) { performing.happened.append(.bite) } } else if u < 11 { hopAbout(&c); c.add(.flatten, 0); if performing.knees > 0.24 && c.each(0.2) { performing.happened.append(.splash) } } else { let k = smooth(11, 11.3, u) * (1 - smooth(12.3, 12.7, u)); rig.stop(); c.set([.sway: 2.4 * k, .spread: 0.6, .raise: 0.5, .crouch: 0.15]); c.jab.y = 0.4 * sin(c.s * 24) * k; c.shut = 0.9 * k }
    }

    /// Water goes up there, in drops.
    mutating func splash(_ at: V3, _ much: Double) {
        performing.happened.append(.splash); let S = rig.P.S; for i in 0..<9 where puffs.count < 26 { let a = Double(i) * 0.7 + performing.chance.next(-0.3, 0.3), out = performing.chance.next(0.5, 1.4) * S.squareRoot() * much; puffs.append(Cloud(p: at, v: V3(sin(a) * out, performing.chance.next(1.3, 2.5) * S.squareRoot() * much, cos(a) * out), size: S * performing.chance.next(0.035, 0.085), life: 0.62, falls: true)) }
    }
    /// Shallow water. In with one foot first, out again, and then with all of it: it slaps the water, and jumps after the drops.
    mutating func paddle(_ c: inout Cue) {
        let S = c.S, m = c.m, at = c.p.spot ?? performing.home; c.smile = 1
        switch c.stage {
        case -1: c.go(2)
        case 0: c.see = at; c.set([.headUp: 0.1, .raise: 0.5]); if walk(onto: at, speed: 0.9 * c.k) || c.s > 12 { c.go(1) }
        case 1: // A foot, held up high; in; and out again, quickly. Is it cold?
            let d = c.pulse(0.45, 0.6, 0.75, 0.85), back = c.pulse(0.75, 0.85, 1.2, 1.6); c.see = rig.pos + ahead * (1.1 * S); c.set([.crouch: 0.1, .raise: 0.9, .headUp: 0.35, .tilt: 0.25 * performing.side, .pitch: rig.P.long ? 0 : -0.15, .flatten: back]); c.thrust -= ahead * (0.14 * S * back); if spareFoot { c.paws = [.init(side: performing.side, at: paw(performing.side) + ahead * (0.3 * S) + UP * (S * mix(0.42, 0.0, d)), much: 1 - smooth(1.3, 1.6, c.s))] } else { c.thrust += ahead * (0.15 * S * d) }; if c.at(0.6) { splash(rig.pos + ahead * (rig.P.L * 0.5 + 0.3 * S), 0.6) }; if c.s > 1.6 + m.wary { c.go(2) }
        default: let T = 8.5, u = c.round(T); if c.ends { let k = smooth(0, 0.3, 2.5 - (c.p.left ?? 0)); c.set([.sway: 2.2 * k]); return }
            if u < 3.6 { // Slap, slap.
                // All of its front goes up, and comes down flat with both feet at once.
                rig.stop(); let T1 = mix(1.15, 0.8, m.eager), a = c.round(T1) / T1, up = smooth(0, 0.4, a) * (1 - smooth(0.55, 0.68, a)), hit = smooth(0.6, 0.68, a) * (1 - smooth(0.78, 1, a)), front = rig.pos + ahead * (rig.P.L * 0.5 * rig.P.leaning + 0.35 * S)
                c.see = rig.pos + ahead * S + UP * (0.9 * S * up); c.set([.headUp: 0.1 + 0.6 * up, .pitch: rig.P.long ? 0 : 0.25 * hit - 0.75 * up, .tall: 0.8 * up, .raise: 0.9, .wag: 0.9, .crouch: 0.05 + 0.5 * hit, .sway: 0.2]); c.jab.x = 0.3 * hit; c.open = 0.5; c.shut = 0.9 * hit
                if spareFoot { c.paws = [1.0, -1].map { .init(side: $0, at: front + left * ($0 * rig.P.R * 0.6) + UP * (0.75 * S * up), much: 1) } }; if c.each(T1, 0.66 * T1) { splash(rig.P.long ? self.front : front, 1) }
            } else { let v = u - 3.6, a = performing.mark.y; if v < c.dt { performing.mark.y = rig.heading + performing.chance.next(1.5, 3) }; let far = gap(rig.pos, at) > 1.4 * S, to = far ? at : rig.pos + V3(sin(a), 0, cos(a)) * S; if c.each(0.7) { rig.go(to.x, to.z, speed: 0.95 * c.k, near: 0.1); splash(rig.pos + ahead * (0.3 * S), 0.7); if !rig.P.legless { leap(0.2 * S * (1 - 0.85 * rig.P.heavy)) } }; c.set([.headUp: 0.35, .raise: 0.9, .wag: 0.8]); c.open = 0.4 }
        }
    }
    /// Its nose to the water, small quick sips, and a drop that runs off as it looks up.
    mutating func drink(_ c: inout Cue) {
        let at = c.p.spot ?? performing.home + ahead * rig.nosing; if c.stage <= 0 { c.see = at; c.set([.headUp: 0, .raise: 0.3]); if walk(to: at, before: rig.nosing, speed: 0.8 * c.k) || c.s > 10 { c.go(1) }; return }
        let u = c.round(6), up = smooth(4.2, 4.6, u) * (1 - smooth(5.5, 5.9, u)) + (c.ends ? 1 : 0), lap = c.beat(3.1) * (1 - min(1, up)); c.down = up < 0.4 ? at + UP * 0.02 : nil; c.see = up > 0.5 ? c.p.other?.head ?? rig.pos + ahead * 4 + UP : at; c.set([.look: min(1, up), .crouch: 0.25, .headUp: 0.4 * min(1, up), .raise: 0.25, .flatten: 0.4 * c.m.wary]); c.jab.x = 0.07 * lap; c.open = 0.22 * lap; c.gulp = (u * 0.9).truncatingRemainder(dividingBy: 1); c.shut = 0.35 * (1 - min(1, up)); if c.each(1.1) && up < 0.3 { performing.happened.append(.swallow) }; if up > 0.5 { c.jab.y = 0.18 * sin(c.s * 20) * smooth(5, 5.1, u) * (1 - smooth(5.3, 5.4, u)) }
    }

    /// It sits where it can see far, tall and still. Only its head goes, slowly, from one end to the other, and stops where something was.
    mutating func lookOut(_ c: inout Cue) {
        let S = c.S; if c.stage <= 0 { if c.stage < 0 || c.p.spot.map({ walk(onto: $0, speed: 0.7 * c.k) }) ?? true || c.s > 15 { performing.mark.y = rig.heading; c.go(1) }; c.see = c.p.spot; c.set([.headUp: 0.3, .raise: 0.3]); return }; rig.stop()
        let k = smooth(0, 1.2, c.s), u = c.round(14), spot = smooth(9, 9.15, u) * (1 - smooth(12, 12.6, u)), a = performing.mark.y + mix(1.15 * sin(u / 14 * 2 * .pi), 0.7 * performing.side, spot); c.see = rig.pos + V3(sin(a) * 12, 0.9 + 0.5 * spot, cos(a) * 12) * S; c.set([.headUp: 0.85 * k + 0.2 * spot, .tall: 0.75 * k + 0.4 * spot, .pitch: rig.P.long || rig.P.leaning < 0.45 ? 0 : -0.5 * k, .crouch: 0.2 * k, .raise: 0.45 + 0.55 * spot, .droop: 0.1, .wag: 0, .flatten: 0]); c.smile = 0.3; c.shut = 0.08 * (1 - spot); c.deep = 0.4; if spot > 0.5 { c.open = 0.06 }; if c.ends { c.set([.tall: 0, .pitch: 0]) }
    }
    /// It sits before the place where somebody comes from. It lies down; something was there, it gets up and looks; it was nothing. It sighs and lies down again.
    mutating func waitFor(_ c: inout Cue) {
        let at = c.p.spot ?? performing.home + ahead * (3 * c.S); c.brave = 0.5; c.see = at + UP * (0.5 * c.S); if c.stage <= 0 { c.set([.headUp: 0.4, .raise: 0.5]); if c.stage < 0 || walk(to: at, before: rig.nosing + 0.9 * c.S, speed: 0.8 * c.k) || c.s > 15 { c.go(1) }; return }
        rig.stop(); face(at); let u = c.round(15), up = smooth(7.8, 8.1, u) * (1 - smooth(10.5, 11.6, u)), k = smooth(0, 1.5, c.s) * (1 - up), sink = smooth(3, 6.5, u) * (1 - up); c.set([.crouch: 0.85 * k, .tuck: 0.8 * k, .headUp: mix(-0.1 - 0.55 * sink, 0.9, up), .tall: 0.6 * up, .raise: up, .droop: 0.6 * k, .tilt: 0.3 * performing.side * up * c.beat(0.4), .wag: 0.7 * up * (1 - smooth(9.5, 10.5, u)), .lie: rig.P.one ? 0 : 0.3 * sink]); c.shut = 0.35 * sink; c.smile = mix(-0.35, 0.5, up); if c.each(15, 11.8) { performing.happened.append(.sigh) }; c.deep = 1.2 * smooth(11.3, 11.8, u) * (1 - smooth(12.6, 13.4, u))
    }

    /// Me? Its head goes up, and then it comes, each in its own way: straight and fast, or low, in a bow, and with a stop in the middle.
    mutating func come(_ c: inout Cue) {
        guard let o = c.p.other else { turnHead(&c); return }; let m = c.m, S = c.S, far = rig.nosing + (o.player ? 0.1 : o.large * 0.5) + 0.5 * S * m.wary; c.see = o.head; c.smile = mix(0.9, 0, m.wary)
        switch c.stage {
        case -1: c.go(1)
        case 0: let k = smooth(0, 0.2, c.s); c.set([.headUp: 0.8 * k, .raise: k, .tall: 0.5 * k, .tilt: 0.3 * performing.side * smooth(0.4, 0.6, c.s), .flatten: 0.4 * m.wary]); if c.s > 0.55 + 0.7 * m.wary { c.go(1) }
        case 1: let halt = m.wary > 0.4 && c.round(2.4) > 1.5 && !c.ends; c.set([.headUp: 0.25 - 0.45 * m.wary, .raise: 0.8 * (1 - m.wary), .wag: 1 - m.wary, .crouch: 0.45 * m.wary, .flatten: 0.9 * m.wary]); c.open = 0.35 * (1 - m.wary); if halt { rig.stop(); return }; if walk(to: o.at, before: far, speed: mix(mix(0.9, 1.75, m.eager), 0.6, m.wary) * c.k * (c.ends ? 1.3 : 1)) { c.go(2) }
        default: let k = smooth(0, 0.5, c.s), u = c.round(3); face(o.at); c.set([.headUp: 0.6 * k * (1 - 0.6 * m.wary), .tilt: 0.3 * (u < 1.5 ? 1 : -1) * k, .raise: 0.7 * (1 - m.wary), .wag: 1 - 0.7 * m.wary, .crouch: 0.3 * k + 0.25 * m.wary, .tuck: 0.3 * k, .flatten: 0.5 * m.wary]); c.open = 0.15
        }
    }
    /// It has heard you. That is all. Its head comes round, whatever on it can hear goes up, and after a moment it looks elsewhere.
    mutating func turnHead(_ c: inout Cue) {
        let long = c.p.left.map { $0 + c.p.age } ?? 4, k = smooth(0.1, 0.35, c.p.age) * (1 - smooth(long - 0.9, long - 0.2, c.p.age)), at = c.p.other?.head ?? c.p.spot ?? c.p.hand ?? rig.pos + left * 3; rig.stop(); c.see = at; let off = angle(atan2(at.x - rig.pos.x, at.z - rig.pos.z) - rig.heading); c.set([.look: k, .raise: 0.7 * k, .headUp: 0.35 * k, .tilt: 0.3 * sign(off) * k, .bend: 0.22 * clamp(off, -1.5, 1.5) * k, .wag: 0.25 * c.m.trusting * k]); if rig.P.one { c.jab.y = 0.6 * clamp(off, -1, 1) * k }; c.shut = mix(0.35 * c.m.tired, 0.05, k); c.smile = 0.3
    }

    /// It fills itself, and all of it goes into one call. Then it holds quite still and listens.
    mutating func callOut(_ c: inout Cue, sky: Bool) {
        let S = c.S, T = sky ? 6.5 : 5.2, u = c.round(T), fill = smooth(0.2, 0.9, u) * (1 - smooth(0.95, 1.1, u)), cry = smooth(0.95, 1.08, u) * (1 - smooth(sky ? 2.5 : 1.5, sky ? 3 : 1.8, u)), again = sky ? 0 : smooth(1.95, 2.05, u) * (1 - smooth(2.3, 2.6, u)), call = max(cry, again), hear = smooth(2.9, 3.2, u) * (1 - smooth(T - 0.4, T, u)), at = sky ? rig.head + UP * (6 * S) + ahead * (2.5 * S) : c.p.spot ?? rig.pos + ahead * (12 * S); if c.stage <= 0 { c.go(1) }; if !sky { face(at) }; rig.fellSide = rig.fellSide; c.see = at + (sky ? .zero : UP * (S * 1.5))
        // First it gets small and round, its head drawn in. Then all of it goes up and out, as if the call pulled it along.
        let head = sky ? 0.8 + 0.5 * call - 0.5 * fill : 0.1 + 0.95 * call - 0.9 * fill, nod = sky ? -0.35 : 0.3 * fill - 0.35 * call, pitch = rig.P.long ? 0 : sky ? 0.2 * fill - 0.3 * call : 0.25 * fill - 0.38 * call
        c.chest = 1.1 * fill + 0.55 * call; c.set([.headUp: head, .nod: nod, .tall: 0.2 + 1.0 * call, .crouch: 0.6 * fill, .pitch: pitch, .flatten: 0.9 * fill, .raise: 0.4 + 0.3 * call + 0.3 * hear, .spread: 0.6 * call, .tilt: 0.34 * performing.side * hear, .sway: sky ? 0.35 * cry : 0, .bend: sky ? 0.25 * sin(c.s * 0.9) : 0, .arch: rig.P.long ? 0 : 0.3 * fill]); c.open = 1.5 * call; c.shut = 0.9 * max(call, 0.6 * fill); c.smile = 0.5 + 0.5 * call; c.deep = 1.6 * fill; let out: Double = sky ? 0 : S * (0.26 * call - 0.16 * fill); c.thrust += UP * (0.06 * S * call); c.thrust += ahead * out; c.jab.x += 0.05 * sin(c.s * 38) * call; c.tremble = 0.7 * call
        if c.each(T, 1) || (!sky && c.each(T, 2)) { performing.happened.append(.call) }; if u > T - c.dt * 1.5 { performing.side *= -1 }
    }

    /// Somebody as large as a hill. It looks up, and up. Then it bows, as one does, waits for the answer, and bows once more.
    mutating func bowToGiant(_ c: inout Cue) {
        let S = c.S, u = c.round(9), at = c.p.spot ?? performing.home + V3(sin(rig.heading), 0, cos(rig.heading)) * (10 * S), bow = smooth(3.4, 4.4, u) * (1 - smooth(5.6, 6.8, u)), up = smooth(0.3, 2.2, u) * (1 - bow); face(at); rig.stop(); c.see = V3(at.x, rig.pos.y + S * mix(1.5, 12, up), at.z); c.set([.headUp: 1.1 * up, .nod: -0.3 * up + 0.3 * bow, .tall: 0.5 * up, .pitch: rig.P.long ? 0 : 0.62 * bow - 0.15 * up, .reach: 0.5 * bow, .crouch: 0.4 * bow + 0.1, .flatten: 0.5 * bow, .raise: 0.5 * up, .wag: 0, .spread: 0.5 * bow, .look: 1 - bow]); if bow > 0.4 { c.down = rig.pos + ahead * rig.nosing + UP * (0.15 * S) }; c.shut = 0.8 * bow; c.open = 0.25 * up; c.smile = 0.4; c.deep = 0.6
    }

    /// It waits for the gust, low. Who has something that holds air leaps, and the wind has it; where that lets it down it looks as if it had meant to go there.
    /// Who hasn't leans into the wind until that is strong enough, and then goes with it in one long leap and runs on.
    mutating func withTheWind(_ c: inout Cue) {
        let S = c.S, h = rig.P.heavy, to = c.p.spot.map { way(rig.pos, $0) } ?? V3(sin(performing.mark.y), 0, cos(performing.mark.y)), air = airy ? mix(2.1, 1.1, h) : mix(0.62, 0.45, h); if c.stage <= 0 { performing.mark.y = rig.heading; c.go(1) }; c.smile = 1
        switch c.stage {
        case ...1 where !airy: // Against it: low, leaning far into it, everything on it blown back, and it gives a little again and again.
            turn(to: atan2(-to.x, -to.z) + 0.5 * performing.side); let k = smooth(0.2, 0.9, c.s), gust = 0.5 + 0.5 * sin(c.s * 2.3) + 0.2 * sin(c.s * 5.1); c.see = rig.pos - to * (4 * S); c.lean = to * (-0.3 * S * k * (0.6 + 0.4 * gust)); c.set([.crouch: 0.45 * k, .pitch: rig.P.long ? 0 : 0.25 * k, .headUp: -0.2 * k, .flatten: 1 * k, .raise: 0, .spread: 0.5 * k, .reach: 0.25 * k, .roll: 0.1 * sin(c.s * 4.7) * k, .droop: 0]); c.shut = 0.5 * k; if c.s > 4 { c.go(c.ends ? 4 : 5) }
        case ...1: turn(to: atan2(to.x, to.z)); let k = smooth(0.3, 1, c.s); c.see = rig.pos + to * (4 * S) + UP * S; c.set([.crouch: 0.6 * k, .headUp: 0.4, .raise: 0.8, .spread: 0.4 * k, .sway: 0.4 * k, .pitch: 0.15 * k]); c.shut = 0.3; if c.s > 1.5 { c.go(c.ends ? 3 : 2) }
        case 5: let there = turn(to: atan2(to.x, to.z)); c.see = rig.pos + to * (4 * S); c.set([.crouch: 0.55, .pitch: rig.P.long ? 0 : 0.2, .headUp: 0.2, .raise: 0.4, .sway: 0.5]); if (there && c.s > 0.5) || c.s > 2.5 { c.go(2) }
        case 2 where !airy: bound(&c, c.s, in: air, far: 2.1, high: 0.42); if c.s >= air { performing.tries += 1; c.go(performing.tries % 3 == 0 ? 3 : 6) }
        case 6: rig.slide(c.dt * S * 2.4 * (1 - 0.5 * h)); c.set([.headUp: 0.1, .flatten: 0.5, .crouch: 0.3, .wag: 0.5]); c.open = 0.4; c.see = rig.pos + ahead * (4 * S); if c.s > 0.4 { c.go(2) }
        case 2: let v = c.s / air; c.afloat = S * mix(1.5, 0.45, h) * sin(.pi * clamp(v)) * (1 + 0.1 * sin(c.s * 5)); rig.slide(c.dt * S * mix(2.2, 1.6, h) * sin(.pi * clamp(v * 0.9 + 0.05))); sailing(&c, 1, tilt: sin(c.s * 2.6)); c.add(.pitch, 0.35 * smooth(0.5, 1, v) - 0.3 * (1 - smooth(0, 0.4, v))); c.open = 0.5; if v >= 1 { performing.knees = 0.6; performing.happened.append(.thump); c.go(3) }
        default: c.set([.headUp: 0.5, .raise: 0.9, .wag: 0.9, .tall: 0.3]); if c.s < 0.5 { rig.slide(c.dt * S * 0.9 * (1 - c.s / 0.5)); c.add(.pitch, 0.3) }; c.see = c.p.other?.head; c.add(.sway, 1.6 * c.pulse(0.7, 0.9, 1.3, 1.6)); if c.s > 2 && !c.ends { performing.mark.y += gap(rig.pos, performing.home) > 3 * S ? .pi : 0.3; c.go(1) }
        }
    }
    /// Up, in circles that grow, its wings beating as it climbs and still as it glides. When the time is over it has gone where it wanted, and comes down there.
    /// Without anything that holds air nobody flies: it runs there, in long leaps with the wind.
    mutating func soar(_ c: inout Cue) {
        let S = c.S, left = c.p.left ?? 99, high = S * 2.6; if !airy { leapAlong(&c); return }; c.smile = 0.9
        switch c.stage {
        case -1: c.go(1)
        case 0: let k = smooth(0.2, 0.9, c.s); c.see = rig.head + UP * (3 * S) + ahead * (2 * S); c.set([.crouch: 0.65 * k, .headUp: 0.6, .raise: 0.9, .spread: 0.5 * k, .fly: 0.25 * k * c.beat(1.6)]); if c.s > 1.5 { c.go(1) }
        case 1: let u = smooth(0, 5, c.s), turns = clamp(rig.turning * 0.9, -1, 1); c.afloat = high * u * (1 + 0.1 * sin(c.s * 1.1)); sailing(&c, 1, tilt: turns); let to = c.p.spot, a = c.s * 0.5; if c.each(0.5, 0.01) { let p = (to ?? performing.home) + V3(sin(a), 0, cos(a)) * (2.6 * S); rig.go(p.x, p.z, speed: 1.3, near: 0.2) }; c.add(.pitch, -0.45 * (1 - u) + 0.1 * sin(c.s * 0.8)); if left < 5 { c.go(2) }
        case 2: if c.s < c.dt * 1.5 { performing.mark.y = performing.lift }; let u = smooth(0, 3.2, c.s); c.afloat = performing.mark.y * (1 - u); sailing(&c, 1 - 0.3 * u, tilt: 0.3 * sin(c.s)); c.flight = 1 - smooth(0.6, 0.95, u); c.add(.pitch, 0.25 * (1 - u) - 0.45 * smooth(0.6, 0.95, u)); if let p = c.p.spot { _ = walk(onto: p, speed: 1.1) }; if u >= 1 { performing.knees = 0.5; performing.happened.append(.thump); c.go(3) }
        default: c.set([.headUp: 0.5, .raise: 0.6, .sway: 1.4 * c.pulse(0.6, 0.8, 1.2, 1.5)])
        }
    }
    /// There in long leaps, one after another, and a few steps in between.
    private mutating func leapAlong(_ c: inout Cue) {
        let S = c.S, air = mix(0.62, 0.45, rig.P.heavy), to = c.p.spot ?? performing.home + V3(sin(performing.mark.y), 0, cos(performing.mark.y)) * (6 * S), near = gap(rig.pos, to) < 2 * S; if c.stage <= 0 { performing.mark.y = rig.heading; c.go(1) }; c.smile = 1
        switch c.stage {
        case ...1: c.see = to; c.set([.headUp: 0.15, .flatten: 0.4, .raise: 0.2, .wag: 0.4]); c.open = 0.4; if near { performing.mark.y += .pi; if walk(onto: to, speed: 0.9) || c.s > 4 { c.go(3) }; return }; _ = walk(onto: to, speed: 1.6, near: 0.4); if c.s > 0.9 && abs(angle(atan2(to.x - rig.pos.x, to.z - rig.pos.z) - rig.heading)) < 0.6 { c.go(2) }
        case 2: bound(&c, c.s, in: air, far: 1.9, high: 0.45); if c.s >= air { c.go(1) }
        default: c.pant = 0.7; c.set([.headUp: 0.5, .raise: 0.6, .wag: 0.6]); c.see = rig.pos + ahead * (4 * S) + UP * S; if c.p.spot == nil && c.s > 2.5 { c.go(1) }
        }
    }

    /// Something happens out there: wind, lights, a door. It looks at that, tall and still, and then from there to you.
    mutating func marvel(_ c: inout Cue) {
        let k = smooth(0, 0.5, c.s), w = c.m.wary, u = c.round(5), you = smooth(3.4, 3.6, u) * (1 - smooth(4.4, 4.7, u)); c.see = you > 0.5 ? c.p.other?.head : c.p.spot ?? c.p.other?.head; if let s = c.p.spot, c.s < 2 { face(s) }; c.set([.headUp: 0.6 * k * (1 - w), .tall: 0.5 * k * (1 - w), .raise: 0.8 * k, .tilt: 0.25 * performing.side * k, .crouch: 0.35 * w, .flatten: 0.5 * w, .wag: 0.4 * you]); c.open = 0.18 * k; c.shut = 0
    }
}
