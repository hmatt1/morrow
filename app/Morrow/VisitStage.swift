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

    /// How far somebody reaches from where they stand: ahead with their nose (horns can go much further), behind, to each side and up. A guest can be much larger than ours.
    private struct Reach { var front = 0.5, behind = 0.5, aside = 0.25, tall = 0.5; init() {}; init(_ f: Figure) { front = min(f.front, f.reach + 0.15); behind = -f.behind; aside = max(f.right, -f.left); tall = f.tall } }
    private enum Way { case comes, stays, leaves, left }
    private struct Row { let signs: [String], id: Int; var grown = 0.0, wanted = true, isTouched = false, hasTouched = false, since = 0.0, place = 0 }
    /// One of the small things in between, and since when.
    private struct Small { var doing: Doing?, since = 0.0; mutating func age(_ d: Doing?, _ t: Double) -> Double { if d != doing { doing = d; since = t }; return d == .play || d == .bow ? t.truncatingRemainder(dividingBy: 2.5) : t - since } }

    /// The guest as they came, and ours, each as they stood then: who bows or jumps doesn't need another place for that.
    private var guest: Reach?, ours = Reach(), its = Small(), my = Small(), acting: String?, begun = 0.0, isSet = false
    private var way = Way.comes, t = 0.0, since = 0.0, rows: [Row] = [], sat = 0.0, looked = 0.0, from = V.zero, eggs: [Egg] = []
    /// The nest: how far each side of it is built, how many handfuls lie on each and since when the last one falls, and since when a finger is on it. Since when the two stand at it with nothing to do.
    private var built = (ours: 0.0, theirs: 0.0), laid = (ours: 0, theirs: 0), fell = (ours: -9.0, theirs: -9.0), dipped = -9.0, was = Hosting.Nest.none, atIt = 0.0, scrapes = 0.0, notes: [EggNote] = []
    /// The newest egg isn't there yet: it comes up out of the straw once both sides have met. 0 to 1.
    private var comes = 1.0
    private var done: Double { max(built.ours, built.theirs) }
    private var shapes: [String: (key: Int, shape: CreatureRenderer.Shape)] = [:], clays: [String: Clay] = [:]
    /// Nobody walks in: whoever is there is there already. For pictures.
    private let isSettled: Bool
    init(isSettled: Bool = false) { self.isSettled = isSettled }

    /// Whoever comes is one of those who are there from now on, and seen as soon as they have a body. Only the first one counts.
    func comes(_ name: String?, _ scene: inout Encounter) {
        guard scene.guests.isEmpty else { return }
        let o = place(scene), p = isSettled ? spot(o, 0.5, -2.1) : spot(o, 4.6, -1.2), at = scene.clear(p.x, p.z, 0.6); var c = Beside.Cue(); c.from = (at.x, at.z, o.side - (isSettled ? 0.4 : 1.57)); var b = scene.beside ?? Beside(); b.cues[Self.guest] = c; scene.beside = b
        scene.guests = [Being(id: Self.guest, name: name, stage: "LifeStage_Adult", hatched: scene.seen.now - 60 * 86400, place: "PlaceKind_Clearing")]; guest = nil; way = isSettled ? .stays : .comes; since = t
    }
    /// A finger has come down on the nest: it gives at once, rustles, and the hand feels it. Nothing has been decided by that.
    func dips() { dipped = t; notes.append(EggNote(kind: .straw, loud: 0.5, high: Double.random(in: 0.9...1.15), felt: true)) }
    /// And it has been tapped: a handful of straw falls on our side.
    func helps() { if t - dipped > 1.2 { dips() }; laid.ours += 1; fell.ours = t }
    /// Eggs that lie in the nest, by now or from a visit before this one. isNew: the last one has only just been agreed on.
    func lies(_ eggs: [Egg], isNew: Bool = false, _ scene: Encounter) {
        comes = isNew && !isSettled ? 0 : 1
        let land = scene.world.place.land, ground = Ground { land.y($0, $1) }, n = nest(scene); shapes = shapes.filter { !$0.key.hasPrefix("egg") }
        self.eggs = eggs.suffix(3).enumerated().map { i, egg in var e = egg; let a = Double(i) * 2.1, d = eggs.count > 1 ? 0.17 : 0; e.put(n.x + cos(a) * d, n.z + sin(a) * d, heading: 0.5 + a, ground); return e }
        if !eggs.isEmpty, comes == 1 { built = (1, 1) }
    }
    /// One is in another country, and there is no nest in this one yet.
    func goesOn() { eggs = []; built = (0, 0); laid = (0, 0); comes = 1; shapes = shapes.filter { $0.key != "nest" && !$0.key.hasPrefix("egg") } }
    /// How many eggs it shows itself.
    var many: Int { eggs.count }
    /// It is over, and somebody else can come. The nest stays.
    func clears() { guest = nil; way = .comes; sat = 0; looked = 0; rows = []; if eggs.isEmpty { laid = (0, 0) } }
    /// The guest is out of the picture, and nothing of the visit is to be seen any more but the nest.
    var isOver: Bool { rows.allSatisfy { $0.grown < 0.02 } && (guest == nil || way == .left) }

    // ---- Where everything is ----

    private struct Place { let x, z, side: Double, right, near: V, edge: V }
    private func place(_ s: Encounter) -> Place { let c = s.clearing, r = V(cos(c.side), 0, -sin(c.side)), n = V(sin(c.side), 0, cos(c.side)), e = s.clear(c.x + r.x * 7 - n.x * 1.5, c.z + r.z * 7 - n.z * 1.5, 0.6); return Place(x: c.x, z: c.z, side: c.side, right: r, near: n, edge: V(e.x, 0, e.z)) }
    private static func flat(_ v: V) -> V { v / max(1e-6, v.dot(v).squareRoot()) }
    /// So far to the right of the middle, and so far towards us.
    private func spot(_ o: Place, _ right: Double, _ near: Double) -> V { V(o.x, 0, o.z) + o.right * right + o.near * near }
    private func nest(_ s: Encounter) -> V { let o = place(s), n = spot(o, 0.05, 1.05), c = s.clear(n.x, n.z, 0.5); return V(c.x, s.world.place.land.y(c.x, c.z), c.z) }
    private static let nestWide = 0.5, signHigh = 0.62, fromBehind = 1.05

    // ---- From one moment to the next ----

    func step(_ dt: Double, _ hosting: Hosting?, _ scene: inout Encounter) {
        t += dt; let o = place(scene), land = scene.world.place.land, ground = Ground { land.y($0, $1) }, n = nest(scene), host = scene.who?.id; var b = Beside(), me = Beside.Cue(), it = Beside.Cue(); let was = scene.beside != nil
        // Without a visit it is an ordinary day, and the nest only lies there.
        defer {
            if let host { b.cues[host] = me }; if !scene.guests.isEmpty { b.cues[Self.guest] = it }; let isOn = hosting != nil || !scene.guests.isEmpty || !isOver; scene.beside = isOn ? b : nil
        }
        for i in eggs.indices { eggs[i].step(dt, t, ground) }; scene.nest = eggs.isEmpty ? nil : Spot(n.x, n.z)
        signs(dt, hosting, &b, scene, o)
        build(dt, hosting, &scene, atOnce: isSettled && !was); if done > 0.02 { b.press.append((n.x, n.z, Self.nestWide * 1.5)); b.push.append(SIMD4(n.x, n.y + 0.1, n.z, Self.nestWide * 1.25)) }

        guard hosting != nil || !scene.guests.isEmpty else { return }
        guard let they = scene.figure(of: Self.guest), let ourOwn = scene.figure else {
            // Nobody has come yet. Ours stands a little way back, and looks out to where somebody could come from.
            if hosting == nil { scene.guests = [] }; it.from = scene.beside?.cues[Self.guest]?.from
            let at = hosting?.part == .signs ? spot(o, -0.55, -1.15 - 1.45 * Double(max(0, rows.count - 1))) : spot(o, 0, -0.3); me.go = (at.x, at.z, 0.85); me.face = o.side + (sin(t * 0.35) > 0.55 ? 0.3 : 1.15); me.see = o.edge + V(0, 1, 0); return
        }
        if guest == nil { guest = Reach(they); ours = Reach(ourOwn); since = t }; let g = guest!
        if way == .stays || way == .comes, hosting?.part.isOver ?? true { way = .leaves; since = t; from = they.at }
        let mine = V(ourOwn.at.x, 0, ourOwn.at.z), theirs = V(they.at.x, 0, they.at.z), gap = max(ours.front, 0.5) + g.front + 0.25, small = g.tall > ours.tall * 1.7, back = max(0.1, g.aside * 0.8) + (done > 0.05 ? 0.25 : 0)
        // Somebody large stands behind ours and looks at us over it, and ours has the grass before it for itself. Seen from the side it would hide ours, and be wider than the picture.
        let deep = g.front + 0.75, over = spot(o, 0.4, 0.3 - deep), eye = scene.world.eye.at
        /// The small things the two do in between.
        var what: Doing?, mineToo: Doing?; it.see = ourOwn.head; me.see = they.head
        func toward(_ a: V, _ c: V) -> Double { atan2(c.x - a.x, c.z - a.z) }
        func off(_ a: Double) -> Double { abs(atan2(sin(a - they.heading), cos(a - they.heading))) }
        /// Half to the other, and half to us.
        func half(_ a: Double) -> Double { a + atan2(sin(o.side - a), cos(o.side - a)) * 0.34 }
        func lead(_ p: V, _ quick: Double, _ face: Double?) { me.go = (p.x, p.z, quick); me.face = face }
        func send(_ p: V, _ quick: Double, _ face: Double?) { let q = scene.clear(p.x, p.z, they.room + 0.1); it.go = (q.x, q.z, quick); it.face = face }
        func stand() {
            if small { lead(spot(o, -0.45, 0.3), 0.85, o.side + 0.95); send(over, 0.8, half(toward(theirs, mine))) } else { lead(spot(o, -gap / 2, -back * 0.3), 0.85, half(toward(mine, theirs))); send(spot(o, gap / 2, -back), 0.8, half(toward(theirs, mine))) }
        }

        switch way {
        case .left: scene.guests = []; return
        case .comes:
            // It walks in and stops on the way to take it all in. Ours looks up, and then goes to meet it.
            let s = t - since, r = small ? over : spot(o, gap / 2, -back), stops = looked < 2.4 && hypot(theirs.x - r.x, theirs.z - r.z) < 1.7; if stops { looked += dt; what = .sniff; it.see = nil } else { send(r, min(1.5, 0.9 / min(1, g.tall)), half(toward(theirs, mine))) }
            lead(small ? spot(o, -0.45, 0.3) : spot(o, -gap / 2, 0), 0.85, toward(mine, theirs)); it.feel[.curious] = 1; me.feel[.curious] = 1; b.waits = 2.3 + g.front; if looked >= 2.4, !stops, !they.going || s > 16 { way = .stays; since = t }
        case .leaves:
            // Home the way it came. After a few steps it stops, turns half round and looks back, at ours and then at us. Whatever came between them, it does.
            let s = t - since, far = hypot(theirs.x - o.x, theirs.z - o.z), e = o.edge; me.face = toward(mine, theirs); it.feel[.delight] = 0.2; if hosting?.isOwed == true { me.see = n }; if sat < 2.8 { b.waits = 99 }
            if hosting?.part == .over(.parted), s < 1.4 { what = .greet; mineToo = .greet } else if sat < 2.8, sat > 0 || hypot(theirs.x - from.x, theirs.z - from.z) > 0.7 {
                let a = o.side + (small ? 0.3 : 0.75), turned = off(a) < 0.5; sat += dt * (turned ? 1 : 0.3); it.face = a; what = turned ? .greet : nil; if sat > 1.5 { it.see = eye }
            } else { send(e + o.right * 2, min(1.5, 1 / min(1, g.tall)), nil); it.see = nil }
            if hypot(theirs.x - e.x, theirs.z - e.z) < 0.8 || far > 4.4 + g.behind || s > 22 { way = .left }
        case .stays where hosting?.isAway == true:
            stand(); it.outlook = o.side + 1.9; it.feel[.longing] = 1; it.see = nil
        case .stays:
            let wish = hosting?.doing?.begun.wish, action = wish?.action; if action != acting { acting = action; begun = t; isSet = false }
            switch action {
            case let action?:
                // Both act it out, each its own part, and go where it takes them (app/Beasts, DRAWING.md). Here is only said where it begins, and that is what it is played
                // round: with somebody large behind ours. Whoever is still elsewhere goes there first, but nobody waits long for that.
                if !isSet { stand(); isSet = t - begun > 2.5 || (!they.going && !ourOwn.going && [(me.go, mine), (it.go, theirs)].allSatisfy { g, at in g.map { hypot($0.x - at.x, $0.z - at.z) < 0.9 } ?? true }) }
                guard isSet else { what = .watch; mineToo = .watch; break }
                let isOurs = wish?.doneBy == hosting?.side; me.go = nil; it.go = nil; me.face = nil; it.face = nil; me.action = action; it.action = action; me.with = Self.guest; it.with = host; me.itself = isOurs; it.itself = !isOurs; me.left = isSettled ? (action == "Action_Race" ? max(0, 16 - (t - begun)) : nil) : hosting?.goesOnFor; it.left = me.left // in a still nothing ever ends, but for a race that is half of it
                // Away from us and back: side by side nobody runs before the other, and one sees who comes first. Somebody large runs behind ours anyway, across the picture.
                if action == "Action_Race", !small { let end = spot(o, 0.4, -3.9); me.spot = end; it.spot = end }
                if action == "Action_Race" { b.waits = 7 } // whoever is ahead is in the picture, too
                guard action == "Action_ChaseTogether", let c = scene.ballAt else { break }; me.thing = scene.ballId; it.thing = scene.ballId; b.also.append(SIMD4(c.x, c.y, c.z, 0.3))
                // Both push one ball, and somebody large who stands over it hides it and ours. So they are after it from behind, whichever of the two is further back.
                if small { let m = V(o.x, 0, o.z), flat = V(c.x, 0, c.z); send(spot(o, (flat - m).dot(o.right) * 0.7 + 0.3, min((flat - m).dot(o.near), (mine - m).dot(o.near)) - deep), 1.9, toward(theirs, flat)); it.see = c; it.feel[.delight] = 0.9; what = .play }
            case nil:
                let nest = hosting?.nest ?? .none, c = (t - since).truncatingRemainder(dividingBy: 9); it.feel[.curious] = 0.9
                if case .won(let isOurs) = hosting?.moment?.what {
                    // Whoever was there first jumps about in front and looks at us. The other lies in the grass and has to get its breath back.
                    let first = spot(o, -0.1, 0.15), last = small ? over : spot(o, gap * 0.8, -0.9 - g.aside * 0.5); it.feel[.delight] = isOurs ? 0.2 : 1; it.feel[.tiredness] = isOurs ? 0.7 : 0; me.feel[.delight] = isOurs ? 1 : 0.2; me.feel[.tiredness] = isOurs ? 0 : 0.7; b.hidesBall = true
                    lead(isOurs ? first : small ? spot(o, -0.55, 0.3) : spot(o, -gap * 0.8, -0.8), 0.85, isOurs ? o.side + 0.35 : small ? o.side + 0.95 : half(toward(mine, theirs))); send(isOurs || small ? last : first, 1.2, isOurs ? half(toward(theirs, mine)) : o.side - 0.2)
                    what = isOurs ? .mind : .play; mineToo = isOurs ? .play : .mind; if isOurs { me.see = eye } else { it.see = eye }; break
                }
                if nest == .none { stand(); if c > 6.4 { what = .greet; it.see = eye } else { what = c < 2.2 ? .sniff : .watch }; break }
                // Both look at what lies between them. Somebody large doesn't put its nose to it: its head would hide all of it. While there is something to be done, ours goes on with it.
                me.see = n; it.see = n; it.nose = n + V(0, nest == .egg ? 0.55 : 0.3, 0); me.nose = it.nose; b.hidesBall = true; what = c < 5.5 && !small ? .drink : .watch; if nest != .egg, nest != .agreed, done < 0.2 || c > 6 { me.action = "Action_Investigate"; mineToo = .drink } else { mineToo = .watch }
                // They scrape, and one hears it. Whoever helps is looked at, and that makes both glad. If nobody does, a hand shows once that one can.
                if nest != .egg, c > 6, t > scrapes { scrapes = t + 1.1; notes.append(EggNote(kind: .straw, loud: 0.16, high: 1.1, felt: false)) }; atIt += dt; if hosting?.canHelp == true, atIt < 13.5 { b.shows = n + V(0, 0.12, 0) }
                let helped = t - max(fell.ours, fell.theirs); if helped > 0.15, helped < 1.7 { me.feel[.delight] = 1; it.feel[.delight] = 1; me.see = eye; it.see = helped > 0.7 ? eye : n; mineToo = .play; what = small ? .watch : .play }
                if nest == .egg, c >= 5.5 { what = .greet; it.see = eye }
                // Each stands so far off that its nose just comes to the straw. Somebody large stands behind it and looks at us over it, the others to its right.
                let m = V(n.x, 0, n.z), l = ours.front * 0.92 + Self.nestWide * 0.75, r = they.reach + Self.nestWide * 0.7, aslant = small ? 0.16 : 0.85, taller = max(0, g.tall - ours.tall)
                // Ours comes from a little behind it, too, and so one sees its face.
                let here = m - o.right * (l * cos(Self.fromBehind)) - o.near * (l * sin(Self.fromBehind)), there = m + o.right * (r * sin(aslant) + (small ? 0.3 : 0)) - o.near * (r * cos(aslant) + 0.1)
                lead(here, 0.85, toward(mine, n)); send(there, 0.8, toward(theirs, n))
                // All of ours is in the picture, and the head of the other, wherever they are on their way by now. The nest lies between them, and seldom in the middle.
                let way = Self.flat(m - here), head = (there + Self.flat(m - there) * they.reach - m).dot(o.right), face = min(small ? 0.42 : 0.6, g.aside)
                let ends = [0.0, ours.front, -ours.behind * 0.8].map { (here + way * $0 - m).dot(o.right) }, a = min(ends.min()! - 0.05, head - face, -Self.nestWide), z = max(ends.max()!, head + face, Self.nestWide)
                let off = max((nest == .egg ? 4.2 : 4.6) + min(2.2, taller * 0.9), (z - a) / (2 * scene.world.eye.half * scene.world.eye.aspect * 0.97)), mid = m + o.right * ((a + z) / 2)
                b.close = (V(mid.x, n.y + 0.3, mid.z), off, 0.85 + min(0.5, taller * 0.25)); b.pitch = 0.07 // the sky stays free for what is said
            }
        }
        it.doing = what; it.age = its.age(what, t); me.doing = mineToo; me.age = my.age(mineToo, t)
        // How they feel their own phone says, once a second. What of it can be seen is drawn as for everybody.
        let levels = Dictionary((hosting?.shows.levels ?? []).map { ($0.quantity, $0.level) }) { max($0, $1) }, signs = hosting?.shows.signs ?? []; if hosting != nil, var l = scene.guests.first, l.states != levels || l.signs != signs { l.states = levels; l.signs = signs; scene.guests = [l] }
        if done > 0.05 { b.also.append(SIMD4(n.x, n.y, n.z, 0.4)) }
    }

    // ---- The nest ----

    /// The two scrape it together straw by straw. Whoever taps it has their own side built at once, and the other one stays open. Without a second tap it is blown away after the visit.
    private func build(_ dt: Double, _ hosting: Hosting?, _ scene: inout Encounter, atOnce: Bool) {
        let nest = hosting?.nest ?? .none, heap = 0.24, half = 0.87, open = 0.07; var to: (Double, Double) = switch nest { case .none: hosting?.isOwed == true ? (1, 1) : (0, 0); case .begun: (heap, heap); case .theirs: (open, half); case .ours: (half, open); case .agreed, .egg: (1, 1) }; if !eggs.isEmpty { to = (1, 1) }; if scene.nestled > 0 { to = (1, 1); if t < 2 { built = (1, 1) } } // it stays as long as an egg of life's lies in it
        if nest != was {
            // Their handful falls from the other side, and one hears it.
            if nest == .theirs || was == .ours && [.agreed, .egg].contains(nest) { laid.theirs += 1; fell.theirs = atOnce ? -9 : t; if !atOnce { notes.append(EggNote(kind: .straw, loud: 0.35, high: 0.9, felt: false)) } }
            if atOnce, [.ours, .agreed, .egg].contains(nest) { laid = (1, nest == .ours ? 0 : 1) }; if nest == .begun { laid = (0, 0) }; was = nest; atIt = 0
        }
        func toward(_ x: Double, _ to: Double) -> Double { x + min(max(to - x, -dt * 0.9), dt * (atOnce ? 99 : to > heap && x < 1 ? 1.7 : 0.22)) }
        built = (toward(built.ours, to.0), toward(built.theirs, to.1))
        if comes < 1, min(built.ours, built.theirs) > 0.98, t - max(fell.ours, fell.theirs) > 0.9 { if comes == 0 { notes += [EggNote(kind: .thud, loud: 0.5, high: 0.8, felt: false), EggNote(kind: .straw, loud: 0.8, high: 0.8, felt: true)] }; comes = min(1, comes + dt / 0.7) }
        for n in notes { scene.hear(n) }; notes = []
    }
    /// How far somebody's handful still has to fall, and how far all of it gives under a finger.
    private func falls(_ since: Double) -> Double { let x = (t - since) / 0.24; return x < 1 ? 0.9 * (1 - x * x) : 0 }
    private var gives: Double {
        func bounce(_ x: Double, _ much: Double) -> Double { x > 0 && x < 0.7 ? much * exp(-x * 7) * cos(x * 22) : 0 }
        return bounce(t - dipped, 0.24) + bounce(t - max(fell.ours, fell.theirs) - 0.24, 0.12)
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
        b.close = (V(m.x, m.y + 0.2, m.z), 5.7 + 1.5 * (n - 1), 0.62 + 0.1 * (n - 1)); b.pitch = n > 1 ? 0.42 : 0.16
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
        if hosting.part == .here, !hosting.isAway, [.begun, .theirs, .ours].contains(hosting.nest), done > 0.12 { add(.nest, [nest(scene) + V(0, 0.15, 0)], 0.6) }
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
        if done > 0.02 { 
            let n = nest(scene), a = Int(built.ours * 60), b = Int(built.theirs * 60), up = (Int(falls(fell.ours) * 50), Int(falls(fell.theirs) * 50)), low = Int(gives * 100); var k = Hasher(); for x in [a, b, laid.ours, laid.theirs, up.0, up.1, low] { k.combine(x) }
            try shape("nest", k.finalize()) { Clay.nest(Double(a) / 60, Double(b) / 60, laid: laid, falls: (Double(up.0) / 50, Double(up.1) / 50)).standing(n, heading: o.side, size: Self.nestWide * (1 + 0.0025 * Double(low)), grown: 1 - 0.01 * Double(low), sways: 0) }
        }
        // It comes up out of the straw, a little too far, and settles. Until then the two bend over it.
        for (i, e) in eggs.enumerated() { let come = i == eggs.count - 1 ? comes : 1, rises = come >= 1 ? 1 : come * come * (3 - 2 * come) * (1 + 0.55 * sin(.pi * come)); if rises < 0.03 { continue }; if shapes["egg \(i)"] == nil { shapes["egg \(i)"] = (0, try creatures.shape(ShellMesh(e))) }; all.append(.shell(shapes["egg \(i)"]!.shape, EggRows(e, swell: rises * max(1, 0.56 / Double(e.shell.high))))) } // a small one would be lost in there
        return all
    }
}

private extension Hosting.Part { var isOver: Bool { if case .over = self { true } else { false } } }
private extension SIMD3<Double> { func dot(_ o: Self) -> Double { (self * o).sum() } }
