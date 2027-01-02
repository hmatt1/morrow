// From one country to another (Beyond.swift): from each of the ten to each other one and back, with somebody who comes along and somebody who stays.
import Foundation
import MorrowStandIn
import Testing
@testable import MorrowCore

@Suite struct BeyondTests {
    private static let now: Second = 1_800_000_000, ids = Country.all.map(\.id)
    private static func land(_ id: String) -> Place { made[id] ?? Place.make(id) }
    private static func live(_ e: inout Encounter, _ s: Double) { for _ in 0..<Int((s * 30).rounded()) { e.step(1 / 30) } }
    /// Somebody who lives in that country, by the real name of a place there, as life says it. Nobody does anything by themselves.
    private static func lives(_ country: String, at place: String? = nil) -> (StandIn, Seen) {
        let l = StandIn(now: now, as: "known"); var s = l.seen; s.beings = [s.beings[0]]; s.beings[0].place = place ?? Ring.of(country)!.on; s.beings[0].activity = nil; s.things = []; s.family = [Kin(id: 1, name: "Pip", born: now - 41 * 86400, country: country)]; return (l, s)
    }
    private static func scene(_ id: String, _ s: Seen, _ l: StandIn) -> Encounter { var e = Encounter(World(land(id)), s.there(id)); e.grow(by: l); live(&e, 1); _ = e.picture(0.46); return e }
    /// The eye goes on until it is there. Each picture on the way is looked at.
    private static func walks(_ e: inout Encounter, _ what: String) {
        var was = e.world.eye, n = 0; while e.world.walks, n < 300 { e.step(1 / 30); n += 1; let o = e.world.eye; #expect(length(o.at - was.at) < 0.6 && acos(clamp(dot(o.back, was.back), -1, 1)) < 0.2, "\(what): it jumps in picture \(n)"); #expect(o.at.y > e.world.place.land.y(o.at.x, o.at.z) + 0.02, "\(what): below the ground"); was = o }; #expect(n < 240, "\(what): \(n) pictures")
    }
    /// As Game.swift does it: one walks out, and comes in over there, where whoever lives there is.
    private static func go(_ e: inout Encounter, to id: String, _ s: Seen, _ l: StandIn) -> [Request] {
        let from = e.world.place.country.id, place = s.there(id).beings.first?.place ?? Ring.entrance(id, from: from), r = e.leaves(to: id, place: place, now: now, walking: true); #expect(e.world.walks && e.isSettingOut && !e.mayLeave, "\(from) to \(id)"); var n = 0; while e.isSettingOut, n < 300 { e.step(1 / 30); n += 1 }; #expect(n > 20 && n < 200, "\(from) to \(id): \(n) pictures on the way out")
        var w = Encounter(World(land(id)), s.there(id), kept: e.kept); w.grow(by: l); w.arrives(from: from, walking: true); #expect(w.world.walks); w.step(1 / 30); walks(&w, "\(from) into \(id)"); e = w; return r
    }

    /// One ring, and all ten are in it. Each place is one of that country's own, and belongs to no other.
    @Test func theyHangTogether() {
        #expect(Set(Ring.all.map(\.id)) == Set(Self.ids) && Ring.all.count == 10); var id = "wind", seen: [String] = []; for _ in 0..<10 { seen.append(id); #expect(Ring.before(Ring.next(id)) == id); id = Ring.next(id) }; #expect(id == "wind" && Set(seen).count == 10)
        for r in Ring.all { let own = Nature.all.homes[r.id]!.places.keys; #expect(own.contains(r.on) && own.contains(r.back) && r.on != r.back && own.allSatisfy { Ring.country(of: $0) == r.id }, "\(r.id)"); #expect(Ring.entrance(r.id, from: Ring.next(r.id)) == r.on && Ring.entrance(r.id, from: Ring.before(r.id)) == r.back) }
        #expect(Ring.country(of: "PlaceKind_Nowhere") == nil); let n = Nature.all.homes.values.map(\.places.count).reduce(0, +); #expect(Set(Nature.all.homes.values.flatMap(\.places.keys)).count == n)
    }
    /// On each land there are two ways out, dry or in shallow water, and two stones stand at the end of each.
    @Test(arguments: ids) func aWayLeadsOut(_ id: String) {
        var w = World(Self.land(id)); w.showPaths(); let b = w.borders; #expect(b.map(\.to) == [Ring.next(id), Ring.before(id)]); for o in b { let c = w.place.spots[o.place]!, far = hypot(o.at.x - c.x, o.at.z - c.z); #expect(far > 2, "\(id) to \(o.to): only \(far) m"); #expect(w.place.land.y(o.at.x, o.at.z) > (w.water(o.at.x, o.at.z) ?? -.infinity) - 0.46 && w.place.setting?.void?(o.at.x, o.at.z) != true, "\(id) to \(o.to)"); print("OUT", id, o.to, o.place, far) }
        if b.count == 2 { #expect(hypot(b[0].at.x - b[1].at.x, b[0].at.z - b[1].at.z) > 2.5, "\(id): both ways end at the same place") }
        #expect(w.stones.posts.count == 4 * 4 && w.stones.under.count <= Treads.most); for o in b { #expect(w.stones.under.contains { hypot($0.x - o.at.x, $0.y - o.at.z) < 1.6 }, "\(id): no stone leads to \(o.to)") }
    }
    /// At the place where it begins somebody taps on its end: that is where they want to go, and it is asked for once.
    @Test(arguments: ids) func aTapLeadsOut(_ id: String) throws {
        let here = Encounter(World(Self.land(id)), Seen(now: Self.now)); for o in here.world.borders {
            var e = here; e.step(1 / 30); let r = e.goes(to: o.place, now: Self.now); if r.isEmpty { #expect(e.standsIn == o.place) }; Self.live(&e, 8)
            var p: (x: Double, y: Double)?; search: for _ in 0..<2 {
                let q = e.world.eye, want = atan2(q.at.x - o.at.x, q.at.z - o.at.z), off = short(want - atan2(q.back.x, q.back.z)); _ = e.act(.look(-off / 0.0062, 0), now: Self.now); Self.live(&e, 0.3); _ = e.picture(0.46)
                for high in [0.0, 0.1, 0.3, 0.6] { let m = e.world.follow.seen(V3(o.at.x, e.world.floor(o.at.x, o.at.z) + high, o.at.z)); for dx in [0, 0.04, -0.04, 0.09, -0.09] { for dy in [0, 0.02, -0.02] where e.leads(m.x + dx, m.y + dy) == MorrowCore.Border.mark + o.to { switch e.under(m.x + dx, m.y + dy, finger: 26.0 / 852) { case .ground, .own: p = (m.x + dx, m.y + dy); break search; default: break } } } }
            }
            guard let p else { Issue.record("\(id): nothing at the end of the way to \(o.to) can be tapped"); continue }; e.taps(p, now: Self.now); #expect(e.setsOutFor() == o.to && e.setsOutFor() == nil)
        }
    }
    /// From each to each other one, and back. Life hears where one will be, in that country, and whom one was with.
    @Test(arguments: ids) func fromEachToEach(_ id: String) {
        for to in Self.ids where to != id {
            let (l, s) = Self.lives(id); var e = Self.scene(id, s, l); let here = e.figure!.at, r = Self.go(&e, to: to, s, l), w = r.filter { $0.kind == .walks }
            #expect(w.count == 1 && w[0].other == 1 && w[0].place == Ring.entrance(to, from: id) && Ring.country(of: w[0].place ?? "") == to, "\(id) to \(to): \(w)"); #expect(e.who == nil && e.standsAlone == Ring.entrance(to, from: id) && e.standsIn == e.standsAlone && e.mayLeave && e.crowd.isEmpty, "\(id) to \(to)")
            // Whoever stayed is where they were, and one comes to them.
            let back = Self.go(&e, to: id, s, l); #expect(back.last?.place == s.beings[0].place && back.last?.other == nil, "\(to) back to \(id)"); #expect(e.who?.id == 1 && e.standsAlone == nil && !e.isApart && e.figure != nil); let m = e.world.follow.seen(e.figure!.middle); #expect(m.far > 0 && m.x > 0.05 && m.x < 0.95 && m.y < 0.97, "\(to) back to \(id): \(m), \(here)")
        }
    }
    /// It comes along: twenty seconds later it is there for life, comes in where one came in, and is with one.
    @Test(arguments: ids) func somebodyComesAlong(_ id: String) {
        let to = Ring.next(id), (l, who) = Self.lives(id); var s = who, e = Self.scene(id, s, l); _ = Self.go(&e, to: to, s, l); let stand = e.away.stand!.at, gate = e.world.border(toward: id)!.at; for _ in 0..<18 { s.now += 1; e.tell(s.there(to)); Self.live(&e, 1); #expect(e.who == nil && e.standsAlone != nil) }
        s.now += 1; s.family[0].country = to; s.beings[0].place = Ring.entrance(to, from: id); e.tell(s.there(to)); #expect(e.needs.map(\.id) == [1]); let eye = e.world.eye.at; e.grow(by: l); let f = e.figure!.at; e.step(1 / 30); #expect(hypot(f.x - gate.x, f.z - gate.z) < 1, "\(to): it isn't where one comes in"); #expect(length(e.world.eye.at - eye) < 0.2, "\(to): the view jumps")
        var n = 0; while e.away.stand != nil, n < 40 { s.now += 1; e.tell(s.there(to)); Self.live(&e, 1); n += 1 }; let g = e.figure!.at; #expect(e.away.stand == nil && hypot(g.x - stand.x, g.z - stand.z) < 4.6, "\(to): after \(n) s it is at \(g), and one stands at \(stand)")
    }
    /// Over there one can walk to every place, as anywhere.
    @Test func aloneOneCanWalk() { let (l, s) = Self.lives("wind"); var e = Self.scene("wind", s, l); _ = Self.go(&e, to: "tide", s, l); for p in e.world.ownPlaces where p != e.standsIn { let r = e.goes(to: p, now: Self.now); #expect(r.map(\.place) == [p]); Self.walks(&e, p); #expect(e.standsAlone == p) } }
    /// An egg, somebody new, a goodbye and a visit hold one.
    @Test func whatHoldsOne() {
        for (who, may) in [("egg", false), ("gone", false), ("known", true), ("old", true)] { let l = StandIn(now: Self.now, as: who); var e = Encounter(World(Self.land("wind")), l.seen); e.grow(by: l); e.step(1 / 30); #expect(e.mayLeave == may, "\(who)"); if !may { #expect(e.leaves(to: "tide", place: "PlaceKind_TidalFlats", now: Self.now, walking: true).isEmpty && !e.world.walks) } }
        let l = StandIn(now: Self.now, as: "known"); var e = Encounter(World(Self.land("wind")), l.seen, kept: { var k = Kept(); k.awaited = [1]; return k }()); e.grow(by: l); #expect(!e.mayLeave); e = Encounter(World(Self.land("wind")), l.seen); e.grow(by: l); e.beside = Beside(); #expect(!e.mayLeave)
    }
    /// Less motion: no walk, and one is there all the same.
    @Test func withoutMotion() { let (l, s) = Self.lives("wind"); var e = Self.scene("wind", s, l); let r = e.leaves(to: "snow", place: Ring.entrance("snow", from: "wind"), now: Self.now, walking: false); #expect(r.count == 1 && !e.world.walks && !e.isSettingOut); var w = Encounter(World(Self.land("snow")), s.there("snow")); w.arrives(from: "wind", walking: false); w.step(1 / 30); #expect(!w.world.walks && w.standsAlone == "PlaceKind_IceHole") }
    /// Things are seen where they lie. What one has in one's hand is where one is.
    @Test func thingsLieWhereTheyLay() {
        var (_, s) = Self.lives("wind"); s.things = [Thing(id: 2, kind: "ThingKind_Ball", place: "PlaceKind_Clearing"), Thing(id: 3, kind: "ThingKind_Blanket", place: "PlaceKind_Den"), Thing(id: 4, kind: "ThingKind_Apple", place: "PlaceKind_Reef")]
        #expect(s.there("wind").things.map(\.id) == [2, 3, 4] && s.there("snow").things.map(\.id) == [4]); s.things[0].heldBy = MorrowCore.Seen.caretaker; #expect(s.there("snow").things.map(\.id) == [2, 4]); var e = Encounter(World(Self.land("snow")), { var q = s; q.things[0].heldBy = nil; return q.there("snow") }()); e.step(1 / 30); #expect(e.ballAt == nil)
        // Whoever stands in for life has the names of Wind country everywhere.
        #expect(StandIn(now: Self.now).seen.there("marsh", home: "marsh").things.count == 2)
    }
    /// A place can be drawn where nobody is: the page shows where one is.
    @Test func aPictureOfNobody() { let (l, s) = Self.lives("wind"); var e = Self.scene("wind", s, l); _ = Self.go(&e, to: "tide", s, l); let (p, parts) = e.portrait(nil, place: "PlaceKind_Clearing", hour: 0, aspect: 1, alone: true); #expect(p.guests != nil && parts.isEmpty) }
    /// The widget is about whoever lives there, in the country where they are.
    @Test func theWidgetIsWhereTheyAre() { let (_, s) = Self.lives("wind"), id = s.goesOn(in: "tide", parted: []); #expect(id == "wind"); let o = Outside([s.there(id)], parted: [], country: id) { _ in 0 }; #expect(o.glimpses.first?.what == .ease && o.glimpses.allSatisfy { $0.country == "wind" }) }
    /// As one walks out it has made up its mind to come along: it gets up at once and walks at one's side, and doesn't wait until life counts it as there.
    @Test func itSetsOffAtOnce() {
        var (l, s) = Self.lives("wind"), e = Self.scene("wind", s, l); let was = e.figure!.at; _ = e.leaves(to: "tide", place: "PlaceKind_TidalFlats", now: Self.now, walking: true); s.now += 1; s.beings[0].next = Activity(id: 0, action: "Action_ComeAlong", doer: 1, other: MorrowCore.Seen.caretaker, began: s.now + 20, ends: s.now + 20); e.tell(s.there("wind")); Self.live(&e, 0.4); #expect(e.figure!.playing == "Action_ComeAlong"); Self.live(&e, 3.5); #expect(hypot(e.figure!.at.x - was.x, e.figure!.at.z - was.z) > 0.8, "it waits"); l.live(until: Self.now)
    }
    /// The loudspeaker goes on from one country to the next: what sounded in the old one goes, and something of the new one is heard soon, and not only after as many sounds as there were before.
    @Test func soundsGoOn() throws {
        let (l, s) = Self.lives("canyon"); var e = Self.scene("canyon", s, l); for _ in 0..<30 { e.taps((0.5, 0.9), now: Self.now); Self.live(&e, 0.3) }; let before = e.hears; #expect(before.count > 20)
        var m = Mixer(rate: 48000); m.bank = try #require(Bank(rate: 48000)); var a = [Float](repeating: 0, count: 480), b = a; func plays(_ h: Hearing, _ n: Int) -> Float { m.cued = h; var most: Float = 0; for _ in 0..<n { a.withUnsafeMutableBufferPointer { x in b.withUnsafeMutableBufferPointer { y in m.render(x.baseAddress!, y.baseAddress!, 480) } }; most = max(most, a.map(abs).max()!) }; return most }
        _ = plays(before, 1); e.taps((0.5, 0.9), now: Self.now); Self.live(&e, 0.05); #expect(plays(e.hears, 3) > 0); var w = Encounter(World(Self.land("bones")), s.there("bones"), kept: e.kept); w.arrives(from: "canyon", walking: true); w.goesOn(after: e.hears); #expect(w.hears.count > e.hears.count); _ = plays(w.hears, 20); #expect(m.playing == 0, "the old country still sounds")
        var heard: Double?; for k in 0..<80 where heard == nil { Self.live(&w, 0.1); if plays(w.hears, 10) > 0.001 { heard = Double(k) / 10 } }; #expect((heard ?? 99) < 7, "nothing is heard there"); print("SOUNDS the new country after \(heard ?? -1) s")
        // And if somebody began to count anew, it still isn't silent.
        var q = Encounter(World(Self.land("bones")), s.there("bones")); q.step(1 / 30); _ = plays(q.hears, 2); q.taps((0.5, 0.9), now: Self.now); Self.live(&q, 0.1); #expect(plays(q.hears, 5) > 0)
    }
    /// What took place in Wind's clearing or den is drawn there, wherever one is by now.
    @Test func everyPlaceHasItsCountry() { for p in ["PlaceKind_Clearing", "PlaceKind_Den"] { #expect(Ring.country(of: p) == "wind") }; for (id, h) in Nature.all.homes { for p in h.places.keys { #expect(Ring.country(of: p) == id, "\(p)") } } }
    /// VoiceOver taps them where a finger would: on every spot they have, and life is asked by the spot.
    @Test func spotsByAWord() {
        let (l, s) = Self.lives("wind"); var e = Self.scene("wind", s, l); let all = e.spots; #expect(all.count >= 6 && all.contains(.nose) && all.contains(.back)); for w in all { #expect(Words.all.aloud(.tap(w), in: "wind").hasPrefix("Tap ")); let r = e.act(Word.tap(w).deed()!, now: Self.now); #expect(r.map(\.act) == [.tap(w)], "\(w): \(r.map { $0.act?.rawValue ?? "" })"); Self.live(&e, 1.2) }
        #expect(Encounter(World(Self.land("wind")), StandIn(now: Self.now, as: "egg").seen).spots.isEmpty); _ = Self.go(&e, to: "tide", s, l); #expect(e.spots.isEmpty)
    }
}
