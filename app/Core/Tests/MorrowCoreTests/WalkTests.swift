// One goes by oneself (Walk.swift): by taps on what is in the picture to every place of every country and back, without a cut, and nobody else is moved by it.
import Foundation
import MorrowStandIn
import Testing
@testable import MorrowCore

@Suite struct WalkTests {
    private static let now: Second = 1_800_000_000, ids = Country.all.map(\.id)
    private static func live(_ e: inout Encounter, _ s: Double) { for _ in 0..<Int((s * 30).rounded()) { e.step(1 / 30) } }
    /// A country in which nobody is.
    private static func empty(_ id: String) -> Encounter { var e = Encounter(World(made[id] ?? Place.make(id)), Seen(now: now)); live(&e, 1); _ = e.picture(0.46); return e }
    /// Somebody is there, in that place, and does nothing of their own.
    private static func scene(_ id: String, _ place: String = "PlaceKind_Clearing") -> (Encounter, MorrowCore.Seen) {
        let l = StandIn(now: now, as: "known"); var s = l.seen; s.beings[0].place = place; s.beings[0].activity = nil; var e = Encounter(World(made[id] ?? Place.make(id)), s); e.grow(by: l); live(&e, 2); _ = e.picture(0.46); return (e, s)
    }
    /// Whether a tap there would do something, and take one to that place.
    private static func leads(_ e: Encounter, _ x: Double, _ y: Double, _ to: String) -> Bool {
        guard x > 0.04, x < 0.96, y > 0.04, y < 0.94, e.leads(x, y) == to else { return false }; switch e.under(x, y, finger: 26.0 / 852) { case .ground, .own: return true; default: return false }
    }
    /// Somebody looks round until a place is in the picture, and finds something there to tap. turned: how far they had to look round.
    private static func find(_ e: inout Encounter, _ to: String) -> (x: Double, y: Double)? {
        guard let c = e.world.spot(to) else { return nil }; let y = e.world.floor(c.x, c.z)
        for more in [0, 0.16, -0.16, 0.5, -0.5] {
            // A drag to the right turns it to the left, 0.0062 a point.
            let o = e.world.eye, want = atan2(o.at.x - c.x, o.at.z - c.z) + more, off = short(want - atan2(o.back.x, o.back.z)); if more != 0 || abs(off) > 0.12 { _ = e.act(.look(-off / 0.0062, 0), now: now); live(&e, 0.2) }
            for high in [0.02, 0.15, 0.4, 0.8, 1.4] { let q = e.world.follow.seen(V3(c.x, y + high, c.z)); if q.far > 0 { for dx in [0, 0.05, -0.05, 0.12, -0.12] { if leads(e, q.x + dx, q.y, to) { return (q.x + dx, q.y) } } } }
            for j in 0..<16 { for i in 0..<9 { let x = 0.1 + 0.1 * Double(i), y = 0.1 + 0.052 * Double(j); if leads(e, x, y, to) { return (x, y) } } }
        }
        // Once round, as anybody does who doesn't see it.
        for _ in 0..<16 { _ = e.act(.look(63, 0), now: now); live(&e, 0.2); for j in 0..<16 { for i in 0..<9 { let x = 0.1 + 0.1 * Double(i), y = 0.1 + 0.052 * Double(j); if leads(e, x, y, to) { return (x, y) } } } }
        return nil
    }
    /// One taps there, and goes. Each picture on the way is looked at. Says what life was asked.
    @discardableResult private static func go(_ e: inout Encounter, _ p: (x: Double, y: Double), _ what: String) -> [Request] {
        let r = e.taps(p, now: now, all: true); #expect(e.world.walks, "\(what): nobody sets out"); var was = e.world.eye, pictures = 0
        while e.world.walks, pictures < 300 {
            e.step(1 / 30); pictures += 1; let o = e.world.eye, far = length(o.at - was.at), turn = acos(clamp(dot(o.back, was.back), -1, 1))
            #expect(far < 0.6, "\(what): \(far) m at once, in picture \(pictures)"); #expect(turn < 0.2, "\(what): \(turn) at once, in picture \(pictures)"); #expect(o.at.y > e.world.place.land.y(o.at.x, o.at.z) + 0.02, "\(what): below the ground"); was = o
        }
        #expect(pictures > 30 && pictures < 240, "\(what): \(pictures) pictures"); let end = e.world.eye; e.step(1 / 60); #expect(length(end.at - e.world.eye.at) < 0.1, "\(what): it jumps as it arrives"); return r
    }

    /// From each place to each other one, by what is in the picture, and so back as well.
    @Test(arguments: ids) func fromEachToEach(_ id: String) throws {
        let all = Self.empty(id).world.ownPlaces; #expect(all.count >= 4, "\(all)"); var at: [String: Encounter] = [:], open = [Self.empty(id)], asked = 0
        // First to wherever one comes from where one begins, and on from there.
        while let e = open.popLast() { for to in all where at[to] == nil && e.standsIn != to { var w = e; if let p = Self.find(&w, to) { Self.go(&w, p, "\(id), to \(to)"); #expect(w.standsIn == to); if w.standsIn == to { at[to] = w; open.append(w) } } } }
        #expect(Set(at.keys) == Set(all), "\(id): never in \(Set(all).subtracting(at.keys))")
        var ways: [String: Set<String>] = [:]
        for from in all { for to in all where to != from {
            guard var w = at[from] else { continue }; guard let p = Self.find(&w, to) else { continue }
            let r = Self.go(&w, p, "\(id), \(from) to \(to)"), walks = r.filter { $0.kind == .walks }; asked += 1; ways[from, default: []].insert(to); #expect(w.standsIn == to && walks.count == 1 && walks.first?.place == to, "\(id), \(from) to \(to): \(w.standsIn ?? "nowhere")")
        } }
        // Where one place lies behind another one goes there first: two taps at most, and nobody is ever stuck. In the wood the light comes to where one is, and then one stands in it already.
        for from in all { let one = ways[from] ?? [], two = one.union(one.flatMap { ways[$0] ?? [] }); #expect(one.count >= 1, "\(id): from \(from) only to \(one)"); for to in all where to != from && !two.contains(to) { let w = at[from]!.world, a = w.spot(from)!, b = w.spot(to)!, far = hypot(a.x - b.x, a.z - b.z); #expect(far < 0.6, "\(id): no way from \(from) to \(to), \(far) m") } }
        print("WALKS", id, asked, "of", all.count * (all.count - 1))
    }
    /// One sees it without a word: stones lead away from where one is, and some of them are in the first picture.
    @Test(arguments: ids) func oneSeesWhereOneCanGo(_ id: String) {
        let t = Treads.tone[id], d = Dwelling.of(id); #expect(t != nil && t!.set < There.sets - 1 && t!.pair < 3); if let t, t.set < d.guests.count { #expect(!d.guests[t.set].glows.contains(t.pair)) }; if let t, t.set == There.sets - 3 { #expect(!d.soil.glows && t.pair < d.soil.tones.count) }
        var (e, _) = Self.scene(id); let w = e.world, l = w.stones; #expect(l.under.count >= 6 && l.under.count <= Treads.most && l.rows.count == l.under.count * 4)
        let seen = l.under.indices.filter { i in let s = l.rows[i * 4], p = V3(Double(s.x), Double(s.y) + 0.35 * Double(s.w), Double(s.z)), q = w.follow.seen(p); return q.far > 0 && q.x > 0.05 && q.x < 0.95 && q.y > 0.1 && q.y < 0.95 && w.floor(p.x, p.z) < p.y && w.place.hides(w.eye.at, [p]) == 0 }.count
        #expect(seen >= 3, "\(id): \(seen) of \(l.under.count) are in the picture"); print("STONES", id, l.under.count, seen)
        #expect(e.picture(0.46).guests!.lists.contains(l.rows)); for p in w.paths { #expect(zip(p, p.dropFirst()).allSatisfy { length($1 - $0) < 1.2 }, "\(id): a path has a gap") }
    }
    /// What is tapped answers, one goes, and whoever lives there stays and isn't asked for anything. Alone there, one can call, and nothing else.
    @Test func nobodyIsMovedByIt() throws {
        var (e, _) = Self.scene("wind"); let at = e.figure!.at, was = e.world.sounds.taps, p = try #require(Self.find(&e, "PlaceKind_Tarn")); let r = Self.go(&e, p, "to the tarn")
        #expect(e.world.sounds.taps > was && e.standsIn == "PlaceKind_Tarn" && e.isApart && length(e.figure!.at - at) < 0.5); #expect(r.filter { $0.kind == .walks }.count == 1 && !r.contains { $0.act == Act.call }, "\(r.map { "\($0.kind) \($0.act?.rawValue ?? "")" })"); #expect(e.buttons() == [Push(.call)])
        let eye = e.world.eye.at, c = e.world.spot("PlaceKind_Tarn")!; #expect(hypot(eye.x - c.x, eye.z - c.z) < 7); Self.live(&e, 20); #expect(length(e.world.eye.at - eye) < 1.5 && e.isApart)
        // And back, the same way.
        let back = try #require(Self.find(&e, "PlaceKind_Clearing")); let q = Self.go(&e, back, "back"); #expect(!e.isApart && e.away.stand == nil && e.standsIn == "PlaceKind_Clearing" && q.contains { $0.kind == .walks && $0.place == "PlaceKind_Clearing" }); let m = e.world.follow.seen(e.figure!.middle); #expect(m.far > 0 && m.x > 0.1 && m.x < 0.9 && m.y > 0.1 && m.y < 0.95, "\(m)")
    }
    /// A drag looks round on the way, at once, and stops nobody.
    @Test func oneLooksRoundOnTheWay() throws {
        var (e, _) = Self.scene("wind"); let p = try #require(Self.find(&e, "PlaceKind_Tarn")); e.taps(p, now: Self.now); Self.live(&e, 1.5); #expect(e.world.walks); var still = e; let at = e.world.eye.at; _ = e.act(.look(160, 0), now: Self.now); e.step(1 / 60); still.step(1 / 60)
        #expect(acos(clamp(dot(e.world.eye.back, still.world.eye.back), -1, 1)) > 0.8); Self.live(&e, 7); #expect(!e.world.walks && e.standsIn == "PlaceKind_Tarn" && length(e.world.eye.at - at) > 3)
    }
    /// Called from there, it comes as far as that, and then one is with it again and the eye goes after it.
    @Test func calledItComes() throws {
        var (e, s) = Self.scene("wind"); let p = try #require(Self.find(&e, "PlaceKind_Tarn")); Self.go(&e, p, "to the tarn"); let stand = try #require(e.away.stand).at; let r = e.act(.call(nil), now: Self.now); #expect(r.count == 1 && r[0].act == Act.call && r[0].kind == .act, "a call carries, and nobody is moved by it")
        // It has made up its mind, and sets off. Life counts it as there only 15 s later, and then nothing begins anew.
        let was = e.figure!.at; s.now += 2; s.beings[0].next = Activity(id: 0, action: "Action_ComeWhenCalled", doer: 1, began: s.now + 15, ends: s.now + 15, answers: Act.call.rawValue); e.tell(s); Self.live(&e, 4); #expect(hypot(e.figure!.at.x - was.x, e.figure!.at.z - was.z) > 0.8, "it waits until it is there"); let on = e.who?.activity
        s.now += 15; s.beings[0].next = nil; s.beings[0].place = "PlaceKind_Tarn"; s.beings[0].activity = Activity(id: 900, action: "Action_ComeWhenCalled", doer: 1, began: s.now, ends: s.now + 60, answers: Act.call.rawValue); let half = e.figure!.at; e.tell(s); #expect(e.who?.activity?.id == on?.id && e.who?.activity?.began == on?.began && length(e.figure!.at - half) < 0.01); var n = 0; while e.away.stand != nil, n < 60 { Self.live(&e, 1); n += 1 }
        let f = e.figure!.at; #expect(e.away.stand == nil && !e.isApart && hypot(f.x - stand.x, f.z - stand.z) < 4.5, "after \(n) s it is at \(f)")
    }
    /// However large whoever comes is: it stops where all of it is in the picture, and that soon.
    @Test(arguments: [("umber", 60.0), ("pip", 40), ("pip", 0.5)]) func allOfItIsSeen(_ who: (String, Double)) throws {
        var l = StandIn(now: Self.now, as: "known").seen; l.beings[0].hatched = Self.now - Second(who.1 * 86400); l.beings[0].activity = nil; var e = Encounter(World(Place.make("wind")), l); for n in e.needs { e.grown(Outer(Form(drawn: who.0, day: who.1)!, few: n.few, hatches: n.hatches, lies: n.lies), for: n.id) }; Self.live(&e, 1)
        _ = e.goes(to: "PlaceKind_Tarn", now: Self.now); Self.live(&e, 8); #expect(e.isApart); _ = e.act(.call(nil), now: Self.now); var s = e.seen; s.now += 2; s.beings[0].next = Activity(id: 0, action: "Action_ComeWhenCalled", doer: 1, began: s.now + 15, ends: s.now + 15, answers: Act.call.rawValue); e.tell(s); var joined: Int?
        for i in 1...32 { Self.live(&e, 1); if joined == nil, e.away.stand == nil { joined = i } }; let f = e.figure!, w = f.wide(e.world.eye.right), q = [f.middle + e.world.eye.right * w, f.middle - e.world.eye.right * w, f.head, V3(f.middle.x, f.at.y + f.tall, f.middle.z)].map { e.world.follow.seen($0) }
        #expect((joined ?? 99) <= (who.1 < 1 ? 29 /* on legs half a day old it is far */ : 16) && q.allSatisfy { $0.far > 0 && $0.x > 0 && $0.x < 1 && $0.y > 0.05 && $0.y < 1 }, "\(who): with it after \(joined ?? 99) s, \(q.map { [$0.x, $0.y] })")
    }
    /// It can't come. Then one looks to where it is, and hears it from there.
    @Test func calledItStays() throws {
        var (e, _) = Self.scene("wind"); let p = try #require(Self.find(&e, "PlaceKind_Tarn")); Self.go(&e, p, "to the tarn"); _ = e.act(.look(260, 0), now: Self.now); Self.live(&e, 0.5); _ = e.act(.call(nil), now: Self.now); let taps = e.world.sounds.taps; for _ in 0..<9 { Self.live(&e, 1); #expect(!e.asks(now: Self.now).contains { $0.kind == .walks }, "one stays where one is") }
        let q = e.world.follow.seen(e.figure!.middle); #expect(e.isApart && q.far > 0 && q.x > 0.1 && q.x < 0.9, "\(q)"); #expect(e.world.sounds.taps > taps)
    }
    /// It doesn't come, and one calls once more: then one goes to it.
    @Test func calledTwice() throws {
        var (e, _) = Self.scene("wind"); let p = try #require(Self.find(&e, "PlaceKind_Tarn")); Self.go(&e, p, "to the tarn"); _ = e.act(.call(nil), now: Self.now); Self.live(&e, 9); #expect(e.isApart && !e.world.walks); let r = e.act(.call(nil), now: Self.now); #expect(r.first?.kind == .walks && r.first?.place == e.who?.place && e.world.walks); Self.live(&e, 8); let q = e.world.follow.seen(e.figure!.middle); #expect(!e.isApart && e.away.stand == nil && q.far > 0 && q.x > 0.05 && q.x < 0.95, "\(q)")
    }
    /// Whoever feeds them or lays a hand on them is with them.
    @Test func whoGivesIsThere() throws {
        var (e, _) = Self.scene("wind"); let p = try #require(Self.find(&e, "PlaceKind_Tarn")); Self.go(&e, p, "to the tarn"); let r = e.act(.give(.fruit), now: Self.now); #expect(r.contains { $0.act == Act.feed } && !r.contains { $0.kind == .walks } && e.world.walks); Self.live(&e, 7.5); #expect(!e.isApart && e.away.stand == nil && !e.world.walks)
    }
    /// Without a finger it goes by words: one for each place but the one where one is, and each has a name.
    @Test(arguments: ids) func byAWord(_ id: String) throws {
        var (e, _) = Self.scene(id); func roads() -> [String] { e.buttons(all: true).compactMap { if case .word(.go(let p)) = $0.what { p } else { nil } } }; let l = roads(); #expect(l.count >= e.world.ownPlaces.count - 1, "\(l)")
        for p in e.world.ownPlaces { #expect(Words.all.place(p) != "somewhere" && Words.all.word(.go(p), in: id).count > 3, "\(p)") }; let to = try #require(l.first), r = e.act(try #require(Word.go(to).deed()), now: Self.now); #expect(r.contains { $0.kind == .walks && $0.place == to }); Self.live(&e, 8); #expect(e.standsIn == to && !roads().contains(to)); #expect(e.act(.goTo("PlaceKind_Nowhere"), now: Self.now).isEmpty)
    }
    /// The ground at one's feet still calls, an egg isn't left, and the sky leads nowhere.
    @Test func whatLeadsNowhere() {
        var (e, _) = Self.scene("wind"); let f = e.figure!; var calls = 0
        for a in stride(from: 0.0, to: 6.2, by: 0.7) { let x = f.at.x + sin(a) * 1.1, z = f.at.z + cos(a) * 1.1, q = e.world.follow.seen(V3(x, e.world.place.land.y(x, z), z)); if case .ground = e.under(q.x, q.y, finger: 26.0 / 852) { calls += 1; #expect(e.leads(q.x, q.y) == nil) } }; #expect(calls > 0); #expect(e.leads(0.5, 0.02) == nil)
        _ = e.picture(0.46); let l = StandIn(now: Self.now, as: "egg"); var egg = Encounter(World(Place.make("wind")), l.seen); egg.grow(by: l); Self.live(&egg, 1); for j in 0..<12 { for i in 0..<6 { #expect(egg.leads(0.1 + 0.15 * Double(i), 0.08 * Double(j)) == nil) } }
    }
}
