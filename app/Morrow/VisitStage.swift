// A visit as it is seen: signs come up in the grass, somebody walks in from the edge of the land, the two do what their phones have agreed on, a nest
// comes about between them, and the guest goes home and looks back once. What happens is decided by `Hosting`. Here it only gets a place.
//
// The guest is one of those in the `Encounter`, which draws them and holds them in the picture. The stage says through `Beside` what the two are to do,
// and hands over what else there is to be drawn:
//
//     stage.step(dt, hosting, &encounter)        before every step of the encounter
//     try stage.things(renderer.creatures)       for the picture after it
import Foundation
import MorrowBeasts
import MorrowCore
import MorrowFriends

@MainActor final class VisitStage {
    typealias V = SIMD3<Double>
    /// The number of whoever is here on a visit. Life gives none below 0.
    static let guest: EntityID = -1
    /// Something a finger can touch: the signs of one phone, or the nest. Where it is in the picture, 0..1 from its left and its top, and how large.
    struct Target: Equatable { enum What: Equatable { case signs(Int), nest }; let what: What; var x, y, wide, high: Double }

    /// How far somebody reaches from where they stand: ahead, behind, to each side and up. A guest can be much larger than ours.
    private struct Reach { var front = 0.5, behind = 0.5, aside = 0.25, tall = 0.5; init() {}; init(_ f: Figure) { front = f.front; behind = -f.behind; aside = max(f.right, -f.left); tall = f.tall } }
    private enum Way { case comes, stays, leaves, left }
    private struct Row { let signs: [String], id: Int; var grown = 0.0, wanted = true, isTouched = false, hasTouched = false, since = 0.0, place = 0 }

    /// The guest as they came, and ours, each as they stood then: who bows or jumps doesn't need another place for that.
    private var guest: Reach?, ours = Reach(), doing: Doing?, acting: String?, begun = 0.0
    private var way = Way.comes, t = 0.0, since = 0.0, rows: [Row] = [], done = 0.0, sat = 0.0, eggs: [Egg] = []
    private var shapes: [String: (key: Int, shape: CreatureRenderer.Shape)] = [:], clays: [String: Clay] = [:]
    /// Nobody walks in: whoever is there is there already. For pictures.
    private let isSettled: Bool
    init(isSettled: Bool = false) { self.isSettled = isSettled }

    /// Whoever comes is one of those who are there from now on, and seen as soon as they have a body. Only the first one counts.
    func comes(_ name: String?, _ scene: inout Encounter) {
        guard scene.guests.isEmpty else { return }
        let o = place(scene), at = isSettled ? spot(o, 1.1, -0.4) : o.edge; var c = Beside.Cue(); c.from = (at.x, at.z, o.side - (isSettled ? 0.9 : 1.57)); var b = scene.beside ?? Beside(); b.cues[Self.guest] = c; scene.beside = b
        scene.guests = [Being(id: Self.guest, name: name, stage: "LifeStage_Adult", hatched: scene.seen.now - 60 * 86400, place: "PlaceKind_Clearing")]; guest = nil; way = isSettled ? .stays : .comes; since = t
    }
    /// Eggs that lie in the nest, by now or from a visit before this one.
    func lies(_ eggs: [MorrowBeasts.Body], _ scene: Encounter) {
        let land = scene.world.place.land, ground = Ground { land.y($0, $1) }, n = nest(scene); shapes = shapes.filter { !$0.key.hasPrefix("egg") }
        self.eggs = eggs.suffix(3).enumerated().map { i, l in var e = Egg(l, ripe: 0.7, seed: UInt32(7 + i)); let a = Double(i) * 2.1, d = eggs.count > 1 ? 0.17 : 0; e.put(n.x + cos(a) * d, n.z + sin(a) * d, heading: 0.5 + a, ground); return e }
        if !eggs.isEmpty { done = max(done, 1) }
    }
    /// It is over, and somebody else can come. The nest stays.
    func clears() { guest = nil; way = .comes; sat = 0; rows = [] }
    /// The guest is out of the picture, and nothing of the visit is to be seen any more but the nest.
    var isOver: Bool { rows.allSatisfy { $0.grown < 0.02 } && (guest == nil || way == .left) }

    // ---- Where everything is ----

    private struct Place { let x, z, side: Double, right, near: V, edge: V }
    private func place(_ s: Encounter) -> Place { let c = s.clearing, r = V(cos(c.side), 0, -sin(c.side)), n = V(sin(c.side), 0, cos(c.side)), e = s.clear(c.x + r.x * 7 - n.x * 1.5, c.z + r.z * 7 - n.z * 1.5, 0.6); return Place(x: c.x, z: c.z, side: c.side, right: r, near: n, edge: V(e.x, 0, e.z)) }
    /// So far to the right of the middle, and so far towards us.
    private func spot(_ o: Place, _ right: Double, _ near: Double) -> V { V(o.x, 0, o.z) + o.right * right + o.near * near }
    private func nest(_ s: Encounter) -> V { let o = place(s), n = spot(o, 0.05, 1.05), c = s.clear(n.x, n.z, 0.5); return V(c.x, s.world.place.land.y(c.x, c.z), c.z) }
    private static let nestWide = 0.44, signHigh = 0.56

    // ---- From one moment to the next ----

    func step(_ dt: Double, _ hosting: Hosting?, _ scene: inout Encounter) {
        t += dt; let o = place(scene), land = scene.world.place.land, ground = Ground { land.y($0, $1) }, n = nest(scene), host = scene.who?.id; var b = Beside(), me = Beside.Cue(), it = Beside.Cue(); let was = scene.beside != nil
        // Without a visit it is an ordinary day, and the nest only lies there.
        defer {
            if let host { b.cues[host] = me }; if !scene.guests.isEmpty { b.cues[Self.guest] = it }; let isOn = hosting != nil || !scene.guests.isEmpty || !isOver; scene.beside = isOn ? b : nil
        }
        for i in eggs.indices { eggs[i].step(dt, t, ground) }
        signs(dt, hosting, &b, scene, o)
        // The nest comes about straw by straw, and when somebody takes their word back it falls apart again.
        let straw: Double = switch hosting?.nest ?? .none { case .none: 0; case .begun, .theirs, .full, .ours: 0.52; case .agreed, .egg: 1 }, wanted = eggs.isEmpty ? straw : 1
        done += min(max(wanted - done, -dt * 0.9), dt * (isSettled && !was ? 99 : 0.22)); if done > 0.02 { b.press.append((n.x, n.z, Self.nestWide * 1.5)); b.push.append(SIMD4(n.x, n.y + 0.1, n.z, Self.nestWide * 1.25)) }

        guard hosting != nil || !scene.guests.isEmpty else { return }
        guard let they = scene.figure(of: Self.guest), let ourOwn = scene.figure else {
            // Nobody has come yet. Ours stands a little way back, and looks out to where somebody could come from.
            if hosting == nil { scene.guests = [] }; it.from = scene.beside?.cues[Self.guest]?.from
            let at = spot(o, 0, hosting?.part == .signs ? 0.5 - 1.7 * Double(max(1, rows.count)) : -0.3); me.go = (at.x, at.z, 0.85); me.face = o.side + (sin(t * 0.35) > 0.55 ? 0.3 : 1.15); me.see = o.edge + V(0, 1, 0); return
        }
        if guest == nil { guest = Reach(they); ours = Reach(ourOwn); since = t }; let g = guest!
        if case .over = hosting?.part, way == .stays || way == .comes { way = .leaves; since = t }; if hosting == nil, way == .stays || way == .comes { way = .leaves; since = t }
        let mine = V(ourOwn.at.x, 0, ourOwn.at.z), theirs = V(they.at.x, 0, they.at.z), gap = max(ours.front, 0.5) + g.front + 0.25, small = g.tall > ours.tall * 1.7, back = max(0.1, g.aside * 0.8) + (done > 0.05 ? 0.25 : 0)
        var what: Doing?; it.see = ourOwn.head; me.see = they.head
        func toward(_ a: V, _ c: V) -> Double { atan2(c.x - a.x, c.z - a.z) }
        /// Half to the other, and half to us.
        func half(_ a: Double) -> Double { a + atan2(sin(o.side - a), cos(o.side - a)) * 0.34 }
        func send(_ p: V, _ quick: Double, _ face: Double?) { let q = scene.clear(p.x, p.z, they.room + 0.1); it.go = (q.x, q.z, quick); it.face = face }
        func stand(_ right: Double = 0) { let l = spot(o, right - gap / 2, -back * 0.3), r = spot(o, right + gap / 2, -back); me.go = (l.x, l.z, 0.85); me.face = half(toward(mine, theirs)); send(r, 0.8, half(toward(theirs, mine))) }

        switch way {
        case .left: scene.guests = []; return
        case .comes:
            // It walks in and stops on the way to take it all in. Ours looks up, and then goes to meet it.
            let s = t - since, stops = s > 3.2 && s < 5.6, r = spot(o, gap / 2, -back); if stops { what = .sniff; it.see = nil } else { send(r, 0.9, half(toward(theirs, mine))) }
            let l = spot(o, -gap / 2 - (s < 4 ? 0.5 : 0), 0); me.go = (l.x, l.z, 0.85); me.face = toward(mine, theirs); it.feel[.curious] = 1; if s > 5.7, !they.going || s > 16 { way = .stays; since = t }
        case .leaves:
            // Home the way it came. Halfway it stops and looks back.
            let s = t - since, far = hypot(theirs.x - o.x, theirs.z - o.z), e = o.edge; me.face = toward(mine, theirs)
            if s < 1.4 { what = .greet } else if far > 3, sat < 1.9 { sat += dt; what = .greet } else { send(e + o.right * 2, 1, nil); it.see = nil }
            if hypot(theirs.x - e.x, theirs.z - e.z) < 0.8 || far > 7 || s > 22 { way = .left }
        case .stays where hosting?.isAway == true:
            stand(); it.outlook = o.side + 1.9; it.feel[.longing] = 1; it.see = nil
        case .stays:
            let action = hosting?.doing?.begun.wish.action; if action != acting { acting = action; begun = t }; let age = t - begun
            switch action {
            case "Action_Romp", "Action_Tumble":
                // By turns one jumps and the other ducks, and then it goes round and round.
                let u = age.truncatingRemainder(dividingBy: 12.5), isOurs = (Int(u / 2.5) + (hosting?.doing?.begun.wish.doneBy == hosting?.side ? 0 : 1)) % 2 == 0; it.feel[.delight] = 1
                if action == "Action_Romp", u > 5 {
                    // Somebody small runs round somebody large, who turns with them.
                    let a = u * 1.3 * (Int(age / 12.5) % 2 == 0 ? 1 : -1), r = small ? max(g.aside, g.behind * 0.7) + 0.7 : max(0.95, gap * 0.5), k = small ? 0.25 : 1; let p = spot(o, cos(a) * r, sin(a) * r), q = spot(o, -cos(a) * r * k, -sin(a) * r * k - (small ? 0.3 : 0)); me.go = (p.x, p.z, 1.9); send(q, 2.1, nil); me.action = "Action_Romp"; it.see = nil
                } else { stand(); me.action = isOurs ? "Action_Hop" : "Action_Romp"; what = isOurs ? .bow : .play }
            case "Action_ChaseTogether":
                // Ours goes after the ball by itself.
                let c = scene.ballAt ?? spot(o, 0, 0.6), away = o.right * (0.3 + g.front * 0.7) - o.near * (0.35 + g.aside), d = scene.clear(c.x + away.x, c.z + away.z, 0.3); me.action = "Action_ChaseTogether"; send(V(d.x, 0, d.z), 1.9, toward(theirs, V(c.x, 0, c.z))); it.see = c; me.see = c; it.feel[.delight] = 0.9; what = .play
            case "Action_Race":
                // There and back, side by side.
                let u = age.truncatingRemainder(dividingBy: 7), to = u < 3.5 ? 2.6 : -2.6, p = spot(o, to + 0.3, 0.6), q = spot(o, to, -0.1 - g.aside); me.go = (p.x, p.z, 1.9); me.action = "Action_Race"; send(q, 2.3, nil); it.see = nil; it.feel[.delight] = 1
            case .some: stand(); me.action = "Action_Hop"; what = .play; it.feel[.delight] = 0.8
            case nil:
                let nest = hosting?.nest ?? .none, c = (t - since).truncatingRemainder(dividingBy: 9); stand(); it.feel[.curious] = 0.9
                if nest != .none {
                    // Both look at what lies between them. While there is something to be done, ours goes on with it.
                    me.see = n; it.see = n; it.nose = n + V(0, 0.15, 0); it.feel[.delight] = 0.6; if nest == .begun, done < 0.5 || c > 6 { me.action = "Action_Investigate"; me.nose = it.nose }; what = c < 4 ? .drink : .watch; if c >= 4 { it.see = ourOwn.head }
                    if nest == .egg { what = c < 5 ? .nuzzle : .greet; it.nose = n + V(0, 0.4, 0); if c >= 5 { it.see = scene.world.eye.at } }
                    let p = spot(o, -gap / 2 - 0.05, 0.1), q = spot(o, gap / 2 + 0.05, -back); me.go = (p.x, p.z, 0.85); me.face = half(toward(mine, n)); send(q, 0.8, half(toward(theirs, n)))
                } else if c > 6.4 { what = .greet; it.see = scene.world.eye.at } else if c < 2.2 { what = .sniff } else { what = .watch }
            }
        }
        if what != doing { doing = what; begun = acting == nil ? t : begun }; it.doing = what; it.age = max(0, what == .play || what == .bow ? t.truncatingRemainder(dividingBy: 2.5) : t - begun)
        // How they feel their own phone says, once a second. What of it can be seen is drawn as for everybody.
        let levels = Dictionary((hosting?.shows.levels ?? []).map { ($0.quantity, $0.level) }) { max($0, $1) }, signs = hosting?.shows.signs ?? []; if hosting != nil, var l = scene.guests.first, l.states != levels || l.signs != signs { l.states = levels; l.signs = signs; scene.guests = [l] }
        if done > 0.05 { b.also.append(SIMD4(n.x, n.y, n.z, 0.4)) }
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
        b.pitch = rows.count > 1 ? 0.36 : 0.13; b.hidesBall = true
        for r in rows {
            for i in 0..<3 { let p = at(r, i, o, scene); b.press.append((p.x, p.z, 0.36)); b.push.append(SIMD4(p.x, p.y + 0.12, p.z, 0.34)); b.also.append(SIMD4(p.x, p.y + 0.2, p.z, 0.32)) }
            // The friend has been there: their steps come in from the edge, one after another, and end before what they touched.
            if r.hasTouched { for k in 0..<Self.steps where comes(k, r) { let p = print(k, r, o, scene); b.press.append((p.x, p.z, 0.3)) } }
        }
    }
    private static let steps = 7
    private func comes(_ k: Int, _ r: Row) -> Bool { t - r.since > Double(k) * 0.18 || isSettled }
    private func print(_ k: Int, _ r: Row, _ o: Place, _ s: Encounter) -> V { let to = at(r, 2, o, s) + o.near * 0.55 - o.right * 0.2, from = to + o.right * 2.3 + o.near * 0.25, p = from + (to - from) * (Double(k) / Double(Self.steps - 1)) + o.near * (k % 2 == 0 ? 0.12 : -0.12); return V(p.x, s.world.place.land.y(p.x, p.z), p.z) }
    private func at(_ r: Row, _ i: Int, _ o: Place, _ s: Encounter) -> V { let p = spot(o, Double(i - 1) * 0.74, 1.0 - Double(r.place) * 1.8 + (i == 1 ? 0.12 : 0)); return V(p.x, s.world.place.land.y(p.x, p.z) - 0.02, p.z) }

    // ---- What a finger finds ----

    func targets(_ hosting: Hosting?, _ scene: Encounter) -> [Target] {
        guard let hosting else { return [] }; let o = place(scene), e = scene.world.eye; var l: [Target] = []
        func add(_ what: Target.What, _ p: [V], _ r: Double) { let q = p.map { scene.seen($0) }; guard let far = q.map(\.far).max(), far > 0.5, let a = q.map(\.x).min(), let b = q.map(\.x).max(), let c = q.map(\.y).min(), let d = q.map(\.y).max() else { return }; let h = r / (far * e.half), w = h / e.aspect; l.append(Target(what: what, x: (a + b) / 2, y: (c + d) / 2, wide: b - a + w, high: d - c + h)) }
        for r in rows where r.wanted && !r.isTouched && hosting.part == .signs { add(.signs(r.id), (0..<3).map { at(r, $0, o, scene) + V(0, Self.signHigh / 2, 0) }, 0.42) }
        if hosting.part == .here, !hosting.isAway, [.begun, .theirs, .ours].contains(hosting.nest) || (hosting.nest == .full && hosting.pet.hasRoom), done > 0.2 { add(.nest, [nest(scene) + V(0, 0.15, 0)], 0.6) }
        return l
    }

    // ---- To be drawn ----

    func things(_ creatures: CreatureRenderer, _ scene: Encounter) throws -> [CreatureRenderer.Thing] {
        var all: [CreatureRenderer.Thing] = []; let o = place(scene)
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
        for (i, e) in eggs.enumerated() { if shapes["egg \(i)"] == nil { shapes["egg \(i)"] = (0, try creatures.shape(ShellMesh(e))) }; all.append(.shell(shapes["egg \(i)"]!.shape, EggRows(e))) }
        return all
    }
}
