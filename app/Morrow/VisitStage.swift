// A visit as it is seen: signs come up in the grass, somebody walks in from the edge of the land, the two do what their phones have agreed on, a nest
// comes about between them, and the guest goes home and looks back once. What happens is decided by `Hosting`. Here it only gets a place.
//
// It tells `Encounter` through `Beside` where ours is to go, moves the guest itself, and hands everything else over to be drawn:
//
//     stage.step(dt, hosting, &encounter)        before every step of the encounter
//     try stage.things(renderer.creatures)       for the picture after it
import Foundation
import MorrowBeasts
import MorrowCore
import MorrowFriends

@MainActor final class VisitStage {
    typealias V = SIMD3<Double>
    /// Something a finger can touch: the signs of one phone, or the nest. Where it is in the picture, 0..1 from its left and its top, and how large.
    struct Target: Equatable { enum What: Equatable { case signs(Int), nest }; let what: What; var x, y, wide, high: Double }

    /// Somebody from elsewhere, alive, and how far they reach from where they stand: ahead, behind, to each side and up. They can be much larger than ours.
    private struct Guest {
        var beast: Beast, drawn: CreatureRenderer.Body?, t = 0.0, doing: Doing?, since = 0.0, rests = false; let front, behind, aside, tall: Double
        init(_ b: Beast) { beast = b; var lo = SIMD3<Float>.zero, hi = SIMD3<Float>.zero; for c in b.grown.solid.corners { lo = pointwiseMin(lo, SIMD3(c.x, c.y, c.z)); hi = pointwiseMax(hi, SIMD3(c.x, c.y, c.z)) }; front = Double(hi.z); behind = Double(-lo.z); aside = Double(max(hi.x, -lo.x)); tall = Double(hi.y) }
        /// Two balls that hold it, for the camera and for the grass.
        var balls: [SIMD4<Double>] { let a = V(sin(beast.heading), 0, cos(beast.heading)), r = min(aside, tall * 0.5) * 0.8; return [front - r * 0.6, r * 0.6 - behind].map { let p = beast.at + a * $0; return SIMD4(p.x, beast.at.y + tall * 0.4, p.z, r) } }
    }
    private enum Way { case comes, stays, leaves, left }
    private struct Row { let signs: [String], id: Int; var grown = 0.0, wanted = true, isTouched = false, hasTouched = false, since = 0.0, place = 0 }

    private var guest: Guest?, way = Way.comes, t = 0.0, since = 0.0, rows: [Row] = [], done = 0.0, sat = 0.0, looked = 0.0, from = V.zero, act: (name: String, since: Double)?, eggs: [Egg] = []
    private var shapes: [String: (key: Int, shape: CreatureRenderer.Shape)] = [:], clays: [String: Clay] = [:]
    /// Nobody walks in: whoever is there is there already. For pictures.
    private let isSettled: Bool
    init(isSettled: Bool = false) { self.isSettled = isSettled }

    /// Whoever comes has been grown beside the main thread. Only the first one counts.
    func comes(_ g: Grown, _ scene: Encounter) {
        guard guest == nil else { return }
        let land = scene.world.place.land, ground = Ground { land.y($0, $1) }, o = place(scene); var b = Beast(g, ground, seed: 21), who = Guest(b); let large = isSettled && who.tall > scene.figure.tall * 1.7, p = large ? spot(o, 0.4, -0.45 - who.front) : isSettled ? spot(o, g.size * 0.9 + 0.5, -0.4) : spot(o, 3.3 + who.front, -1.2), from = scene.clear(p.x, p.z, 0.6)
        b.put(from.x, from.z, heading: o.side - (large ? 0.3 : isSettled ? 0.9 : 1.57), ground); who.beast = b; guest = who; way = isSettled ? .stays : .comes; since = t
    }
    /// Eggs that lie in the nest, by now or from a visit before this one.
    func lies(_ eggs: [MorrowBeasts.Body], _ scene: Encounter) {
        let land = scene.world.place.land, ground = Ground { land.y($0, $1) }, n = nest(scene)
        self.eggs = eggs.suffix(3).enumerated().map { i, l in var e = Egg(l, ripe: 0.7, seed: UInt32(7 + i)); let a = Double(i) * 2.1, d = eggs.count > 1 ? 0.17 : 0; e.put(n.x + cos(a) * d, n.z + sin(a) * d, heading: 0.5 + a, ground); return e }
        if !eggs.isEmpty { done = max(done, 1) }
    }
    /// It is over, and somebody else can come. The nest stays.
    func clears() { guest = nil; way = .comes; sat = 0; looked = 0; rows = [] }
    /// The guest is out of the picture, and nothing of the visit is to be seen any more but the nest.
    var isOver: Bool { rows.allSatisfy { $0.grown < 0.02 } && (guest == nil || way == .left) }

    // ---- Where everything is ----

    private struct Place { let x, z, side: Double, right, near: V, edge: V }
    private func place(_ s: Encounter) -> Place { let c = s.clearing, r = V(cos(c.side), 0, -sin(c.side)), n = V(sin(c.side), 0, cos(c.side)), e = s.clear(c.x + r.x * 7 - n.x * 1.5, c.z + r.z * 7 - n.z * 1.5, 0.6); return Place(x: c.x, z: c.z, side: c.side, right: r, near: n, edge: V(e.x, 0, e.z)) }
    /// So far to the right of the middle, and so far towards us.
    private func spot(_ o: Place, _ right: Double, _ near: Double) -> V { V(o.x, 0, o.z) + o.right * right + o.near * near }
    private func nest(_ s: Encounter) -> V { let o = place(s), n = spot(o, 0.05, 1.05), c = s.clear(n.x, n.z, 0.5); return V(c.x, s.world.place.land.y(c.x, c.z), c.z) }
    private static let nestWide = 0.5, signHigh = 0.62

    // ---- From one moment to the next ----

    func step(_ dt: Double, _ hosting: Hosting?, _ scene: inout Encounter) {
        t += dt; let o = place(scene), land = scene.world.place.land, ground = Ground { land.y($0, $1) }, n = nest(scene); var b = Beside(); let was = scene.beside != nil
        defer { if b.action != act?.name { act = b.action.map { ($0, t) } }; b.age = act.map { t - $0.since } ?? 0; scene.beside = hosting == nil && isOver ? nil : b }
        for i in eggs.indices { eggs[i].step(dt, t, ground) }
        signs(dt, hosting, &b, scene, o)
        // The nest comes about straw by straw, and when somebody takes their word back it falls apart again.
        let straw: Double = switch hosting?.nest ?? .none { case .none: hosting?.isOwed == true ? 1 : 0; case .begun, .full: 0.24; case .theirs, .ours: 0.6; case .agreed, .egg: 1 }, wanted = eggs.isEmpty ? straw : 1
        done += min(max(wanted - done, -dt * 0.9), dt * (isSettled && !was ? 99 : 0.22)); if done > 0.02 { b.press.append((n.x, n.z, Self.nestWide * 1.5)); b.push.append(SIMD4(n.x, n.y + 0.1, n.z, Self.nestWide * 1.25)) }

        guard hosting != nil || guest != nil else { return }
        guard var g = guest else {
            // Nobody has come yet. Ours stands a little way back, and looks out to where somebody could come from.
            let at = hosting?.part == .signs ? spot(o, -0.55, -1.15 - 1.45 * Double(max(0, rows.count - 1))) : spot(o, 0, -0.3); b.go = (at.x, at.z, false); b.face = o.side + (sin(t * 0.35) > 0.55 ? 0.3 : 1.15); b.see = o.edge + V(0, 1, 0); return
        }
        g.t += dt; if way == .stays || way == .comes, hosting?.part.isOver ?? (way == .stays) { way = .leaves; since = t; from = g.beast.at }
        let host = scene.figure, mine = V(host.at.x, 0, host.at.z), theirs = V(g.beast.at.x, 0, g.beast.at.z), gap = max(host.front, 0.5) + g.front + 0.25, small = g.tall > host.tall * 1.7, back = max(0.1, g.aside * 0.8) + (done > 0.05 ? 0.25 : 0)
        // Somebody large stands behind ours and looks at us over it, and ours has the grass before it for itself. Seen from the side it would hide ours, and be wider than the picture.
        let deep = g.front + 0.75, over = spot(o, 0.4, 0.3 - deep)
        var feel = Feelings(), doing: Doing?, see: V? = host.at + V(0, host.tall * 0.8, 0), nose: V?; b.see = g.beast.head
        func toward(_ a: V, _ c: V) -> Double { atan2(c.x - a.x, c.z - a.z) }
        /// Half to the other, and half to us.
        func half(_ a: Double) -> Double { a + atan2(sin(o.side - a), cos(o.side - a)) * 0.34 }
        /// Goes there. Whoever has come to their place stays until it is somewhere else, and only turns: sent there again and again one would run round it.
        func send(_ p: V, _ quick: Double, _ face: Double?) {
            let q = scene.clear(p.x, p.z, g.beast.room + 0.1), far = hypot(q.x - theirs.x, q.z - theirs.z); if quick > 1.5 || far > 0.8 { g.rests = false } else if far < 0.35 { g.rests = true }
            if !g.rests { if quick <= 1.5 || far > 0.3 { g.beast.go(q.x, q.z, speed: quick, near: 0.25, face: face) } } else if !g.beast.going, let face, abs(atan2(sin(face - g.beast.heading), cos(face - g.beast.heading))) > 0.3 { g.beast.go(theirs.x, theirs.z, speed: 0.5, near: 0.6, face: face) }
        }
        func stand(_ right: Double = 0) {
            if small { let l = spot(o, -0.45, 0.3); b.go = (l.x, l.z, false); b.face = o.side + 0.95; send(over, 0.8, half(toward(theirs, mine))); return }
            let l = spot(o, right - gap / 2, -back * 0.3), r = spot(o, right + gap / 2, -back); b.go = (l.x, l.z, false); b.face = half(toward(mine, theirs)); send(r, 0.8, half(toward(theirs, mine)))
        }

        switch way {
        case .left: guest = g; return
        case .comes:
            // It walks in and stops on the way to take it all in. Ours looks up, and then goes to meet it.
            let s = t - since, r = small ? over : spot(o, gap / 2, -back), stops = looked < 2.4 && hypot(theirs.x - r.x, theirs.z - r.z) < 1.7; if stops { looked += dt; g.beast.stop(); doing = .sniff; see = nil } else { send(r, min(1.5, 0.9 / min(1, g.tall)), half(toward(theirs, mine))) }
            let l = small ? spot(o, -0.45, 0.3) : spot(o, -gap / 2, 0); b.go = (l.x, l.z, false); b.face = toward(mine, theirs); feel[.curious] = 1; if looked >= 2.4, !stops, !g.beast.going || s > 16 { way = .stays; since = t }
        case .leaves:
            // Home the way it came. After a few steps it stops, turns half round and looks back, at ours and then at us. Whatever came between them, it does.
            let s = t - since, far = hypot(theirs.x - o.x, theirs.z - o.z), e = o.edge; b.face = toward(mine, theirs); feel[.delight] = 0.2; if hosting?.isOwed == true { b.see = n }
            if hosting?.part == .over(.parted), s < 1.4 { doing = .greet } else if sat < 2.8, hypot(theirs.x - from.x, theirs.z - from.z) > 0.7 || sat > 0 {
                let a = o.side + (small ? 0.3 : 0.75), turned = abs(atan2(sin(a - g.beast.heading), cos(a - g.beast.heading))) < 0.5; sat += dt * (turned ? 1 : 0.3); doing = turned ? .greet : nil; if sat > 1.5 { see = scene.world.eye.at }; if abs(atan2(sin(a - g.beast.heading), cos(a - g.beast.heading))) > 0.3 { if !g.beast.going || sat <= dt { g.beast.go(theirs.x, theirs.z, speed: 0.6, near: 0.8, face: a) } } else { g.beast.stop() }
            } else { send(e + o.right * 2, min(1.5, 1 / min(1, g.tall)), nil); see = nil }
            if hypot(theirs.x - e.x, theirs.z - e.z) < 0.8 || far > 4.4 + g.behind || s > 22 { way = .left }
        case .stays where hosting?.isAway == true:
            stand(); g.beast.outlook = o.side + 1.9; feel[.longing] = 1; see = nil
        case .stays:
            g.beast.outlook = nil; let action = hosting?.doing?.begun.wish.action, age = action == nil ? t - since : t - g.since
            switch action {
            case "Action_Tumble":
                // One goes over and lies there with its feet in the air, and then the other. Whoever isn't at it looks on.
                let T = small ? 4.2 : 3.2, u = age.truncatingRemainder(dividingBy: T * 2), isOurs = (u < T) == (hosting?.doing?.begun.wish.doneBy == hosting?.side), v = u.truncatingRemainder(dividingBy: T); feel[.delight] = 1; stand()
                let lies = v > 0.7 && v < T - 0.6, what: Doing = v < 0.7 ? .bow : lies ? .nap : .play; b.action = isOurs ? (v < 0.7 || !lies ? "Action_Hop" : "Action_Sleep") : nil; doing = isOurs ? .greet : what; if !isOurs, lies { feel[.trusting] = 1; see = nil }
            case "Action_Romp":
                // By turns one jumps and the other ducks, and then it goes round and round.
                let u = age.truncatingRemainder(dividingBy: 12.5), isOurs = (Int(u / 2.5) + (hosting?.doing?.begun.wish.doneBy == hosting?.side ? 0 : 1)) % 2 == 0; feel[.delight] = 1
                if u > 5, small {
                    // Somebody small runs to and fro before somebody large, who turns with it and can’t decide.
                    let a = (u - 5) * 1.7, p = spot(o, -sin(a) * 1.25, 0.25 + 0.25 * cos(a * 2)); b.go = (p.x, p.z, true); b.action = "Action_Romp"; send(over, 0.8, toward(theirs, mine)); doing = Int(u / 1.25) % 3 == 0 ? .bow : .play
                } else if u > 5 {
                    let a = u * 1.3 * (Int(age / 12.5) % 2 == 0 ? 1 : -1), r = max(0.95, gap * 0.6), p = spot(o, cos(a) * r, sin(a) * r), q = spot(o, -cos(a) * r, -sin(a) * r); b.go = (p.x, p.z, true); send(q, 2.1, nil); b.action = "Action_Romp"; see = nil
                } else { stand(); b.action = isOurs ? "Action_Hop" : "Action_Romp"; doing = isOurs ? .bow : .play }
            case "Action_ChaseTogether":
                let c = scene.ball; b.also.append(SIMD4(c.x, c.y, c.z, 0.3))
                if small { // behind the ball and behind ours, whichever of them is further back
                    let m = V(o.x, 0, o.z), f = min((V(c.x, 0, c.z) - m).dot(o.near), (mine - m).dot(o.near)), q = spot(o, (V(c.x, 0, c.z) - m).dot(o.right) * 0.7 + 0.3, f - deep); b.action = "Action_ChaseTogether"; send(q, 1.9, toward(theirs, V(c.x, 0, c.z))); see = c; feel[.delight] = 0.9; if !g.beast.going { doing = .play }; break
                }
                let away = o.right * (0.3 + g.front * 0.7) - o.near * (0.35 + g.aside), d = scene.clear(c.x + away.x, c.z + away.z, 0.3); b.action = "Action_ChaseTogether"; send(V(d.x, 0, d.z), 1.9, toward(theirs, V(c.x, 0, c.z))); see = c; feel[.delight] = 0.9; if !g.beast.going { doing = .play }
            case "Action_Race":
                // There and back, side by side.
                // Somebody large is broad from the side, so with them it goes away from us and comes back.
                let u = age.truncatingRemainder(dividingBy: 7), to = u < 3.5 ? 2.6 : -2.6, d = u < 2.6 ? -2.4 : 0.3, p = small ? spot(o, -0.7, d) : spot(o, to + 0.3, 0.6), q = small ? spot(o, 0.45 + g.beast.room * 0.8, d - 0.7) : spot(o, to + (to > 0 ? 1.2 : -1.2), -0.1 - g.aside); b.go = (p.x, p.z, true); b.action = "Action_Race"; send(q, 2.3, nil); see = nil; feel[.delight] = 1
            case .some: stand(); b.action = "Action_Hop"; doing = .play; feel[.delight] = 0.8
            case nil:
                let nest = hosting?.nest ?? .none, c = (t - since).truncatingRemainder(dividingBy: 9); feel[.curious] = 0.9
                if case .won(let isOurs) = hosting?.moment?.what {
                    // Whoever was there first jumps about in front and looks at us. The other lies in the grass and has to get its breath back.
                    let first = spot(o, -0.1, 0.15), last = small ? over : spot(o, gap * 0.8, -0.9 - g.aside * 0.5), mid = spot(o, -0.55, 0.3); feel[.delight] = isOurs ? 0.2 : 1; feel[.tiredness] = isOurs ? 0.7 : 0; b.hidesBall = true
                    let l = isOurs ? first : small ? mid : spot(o, -gap * 0.8, -0.8), r = isOurs || small ? last : first; b.go = (l.x, l.z, false); b.face = isOurs ? o.side + 0.35 : toward(mine, theirs); b.action = isOurs ? "Action_Hop" : "Action_Sleep"; send(r, 1.2, isOurs ? half(toward(theirs, mine)) : o.side - 0.2); doing = isOurs ? .mind : .play; if isOurs { b.see = scene.world.eye.at } else { see = scene.world.eye.at }; break
                }
                if nest == .none { stand() } // one order at a time, or it goes to and fro
                if nest != .none {
                    // Both look at what lies between them. Somebody large doesn't put its nose to it: its head would hide all of it. While there is something to be done, ours goes on with it.
                    b.see = n; see = n; nose = n + V(0, 0.3, 0); b.hidesBall = true; doing = c < 5.5 && !small ? .drink : .watch; if nest == .begun, done < 0.2 || c > 6 { b.action = "Action_Investigate" }
                    if nest == .egg { nose = n + V(0, 0.55, 0); if c >= 5.5 { doing = .greet; see = scene.world.eye.at } }
                    // Each stands so far off that its nose just comes to the straw. Somebody large stands behind it and looks at us over it, the others to its right.
                    let l = host.front * 0.92 + Self.nestWide * 0.75, r = g.beast.reach + Self.nestWide * 0.7, aslant = small ? 0.3 : 0.85, p = V(n.x, 0, n.z) - o.right * l - o.near * 0.12, q = V(n.x, 0, n.z) + o.right * (r * sin(aslant) + (small ? 0.25 : 0)) - o.near * (r * cos(aslant) + 0.1)
                    b.go = (p.x, p.z, false); b.face = toward(mine, n); send(q, 0.8, toward(theirs, n)); b.close = (V(n.x, n.y + 0.3, n.z), (nest == .egg ? 4.2 : 4.6) + min(2.2, max(0, g.tall - host.tall) * 0.9), 0.85 + min(0.5, max(0, g.tall - host.tall) * 0.25)); b.pitch = 0.07 // the sky stays free for what is said
                } else if c > 6.4 { doing = .greet; see = scene.world.eye.at } else if c < 2.2 { doing = .sniff } else { doing = .watch }
            }
        }
        if doing != g.doing { g.doing = doing; g.since = way == .stays && hosting?.doing != nil ? g.since : t }
        for l in hosting?.shows.levels ?? [] { if let f = Components.shown[l.quantity] { feel[f] = max(feel[f], l.level) } }; for s in hosting?.shows.signs ?? [] { if let f = Components.shown[s] { feel[f] = 1 } }
        var now = Now(g.beast.going ? nil : doing, feel: feel, see: see, nose: nose, blocks: []); now.age = max(0, doing == .play || doing == .bow ? t.truncatingRemainder(dividingBy: 2.5) : t - g.since); g.beast.step(dt, t, now, ground)
        // What the picture has to hold, unless somebody is still at its edge or already there again.
        let p = g.beast.at; if hypot(p.x - o.x, p.z - o.z) < (way == .comes ? 2.3 + g.front : 4.2) || (way == .leaves && sat < 2.8) { b.also += g.balls }; if done > 0.05 { b.also.append(SIMD4(n.x, n.y, n.z, 0.4)) }
        b.push += g.balls.map { SIMD4($0.x, p.y + 0.3, $0.z, $0.w) }; for h in g.beast.seen.heard { if case .step(let x, _, let z) = h { b.press.append((Double(x), Double(z), 0.16)) } }
        guest = g
    }

    // ---- Signs ----

    private func signs(_ dt: Double, _ hosting: Hosting?, _ b: inout Beside, _ scene: Encounter, _ o: Place) {
        let found = hosting?.part == .signs ? hosting!.found : []
        for f in found where !rows.contains(where: { $0.id == f.id && $0.signs == f.signs.three }) { let free = (0...rows.count).first { i in !rows.contains { $0.place == i } } ?? 0; rows.append(Row(signs: f.signs.three, id: f.id, grown: isSettled ? 1 : 0, since: t, place: free)) }
        for i in rows.indices {
            let f = found.first { $0.id == rows[i].id && $0.signs.three == rows[i].signs }; rows[i].wanted = f != nil; rows[i].grown += min(max((f == nil ? 0 : 1) - rows[i].grown, -dt * 2.4), dt * 1.5)
            if let f, f.isTouched != rows[i].isTouched || f.hasTouched != rows[i].hasTouched { rows[i].isTouched = f.isTouched; rows[i].hasTouched = f.hasTouched; rows[i].since = t }
        }
        rows.removeAll { !$0.wanted && $0.grown < 0.02 }; guard !rows.isEmpty else { return }
        b.hidesBall = true
        // As near as all of them fit in, a little way above the thumbs that are to touch them.
        let first = at(rows.min { $0.place < $1.place }!, 1, o, scene), last = at(rows.max { $0.place < $1.place }!, 1, o, scene), m = (first + last) / 2, n = Double((rows.map(\.place).max() ?? 0) + 1)
        b.close = (V(m.x, m.y + 0.2, m.z), 4.9 + 1.5 * (n - 1), 0.62 + 0.1 * (n - 1)); b.pitch = n > 1 ? 0.42 : 0.16
        for r in rows {
            for i in 0..<3 { let p = at(r, i, o, scene); b.press.append((p.x, p.z, 0.36)); b.push.append(SIMD4(p.x, p.y + 0.12, p.z, 0.34)); b.also.append(SIMD4(p.x, p.y + 0.2, p.z, 0.32)) }
            // The friend has been there: their steps come in from the edge, one after another, and end before what they touched.
            if r.hasTouched { for k in 0..<Self.steps where comes(k, r) { let p = print(k, r, o, scene); b.press.append((p.x, p.z, 0.3)) } }
        }
    }
    private static let steps = 7
    private func comes(_ k: Int, _ r: Row) -> Bool { t - r.since > Double(k) * 0.18 || isSettled }
    private func print(_ k: Int, _ r: Row, _ o: Place, _ s: Encounter) -> V { let to = at(r, 2, o, s) + o.near * 0.55 - o.right * 0.2, from = to + o.right * 2.3 + o.near * 0.25, p = from + (to - from) * (Double(k) / Double(Self.steps - 1)) + o.near * (k % 2 == 0 ? 0.12 : -0.12); return V(p.x, s.world.place.land.y(p.x, p.z), p.z) }
    private func at(_ r: Row, _ i: Int, _ o: Place, _ s: Encounter) -> V { let p = spot(o, Double(i - 1) * 0.64, 1.0 - Double(r.place) * 1.45 + (i == 1 ? 0.12 : 0)); return V(p.x, s.world.place.land.y(p.x, p.z) - 0.02, p.z) }

    // ---- What a finger finds ----

    func targets(_ hosting: Hosting?, _ scene: Encounter) -> [Target] {
        guard let hosting else { return [] }; let o = place(scene), e = scene.world.eye; var l: [Target] = []
        func add(_ what: Target.What, _ p: [V], _ r: Double) { let q = p.map { scene.seen($0) }; guard let far = q.map(\.far).max(), far > 0.5, let a = q.map(\.x).min(), let b = q.map(\.x).max(), let c = q.map(\.y).min(), let d = q.map(\.y).max() else { return }; let h = r / (far * e.half), w = h / e.aspect; l.append(Target(what: what, x: (a + b) / 2, y: (c + d) / 2, wide: b - a + w, high: d - c + h)) }
        for r in rows where r.wanted && !r.isTouched && hosting.part == .signs { add(.signs(r.id), (0..<3).map { at(r, $0, o, scene) + V(0, Self.signHigh / 2, 0) }, 0.42) }
        if hosting.part == .here, !hosting.isAway, [.begun, .theirs, .ours].contains(hosting.nest) || (hosting.nest == .full && hosting.pet.hasRoom), done > 0.12 { add(.nest, [nest(scene) + V(0, 0.15, 0)], 0.6) }
        return l
    }

    // ---- To be drawn ----

    func things(_ creatures: CreatureRenderer, _ scene: Encounter) throws -> [CreatureRenderer.Thing] {
        var all: [CreatureRenderer.Thing] = []; let o = place(scene)
        if var g = guest, way != .left { if g.drawn == nil { g.drawn = try creatures.body(of: g.beast.grown, few: true); guest = g }; if g.t > 0 { all.append(.somebody(g.drawn!, Sight(g.beast.seen, g.beast.grown.look))) } }
        /// The same shape as long as its key is the same. Only what moves is made anew.
        func shape(_ name: String, _ key: Int, _ make: () -> FlowerMesh) throws { if shapes[name]?.key != key { shapes[name] = (key, try creatures.shape(make())) }; all.append(.flowers(shapes[name]!.shape)) }
        for r in rows { for (i, s) in r.signs.enumerated() {
            if clays[s] == nil { clays[s] = Clay.sign(s) }; guard let clay = clays[s] else { continue }
            // They come up one after the other, go a little too far, and nod when somebody touches them.
            let x = min(1, max(0, r.grown * 1.7 - Double(i) * 0.35)), up = x >= 1 ? 1 : x * x * (3 - 2 * x) * (1 + 0.5 * sin(.pi * x)), age = t - r.since - Double(i) * 0.09, nods = (r.isTouched || r.hasTouched) && age > 0 && age < 1.2 ? 0.3 * sin(age * 11) * exp(-age * 3) : 0, high = Self.signHigh * (r.isTouched ? 1.14 : 1), p = at(r, i, o, scene)
            try shape("\(r.id) \(i) \(s)", Int(up * 500) * 1000 + Int(nods * 400) + (r.isTouched ? 500 : 0)) { clay.standing(p, heading: o.side + Double(1 - i) * 0.16, size: high, grown: max(0.02, up), leaning: nods + [0.05, -0.03, -0.06][i]) }
        }
            if r.hasTouched, r.wanted { for k in 0..<Self.steps where comes(k, r) { try shape("\(r.id) print \(k)", 0) { Clay.print.standing(print(k, r, o, scene), heading: o.side - 1.68, size: 0.26, sways: 0) } } }
        }
        let names = Set(rows.flatMap { r in r.signs.enumerated().map { "\(r.id) \($0.offset) \($0.element)" } + (0..<Self.steps).map { "\(r.id) print \($0)" } }); for k in shapes.keys where k != "nest" && !k.hasPrefix("egg") && !names.contains(k) { shapes[k] = nil }
        if done > 0.02 { let n = nest(scene), k = Int(done * 60); try shape("nest", k) { Clay.nest(Double(k) / 60).standing(n, heading: o.side, size: Self.nestWide, sways: 0) } }
        for (i, e) in eggs.enumerated() { if shapes["egg \(i)"] == nil { shapes["egg \(i)"] = (0, try creatures.shape(ShellMesh(e))) }; all.append(.shell(shapes["egg \(i)"]!.shape, EggRows(e, swell: max(1, 0.56 / Double(e.shell.high))))) } // a small one would be lost in there
        return all
    }
}

private extension Hosting.Part { var isOver: Bool { if case .over = self { true } else { false } } }
private extension SIMD3<Double> { func dot(_ o: Self) -> Double { (self * o).sum() } }
