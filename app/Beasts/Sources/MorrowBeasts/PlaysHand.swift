// What your hand does to somebody. Nobody ever sees the hand: one sees that it is there by what the creature does. `Performance.hand` is where the
// finger is, or the food, the spoon, the brush.
import Foundation

extension Beast {
    /// Where the hand is. If nobody says, before its face on the side of whoever it is.
    private func hand(_ c: Cue) -> V3 { (performing.held.held && performing.held.id == c.p.thing ? performing.held.at : nil) ?? c.p.hand ?? performing.hands.palm ?? front + (c.p.other.map { way(rig.pos, $0.at) } ?? ahead) * (0.3 * c.S) }

    /// It leans into the finger wherever that is, and follows when it goes. Who is wary shrinks first, and only bit by bit lets it happen.
    mutating func cuddle(_ c: inout Cue, _ who: Manner? = nil, for seconds: Double? = nil) {
        let S = c.S, m = who ?? c.m, h = hand(c), patience = 9 * max(0, m.wary - 0.25), w = smooth(patience * 0.5, patience + 1.2, seconds ?? performing.total), to = way(rig.mid, h), side = dot(to, left), high = clamp((h.y - rig.mid.y) / (0.6 * S)), atHead = smooth(1.3, 0.5, length(h - rig.head) / (rig.P.headR + 0.5 * S)), shy = 1 - w, slow = sin(c.s * 1.5); c.brave = 0.3 + 0.5 * w
        // Not yet sure: away from it, low, one eye on it.
        c.lean = to * (S * (0.17 * w - 0.16 * shy * m.wary)); c.set([.crouch: 0.3 * w + 0.55 * shy * m.wary, .tuck: 0.35 * w * m.trusting, .flatten: 0.9 * shy * m.wary, .raise: 0.15 * w, .wag: 0.45 * w * m.trusting, .droop: 0.25 * w, .tall: 0.35 * w * high, .arch: 0.28 * w * high * (1 - atHead) * (rig.P.long ? 0 : 1), .headUp: 0.2 * w + 0.35 * w * high * atHead - 0.4 * shy * m.wary, .tilt: -0.4 * side * w * atHead + 0.1 * slow * w, .bend: 0.35 * side * w * (1 - atHead), .roll: 0.16 * side * w])
        c.see = atHead > 0.5 && w > 0.5 ? nil : h; c.tremble = 0.7 * shy * m.wary; c.shut = mix(0, 0.96 + 0.1 * slow, w); c.smile = mix(-0.4, 1, w); c.deep = 0.5 * w; c.worry = 0.8 * shy * m.wary
        // It rubs its head along the finger, and with its feet it treads.
        if atHead > 0.3 { c.nose = w > 0.5 && !rig.P.one ? h - UP * (rig.P.headR * 0.5) : nil; c.jab = V3(0.1 * sin(c.s * 2.3), 0.28 * sin(c.s * 1.7), 0.2 * sin(c.s * 1.7 + 0.8)) * w }
        if spareFoot && m.trusting > 0.45 && w > 0.9 && c.s > 3 { c.paws = [1.0, -1].map { s in let u = max(0, sin(c.s * 3.4 + (s > 0 ? 0 : .pi))); return .init(side: s, at: paw(s) + UP * (0.13 * S * u) + ahead * (0.05 * S * u), much: 0.9) } }
        // Was that all? It nudges the hand.
        if c.p.hand == nil && c.p.other != nil { let u = c.round(2.6), n = smooth(1.3, 1.45, u) * (1 - smooth(1.55, 1.9, u)) * w; c.thrust += to * (n * S * 0.16); c.jab.x -= 0.3 * n; c.see = c.p.other?.head; c.shut = 0.25 * w; if u > 2 { c.add(.tilt, 0.25) } }
        if c.ends { let k = smooth(2.5, 0.8, c.p.left ?? 0); c.shut = mix(c.shut ?? 0, 0.1, k); c.see = c.p.other?.head }
    }
    /// Where one of its front feet stands.
    func paw(_ s: Double) -> V3 { let j = rig.spare(s), p = j.map { rig.legs[$0].w } ?? rig.pos; return p }

    /// It doesn't want that. It flinches, turns away, and looks back over its shoulder.
    mutating func turnAway(_ c: inout Cue) {
        let S = c.S, h = hand(c), from = way(h, rig.mid), f = c.pulse(0, 0.08, 0.3, 0.9); c.brave = 0.4; c.tremble = 0.5 * c.m.wary; if c.stage < 1 { if c.at(0.02) && c.m.wary > 0.5 { leap(0.1 * S * (1 - rig.P.heavy)) }; if c.s < 0.35 { back(c.dt * S * 1.4 * (0.4 + c.m.wary)) }; c.lean = from * (S * 0.2); c.thrust += from * (f * S * 0.12); c.see = h; c.set([.crouch: 0.5, .flatten: 1, .headUp: -0.25, .raise: 0]); c.shut = f; c.worry = 1; if c.s > 0.8 { c.go(1) }; return }
        // A little way off, with its back to it.
        let u = c.round(4.4), peek = smooth(2.5, 2.8, u) * (1 - smooth(3.6, 3.9, u)), off = atan2(from.x, from.z) + 0.5 * performing.side; if c.s < 3, gap(rig.pos, performing.home) < 0.9 * S { _ = walk(onto: performing.home + from * S, facing: off, speed: 0.7) } else { turn(to: off) }
        c.lean = from * (S * 0.08); c.set([.away: -performing.side * 0.35 * (1 - peek) * (rig.P.one ? 1 : 0.6), .crouch: 0.4 + 0.2 * c.m.wary, .flatten: 0.85, .headUp: -0.25 + 0.3 * peek, .look: peek, .droop: 0.5, .wag: 0]); c.see = c.p.other?.head ?? h; c.smile = -0.5; c.worry = 0.6
    }

    /// Held against somebody: small, its face hidden in them. The shaking gets less, and it breathes slowly.
    mutating func holdClose(_ c: inout Cue) {
        let S = c.S, to = c.p.other.map { way(rig.pos, $0.at) } ?? ahead, k = smooth(0, 1.6, c.s), calm = smooth(4, 26, performing.total), u = c.round(9), peek = smooth(6, 6.6, u) * (1 - smooth(8, 8.5, u)) * calm; if c.p.other != nil && !rig.P.long { turn(to: atan2(to.x, to.z)) }; c.brave = 0.4 + 0.5 * calm
        c.lean = to * (S * 0.2 * k); c.set([.crouch: 0.85 * k, .tuck: 0.9 * k, .curl: 0.22 * k * (rig.P.long ? 2.6 : 1), .wrap: 0.6 * k, .flatten: 0.5 * (1 - calm), .headUp: mix(-0.35, 0.5, peek) * k, .nod: 0.35 * k * (1 - peek), .tilt: 0.3 * performing.side * k, .look: peek, .droop: 0.35, .raise: 0]); c.see = c.p.other?.head; c.tremble = 1.6 * (1 - calm) * max(0.2, c.m.wary); c.shut = mix(0.9, 0.2, peek) * k; c.deep = 0.7 * calm; c.smile = mix(0, 0.7, calm)
        if c.each(6.5, 5) { c.thrust += to * (0.06 * S) }; if c.ends { c.set([.headUp: 0.4, .look: 1, .nod: 0]); c.shut = 0.15 }
    }

    /// Something soft comes down over it. It looks up at it, wriggles until its head is out, and sinks into it.
    mutating func wrapUp(_ c: inout Cue, _ st: inout [Stuff]) {
        let i = thing(c, st).flatMap { st[$0].cloth != nil ? $0 : nil }, S = c.S, warm = smooth(2, 14, performing.total); c.brave = 0.5 + 0.3 * warm; c.tremble = 1.3 * (1 - warm) * max(0.3, c.m.wary)
        switch c.stage {
        case -1: if let i, wears != st[i].id { drape(i, &st); performing.cape!.on = 0.999 }; c.go(2)
        case 0: if let i, wears == st[i].id, performing.cape!.on >= 1 { c.go(2); return } /* it has it on already */; rig.stop(); let u = smooth(0, 1.3, c.s); if let i, wears != st[i].id { drape(i, &st) }; c.see = rig.mid + (rig.P.leaning < 0.45 ? ahead * S : UP * (2 * S)); c.set([.headUp: 0.5 * (1 - u), .crouch: 0.15 + 0.3 * u, .flatten: 0.5 * u, .raise: 0]); if c.s > (i == nil ? 1.3 : 2.1) { c.go(1) }
        case 1: let u = c.pulse(0.2, 0.4, 1.1, 1.5); c.set([.crouch: 0.6, .tuck: 0.5, .sway: 1.6 * u, .headUp: 0.1 + 0.4 * u, .flatten: 1, .raise: 0]); c.jab.y = 0.35 * sin(c.s * 11) * u; c.shut = 0.6 * u; c.see = c.p.other?.head; if c.s > 1.7 { c.go(2) }
        default: let u = c.round(8), up = smooth(4.6, 5.2, u) * (1 - smooth(7, 7.6, u)); c.set([.crouch: 0.95, .tuck: 1, .lie: rig.P.one || rig.P.long ? 0 : 0.5 * smooth(0, 1.5, c.s), .curl: 0.18 * (rig.P.long ? 2.2 : 1), .wrap: 0.3, .headUp: mix(-0.05, 0.4, up), .tilt: 0.2 * performing.side * up, .look: up, .flatten: 1, .droop: 0.4, .raise: 0]); c.see = c.p.other?.head; c.shut = mix(mix(0.3, 0.85, warm), 0.15, up); c.smile = 0.5 + 0.4 * warm; c.deep = 0.5 * warm; let w = smooth(3, 3.3, u) * (1 - smooth(3.7, 4, u)); c.add(.sway, 0.8 * w)
        }
    }

    /// It has got out of its blanket (`shakeOff` does that first). A last shake from its rump, a long stretch, and a look at what lies there.
    mutating func outOfIt(_ c: inout Cue, _ st: [Stuff]) {
        rig.stop(); let m = c.m, u = c.pulse(0.05, 0.2, 0.45, 0.7), long = c.pulse(0.7, 1.3, 1.7, 2.3) * (1 - 0.6 * m.tired), look = smooth(2.1, 2.5, c.s), it = thing(c, st).map { st[$0].at }; c.brave = 0.5; c.smile = 0.4; c.see = look > 0.2 ? it : nil
        let bows = rig.P.one || rig.P.long ? 0 : 0.5 * long, head = mix(0.25 + 0.3 * long, -0.1, look); c.set([.sway: 1.1 * u, .flatten: 0.4 * u, .pitch: bows, .reach: 0.5 * long, .arch: -0.3 * long, .headUp: head, .crouch: 0.1]); c.set([.tall: rig.P.one ? 0.5 * long : 0, .raise: 0.35 * (1 - u), .spread: 0.3 * long, .wag: 0.3 * look, .tilt: 0.2 * look * performing.side]); c.shut = 0.7 * max(u, long); c.open = 0.35 * long
    }

    /// A hand has just done something: laid something down, thrown it, taken it. Eyes first, then ears and head, then all of it. A look at whoever that was, and back again; and that may be all.
    mutating func lookUp(_ c: inout Cue, _ st: [Stuff]) {
        rig.stop(); let S = c.S, m = c.m, at = thing(c, st).map { st[$0].at } ?? c.p.spot ?? c.p.hand ?? c.p.other?.head ?? front + ahead * (2 * S) + UP * (0.3 * S), who = c.p.other?.head, asks = who != nil && c.s > 1.7 && c.s < 2.7
        // How much of it joins in: of somebody tired only eyes and head.
        let ears = smooth(0.08, 0.25, c.s), up = smooth(0.15, 0.5, c.s), rises = smooth(0.4, 0.9, c.s) * (1 - 0.85 * m.tired), shy = m.wary, far = gap(at, rig.pos), glad = m.eager * (1 - shy); c.brave = 0.5; c.see = asks ? who : at; if c.s > 0.5, m.tired < 0.6, !asks { face(at) }
        let high = (0.2 + 0.45 * up) * (1 - 0.5 * m.tired) * (1 - 0.4 * shy), asked = 0.35 * performing.side * smooth(1, 1.3, c.s) * (1 - shy), wags = 0.6 * glad * smooth(0.9, 1.2, c.s)
        c.set([.look: 1, .headUp: high, .tall: 0.5 * rises * (1 - shy), .crouch: 0.45 * shy * rises, .tilt: asked, .wag: wags]); c.set([.raise: ears * (1 - 0.6 * shy), .flatten: 0.5 * shy * ears, .droop: 0, .curl: 0, .lie: 0, .nod: 0])
        let to = way(rig.pos, at); let leans = 0.16 * rises * (glad - 0.8 * shy) * smooth(4 * S + 3, 0.5 * S, far); c.lean = to * (S * leans); c.shut = 0.35 * m.tired; c.smile = 0.35 * glad
    }

    /// Something is taken from it. It holds on for a moment, and looks after it with what it still has in its mouth; then it stretches after it, and hopes. Who is wary shrinks back instead.
    mutating func robbed(_ c: inout Cue, _ st: [Stuff]) {
        rig.stop(); let S = c.S, m = c.m, at = thing(c, st).map { st[$0].at } ?? c.p.hand ?? c.p.other?.head ?? front + ahead * S, to = way(rig.pos, at), held = c.pulse(0, 0.06, 0.3, 0.45), after = smooth(0.4, 0.8, c.s), shy = m.wary, chews = c.pulse(0.6, 0.7, 1.6, 1.8); c.brave = 0.5; c.see = c.s > 2.2 && c.s < 3 ? c.p.other?.head ?? at : at; if c.s > 0.6, m.tired < 0.7 { face(at) }
        let far = 0.16 * after * (1 - 1.6 * shy) * (1 - 0.6 * m.tired); c.thrust += to * (S * (0.1 * held + far)); c.jab.y = 0.2 * sin(c.s * 30) * held; c.worry = 0.8 * after; c.smile = -0.5 * after; c.open = max(0.12 * held, 0.16 * chews * c.beat(3))
        let open = after * (1 - shy), low = after * shy, hopes = 0.25 * m.eager * smooth(2, 2.5, c.s), asks = 0.3 * performing.side * smooth(1.6, 2, c.s)
        c.set([.look: 1, .headUp: 0.15 + 0.4 * open, .tall: 0.45 * open * (1 - m.tired), .crouch: 0.2 * held + 0.5 * low]); c.set([.raise: 0.7 * held + 0.5 * open, .flatten: 0.6 * low, .droop: 0.35 * after, .wag: hopes, .tilt: asks])
    }

    /// From the hand. It smells it, takes a bite so carefully that nobody is hurt, and chews. Who is wary stretches as far as it gets with its feet where they are, and is back with it at once.
    mutating func feed(_ c: inout Cue, _ st: inout [Stuff]) {
        let S = c.S, m = c.m, h = hand(c), i = thing(c, st), to = way(rig.pos, h), T = 2.7 / c.k, u = c.round(T) / T; if let i, st[i].finger == nil { st[i].at = h; st[i].held = true }; c.brave = 0.75; c.see = h; let most = min(S * (0.16 + 0.24 * m.wary), max(0, dot(h - front + performing.thrust, to) - (i.map { st[$0].size } ?? 0) * 0.7)), bite = h
        if 1...3 ~= c.stage, let i, st[i].finger != nil, gap(h, rig.pos) - rig.foremost > 0.75 * S { c.go(c.stage == 2 ? 5 : 0); return }
        switch c.stage {
        case 5: // It has been taken back, in the middle of a bite.
            robbed(&c, st); if c.s > 1.5 { c.go(0) }
        case -1: c.go(2)
        case 0: c.set([.headUp: 0.35, .raise: 0.8 * m.eager, .flatten: 0.7 * m.wary, .crouch: 0.35 * m.wary]); c.jab.x = -0.08 * c.beat(3.4); if c.s > 0.6 + m.wary, walk(to: h, before: gap(rig.pos, front) * (m.wary > 0.5 ? 1.15 : 0.95) + 0.16 * S, speed: mix(0.5, 1.1, m.eager) * c.k) || c.s > 9 { c.go(1) }
        case 1: c.nose = bite; c.thrust += to * most; c.jab.x = 0.07 * sin(c.s * 25); c.set([.headUp: 0, .flatten: 0.7 * m.wary, .crouch: 0.3 * m.wary, .raise: 0.4 * m.eager]); if c.s > 0.8 + 1.4 * m.wary { c.go(2) }
        case 2:
            let near = smooth(0, 0.2, u) * (1 - smooth(0.3, 0.42, u)), chew = smooth(0.4, 0.48, u) * (1 - smooth(0.8, 0.86, u)); c.nose = near > 0.1 ? bite : nil; c.thrust += to * (most * mix(1 - 0.5 * m.wary, 1, near) * (near > 0.1 ? 1 : m.wary < 0.5 ? 0.2 : -0.3)) /* between two bites its head is up, and one sees its face */
            if c.each(T, 0.27 * T) { performing.happened.append(.bite); if let i { st[i].much = max(0, st[i].much - T / max(T, min(40, c.p.left ?? 16) - 1.5)) } }; if c.each(T, 0.84 * T) { performing.happened.append(.swallow) }; if chew > 0.5 && c.each(0.3) { performing.happened.append(.chew) }
            c.open = max(0.6 * smooth(0.1, 0.2, u) * (1 - smooth(0.26, 0.31, u)), chew * (0.1 + 0.18 * max(0, sin(c.s * 21)))); c.jab.x = 0.11 * chew * sin(c.s * 21) - 0.15 * near; c.jab.z = 0.08 * chew * sin(c.s * 10.5); if u > 0.78 { c.gulp = (u - 0.78) / 0.22 }; if chew > 0.5 { c.see = c.p.other?.head }
            c.set([.headUp: 0.15, .flatten: 0.7 * m.wary, .crouch: 0.15 + 0.3 * m.wary, .tuck: 0.25 * m.trusting, .raise: 0.4 * m.eager, .wag: 0.7 * m.eager * m.trusting]); c.shut = 0.45 * chew * m.trusting; if !hasMouth { c.add(.sway, 0.8 * near) }; if let i, st[i].much <= 0.01 || (c.ends && u < 0.05) { st[i].much = 0; c.go(3) } else if i == nil && c.ends && u < 0.05 { c.go(3) }
        default: // It looks whether there is more, licks the hand, and looks up.
            let lick = c.beat(1.7); if m.wary < 0.5 && c.s < 2.2 { c.nose = h; c.jab.x = -0.2 * lick; c.open = 0.25 * lick; c.thrust += to * (most * 0.8) }; c.see = c.s < 2.2 ? h : c.p.other?.head; c.set([.headUp: 0.3, .wag: 0.8 * m.trusting, .tilt: 0.25 * smooth(2.2, 2.6, c.s), .raise: 0.4]); c.smile = 0.9
        }
    }
    /// It is full, or doesn't trust it. All of it turns away, shoulder first, its mouth shut, and it looks back once whether that is still there. If the hand stays, it pushes that away.
    mutating func refuse(_ c: inout Cue, _ st: inout [Stuff]) {
        let h = hand(c), S = c.S, to = way(rig.pos, h), u = c.round(5.2), smells = smooth(0, 0.15, c.s) * (1 - smooth(0.5, 0.7, c.s)), back = c.s > 2 ? smooth(3, 3.3, u) * (1 - smooth(4, 4.3, u)) : 0, away = smooth(0.6, 1.1, c.s) * (1 - 0.75 * back), nudge = c.s > 2 ? smooth(4.4, 4.55, u) * (1 - smooth(4.6, 4.9, u)) : 0; if c.stage < 1 { performing.mark.y = atan2(to.x, to.z); c.go(1) }
        if let i = thing(c, st), st[i].finger == nil { st[i].at = h + to * (0.12 * S * nudge); st[i].held = true }; let s = performing.side; if performing.total > 0.6 { turn(to: performing.mark.y + 1.25 * s) }
        c.brave = 0.6; c.see = smells > 0.1 || back > 0.3 ? h : nil; c.jab.x = 0.06 * sin(c.s * 24) * smells - 0.12 * away; c.jab.y = 0.35 * s * away * (1 - nudge) - 0.9 * s * nudge; c.lean = to * (-0.16 * S * away)
        c.set([.look: max(smells, back), .away: 0.35 * s * away * (rig.P.one ? 1 : 0.6), .bend: 0.3 * s * away, .headUp: 0.25 * away, .flatten: 0.9 * away, .crouch: 0.15 + 0.25 * c.m.wary, .raise: 0, .droop: 0.45, .wag: 0]); c.thrust -= ahead * (0.05 * S * away); c.open = 0; c.smile = -0.9; c.worry = 0.4; c.shut = 0.35 * away * (1 - back)
    }

    /// Too weak for a bowl. It lies; its head comes up to the spoon, it drinks, one sees it go down, and its head sinks again.
    mutating func spoon(_ c: inout Cue) {
        let T = 4.6, u = c.round(T), h = hand(c), up = smooth(0.1, 1.1, u) * (1 - smooth(2.9, 4, u)) * (1 - 0.25 * c.m.tired), sip = smooth(0.95, 1.2, u) * (1 - smooth(1.7, 1.9, u)), better = smooth(0, 40, performing.total); c.brave = 0.35 + 0.4 * better
        c.set([.crouch: rig.P.long ? mix(1, 0.72, up) : 1, .tuck: 0.9, .curl: 0, .lie: rig.P.one ? 0 : mix(0.9, 0.45, better), .headUp: mix(-0.75, -0.15, up), .nod: 0.15 * (1 - up) - 0.12 * smooth(1.9, 2.3, u) * (1 - smooth(2.6, 2.9, u)), .droop: 0.9 - 0.4 * better, .raise: 0, .wag: 0.25 * better, .look: 0.45]); let spoon = V3(h.x, min(h.y, rig.pos.y + rig.P.headR * 1.2 + 0.3 * c.S), h.z); if up > 0.3 { c.nose = spoon }; c.thrust += way(rig.pos, h) * (0.06 * c.S * up); c.jab.x = 0.07 * sin(c.s * 15) * sip
        // Its eyes follow the spoon, and its head isn't thrown back for that.
        c.see = u < 2 || c.p.other == nil ? spoon : lerp(spoon, c.p.other!.head, 0.35); c.open = 0.35 * sip * (0.6 + 0.4 * sin(c.s * 15)); c.shut = mix(0.65, 0.2, up) + 0.3 * smooth(1.9, 2.1, u) * (1 - smooth(2.6, 2.8, u)); c.gulp = u > 1.9 && u < 3 ? (u - 1.9) / 1.1 : nil; if c.each(T, 1.95) { performing.happened.append(.swallow) }; c.smile = 0.1 + 0.4 * better
    }

    /// It smells it, and knows. Then it is down, and then comes the face: everything shut, tongue out, and a shudder from front to back.
    mutating func medicine(_ c: inout Cue) {
        let S = c.S, h = hand(c), from = way(h, rig.mid); c.see = h; c.brave = 0.5
        switch c.stage {
        case -1: c.go(4)
        case 0: c.nose = c.s < 0.8 ? h : nil; c.jab.x = 0.07 * sin(c.s * 25) * (1 - smooth(0.6, 0.8, c.s)); let no = smooth(0.8, 1.1, c.s); c.jab.y = 0.5 * performing.side * no; c.lean = from * (0.2 * S * no); c.set([.flatten: 0.8 * no, .crouch: 0.3 * no, .headUp: -0.15 * no]); c.shut = 0.4 * no; c.smile = -0.8; c.worry = no; if c.s > 1.7 + c.m.wary { c.go(1) }
        case 1: c.nose = h; c.lean = from * (0.05 * S); c.open = 0.8 * c.pulse(0.3, 0.6, 1.1, 1.25); c.shut = 0.9 * smooth(0.2, 0.5, c.s); c.set([.flatten: 0.9, .crouch: 0.3, .headUp: 0.25]); if c.s > 1.2 { c.go(2) }
        case 2: c.set([.headUp: 0.6, .nod: -0.2, .flatten: 0.9, .crouch: 0.3]); c.gulp = min(1, c.s / 0.8); c.shut = 0.95; c.open = 0; if c.at(0.1) { performing.happened.append(.swallow) }; if c.s > 0.9 { c.go(3) }
        case 3: // Ugh.
            let k = smooth(0, 0.12, c.s), q = c.pulse(0.35, 0.5, 1.5, 1.9); c.set([.headUp: -0.45, .nod: 0.25, .flatten: 1, .crouch: 0.45, .arch: rig.P.long ? 0 : 0.5 * k, .sway: 2.2 * q, .raise: 0]); c.jab.y = 0.5 * sin(c.s * 23) * q; c.jab.z = 0.35 * sin(c.s * 23 + 1) * q; c.open = 1.1 * k * (1 - 0.5 * q); c.shut = 1; c.smile = -1; c.tremble = 1.5 * q; if c.s > 2.1 { c.go(4) }
        default: // And you gave it that. It licks the taste away.
            let u = c.round(3.4); c.see = c.p.other?.head; c.set([.headUp: -0.35, .flatten: 0.6 * (1 - smooth(4, 9, c.s)), .crouch: 0.35, .tilt: -0.2 * performing.side, .droop: 0.6]); c.open = 0.4 * smooth(0.3, 0.45, u) * (1 - smooth(0.55, 0.7, u)) + 0.4 * smooth(0.9, 1.05, u) * (1 - smooth(1.15, 1.3, u)); c.shut = 0.3; c.smile = mix(-0.9, 0.1, smooth(4, 10, c.s)); c.worry = 1 - smooth(3, 8, c.s); let f = smooth(1.9, 2, u) * (1 - smooth(2.3, 2.5, u)) * (1 - smooth(6, 12, c.s)); c.add(.sway, 1.2 * f)
        }
    }

    /// Long strokes from its neck to its rump. Its back comes up under the brush, all of it goes along, and after some it turns its other side to it.
    mutating func brush(_ c: inout Cue) {
        let S = c.S, m = c.m, T = 1.9, u = c.round(T) / T, w = smooth(6 * max(0, m.wary - 0.3), 6 * max(0, m.wary - 0.3) + 2, performing.total), s = performing.side, along = c.p.hand.map { clamp(0.5 - dot($0 - rig.mid, ahead) / max(0.1, rig.P.L)) } ?? smooth(0.05, 0.75, u), on = c.p.hand == nil ? smooth(0, 0.1, u) * (1 - smooth(0.75, 0.9, u)) : 1; c.brave = 0.3 + 0.5 * w; if c.stage < 1 { performing.mark.y = rig.heading; c.go(1) }
        c.lean = left * (s * 0.14 * S * w * on) + ahead * (0.1 * S * (along - 0.5) * w * on); c.set([.arch: rig.P.long ? 0 : 0.35 * on * w * sin(.pi * along), .pitch: 0.34 * (along - 0.35) * on * w, .tall: 0.4 * on * w, .crouch: 0.5 * (1 - w) * m.wary + 0.06, .roll: 0.14 * s * on * w, .headUp: 0.35 * w * (1 - along) - 0.15 * along * w, .tilt: 0.3 * s * w, .flatten: 0.8 * (1 - w) * m.wary, .raise: 0.2 + 0.5 * smooth(0.5, 1, along) * w, .wag: 0.3 * w, .droop: 0.2, .bend: rig.P.long ? 0.3 * s * w * on : 0.12 * s * w]); c.shut = (0.86 + 0.14 * on) * w; c.smile = mix(-0.3, 1, w); c.deep = 0.4 * w; c.see = w < 0.5 ? hand(c) : nil
        if on > 0.5 && along > 0.55 && spareFoot && w > 0.9 { c.jab.y = 0.1 * sin(c.s * 18) * smooth(0.55, 0.8, along) }; if c.s > 11.5 && !c.ends { performing.mark.y = angle(rig.heading + .pi * 0.8); performing.side *= -1; c.go(2) }; if c.stage == 2 && !turn(to: performing.mark.y) { c.set([.arch: 0, .pitch: 0]); c.shut = 0.2 } else if c.stage == 2 && c.s > 0.5 { c.go(3) }
    }

    /// It holds out what hurts, and looks the other way. At every touch it winces, and pulls it back a little. Then it tries whether it holds.
    mutating func dress(_ c: inout Cue) {
        let S = c.S, u = c.round(3.1), wince = smooth(1, 1.06, u) * (1 - smooth(1.2, 1.9, u)), h = hand(c), used = smooth(0, 30, performing.total), hurts = wince * mix(1, 0.45, used), s = -1.0, to = way(rig.pos, h), short = rig.spare(s).map { !rig.P.long && rig.legs[$0].all < rig.P.R * 1.1 } ?? false; c.brave = 0.45; if c.each(3.1, 1.03), !c.ends, performing.total < 11 { performing.happened.append(.bound) }; if !rig.P.long && c.s < 2.5 { turn(to: short ? atan2(to.x, to.z) + 0.4 : atan2(to.z, -to.x) + 0.55) }
        c.set([.crouch: rig.P.long ? 0.3 : 0.55, .tuck: 0.3, .flatten: 0.55 + 0.45 * hurts, .headUp: -0.1 + 0.35 * hurts, .droop: 0.6, .raise: 0, .tilt: 0.25, .away: 0, .look: 0.7]); c.jab.y = (rig.P.one ? 0.3 : 0.6) * (u < 0.9 ? 0.15 : 1) * (u < 2.5 ? 1 : 0.15); c.lean = way(h, rig.mid) * (0.1 * S * hurts); c.see = u > 2.4 ? c.p.other?.head : h; c.shut = max(0.25, hurts); c.open = 0.4 * hurts; c.smile = -0.6; c.worry = 1; c.tremble = 0.5 + 0.9 * hurts
        if short, let j = rig.spare(s) { // a short leg would be lost at its side. So it sits up before you, and holds it out in front
            c.set([.pitch: -0.5, .crouch: 0.35, .tilt: -0.2]); c.jab.y *= -0.6; c.paws = [.init(side: s, at: rig.hip(rig.legs[j]) + ahead * (rig.P.R * (1 - 0.3 * hurts)) + left * (s * rig.P.R * 0.8) - UP * (rig.P.R * (1 - 0.3 * hurts)), much: c.ends ? 0 : 1)]; c.add(.roll, 0.12 * -s)
        } else if spareFoot { c.paws = [.init(side: s, at: rig.pos + ahead * (rig.P.L * 0.5 * rig.P.leaning + S * 0.06) + left * (s * (rig.P.R * 1.15 + S * (0.46 - 0.2 * hurts))) + UP * (S * (0.12 + 0.1 * hurts)), much: c.ends ? 0 : 1)] } else { c.add(.bend, -0.5); c.thrust -= ahead * (0.08 * S * hurts) }
        if c.ends { c.set([.crouch: 0.25, .headUp: 0.2, .flatten: 0.2]); c.see = c.p.other?.head; c.smile = 0.3; c.worry = 0; c.open = 0; c.jab.y = 0 }
    }

    /// It grows. Who doesn't trust praise ducks under it, and looks up from there.
    mutating func praised(_ c: inout Cue) {
        let k = smooth(0, 0.5, c.s), m = c.m, shy = m.wary * (1 - m.trusting); if let o = c.p.other { face(o.at); c.see = o.head }; c.set([.tall: 0.9 * k * (1 - shy), .headUp: 0.8 * k * (1 - shy) - 0.2 * shy, .raise: 0.9 * k * (1 - shy), .wag: k * (1 - 0.6 * shy), .sway: 0.5 * k * m.eager, .tilt: 0.25 * sin(c.s * 2.2), .crouch: 0.45 * shy, .flatten: 0.4 * shy]); c.smile = 1; c.open = 0.35 * (1 - shy); c.shut = 0.35 * c.beat(0.45)
        if c.each(1.5, 0.6) && m.eager > 0.35 && m.tired < 0.7 && !rig.P.legless { leap(0.26 * c.S * (1 - 0.85 * rig.P.heavy)) }; if rig.P.legless { c.add(.tall, 0.6 * c.beat(0.7)); c.add(.bend, 0.35 * sin(c.s * 4.4)) }
    }
    /// A hand goes up. It looks at it and holds still: glad and stretching up to it, or small, until it knows what that means.
    mutating func raisedHand(_ c: inout Cue) {
        let m = c.m, h = c.p.hand ?? c.p.other.map { $0.head + UP * c.S } ?? rig.head + (ahead + UP) * c.S, k = smooth(0, 0.3, c.s), w = smooth(0.35, 0.75, m.wary); c.see = h; if let o = c.p.other { face(o.at) }; c.set([.headUp: mix(0.9, -0.35, w) * k, .tall: 0.7 * (1 - w) * k, .crouch: 0.75 * w * k, .flatten: w * k, .raise: (1 - w) * k, .pitch: rig.P.long ? 0 : -0.35 * (1 - w) * k * m.eager, .wag: 0.4 * (1 - w)]); c.tremble = w; c.shut = 0; c.worry = w; c.brave = 0.4; c.lean = way(h, rig.mid) * (0.15 * c.S * w * k); if w < 0.4 && c.s > 0.5 && spareFoot { c.paws = [.init(side: performing.side, at: front + ahead * (0.1 * c.S) + UP * (0.1 * c.S), much: 0.8 * m.eager)] }
    }
}
