// What stands out in a country has a surprise of its own (Scenery.marvel, Scenery.thrown, Countries/WindTaps.swift): the first time, and then now and then.
import Foundation
import MorrowStandIn
import Testing
@testable import MorrowCore

@Suite struct SurprisesTests {
    private static let now: Second = 1_800_000_000
    private static func country<T: Scenery>(_ id: String, _ as: T.Type) -> T { made[id]!.setting!.scenery as! T }
    private static func around(_ id: String, hour: Double = 0) -> Around {
        let p = made[id]!; var w = Wind(p.country.wind); w.step(1 / 60); var a = Around(wind: w, land: p.land); a.dt = 1 / 60; a.hour = hour; a.at = V3(0, p.land.y(0, 0) + 0.4, 0); a.eye.at = V3(0, p.land.y(0, 0) + 1.6, 7); return a
    }
    private static func live<T: Scenery>(_ s: inout T, _ seconds: Double, _ a: Around) { var a = a; for i in 0..<Int((seconds * 60).rounded()) { a.t = Double(i) / 60; s.step(a) } }
    private static func told<T: Scenery>(_ s: T, _ id: String, _ a: Around) -> Setting.Drawn { var d = Setting.Drawn(), f = Frame(); s.tell(a, made[id]!.country, &d, &f); return d }
    private static func asked(_ name: String, _ m: Matter, _ at: V3, size: Double = 2, which: Int = -1) -> Asked { Asked(matter: m, name: name, at: at, far: 9, size: size, which: which) }
    /// How often of so many taps it is the surprise, and whether something is thrown up then and only then.
    private static func times<T: Scenery>(_ s: inout T, _ q: Asked, _ a: Around, _ n: Int = 5) -> [Bool] { (0..<n).map { _ in let own = s.marvel(q, a), l = s.thrown(); #expect(l.isEmpty != own && l.allSatisfy { !$0.parts.isEmpty && $0.at.x.isFinite }); let again = s.thrown(); #expect(again.isEmpty); return own } }
    private static let firstAndFifth = [true, false, false, false, true]

    /// The bent tree lets go of all it has, in the game: many leaves, from all over its crown, and a strong gust. The next tap is an ordinary one.
    @Test func theBentTree() throws {
        let l = StandIn(now: Self.now, as: "known"); var s = l.seen; s.beings[0].place = "PlaceKind_Den"; let wind = Place.make("wind"); var e = Encounter(World(wind), s); e.grow(by: l); for _ in 0..<90 { e.step(1 / 30) }; _ = e.picture(0.46); var p: (x: Double, y: Double)?
        for j in 0..<60 where p == nil { for i in 0..<40 where p == nil { let x = 0.02 + Double(i) * 0.024, y = 0.02 + Double(j) * 0.015; if let q = e.world.asked(at: (x, y)), q.name == "crown" || q.name == "paper" && q.matter == .wood, e.under(x, y) != .somebody { p = (x, y) } } }
        guard let at = p else { return } // whether one sees it from there depends on the camera
        e.taps(at); for _ in 0..<12 { e.step(1 / 60) }; #expect(e.world.marvelled && !e.world.wind.gusts.isEmpty); let leaves = e.world.answers.lists()[Answers.Shape.leaf.rawValue].count / 4; #expect(leaves >= 24, "\(leaves)"); for _ in 0..<240 { e.step(1 / 60) }; if e.world.asked(at: at)?.name == "crown" { e.taps(at); #expect(!e.world.marvelled) }
    }
    @Test func inWindCountry() {
        let p = Place.make("wind"); var w = WindTaps(); let tree = Self.asked("crown", .leaf, V3(-4, 4, -6)), cloud = Self.asked("sky", .cloud, V3(0, 20, -35)); let trees = (0..<5).map { _ in w.marvel(tree, p).count }, clouds = (0..<5).map { _ in w.marvel(cloud, p).count }, n = p.crown.count + 1; #expect(trees == [n, 0, 0, 0, n] && clouds == [1, 0, 0, 0, 1])
        let none = w.marvel(Self.asked("paper", .stone, .zero), p).isEmpty && w.marvel(Self.asked("sky", .star, .zero), p).isEmpty; #expect(none)
    }
    /// Kelp goes over to its other side and back, and only where it was touched. The moon dips, and a wave comes up to whoever is there. The arch lets seven birds go, one after the other.
    @Test func inTheTidelands() throws {
        var t = Self.country("tide", Tide.self); let a = Self.around("tide"); Self.live(&t, 1, a); let was = Self.told(t, "tide", a).lists[0], m = try #require(t.moving(a).first { $0.name == "kelp" }); let own = t.marvel(Self.asked("kelp", .leaf, m.at, which: m.which), a); #expect(!own)
        Self.live(&t, 1, a); let now = Self.told(t, "tide", a).lists[0], moved = stride(from: 1, to: was.count, by: 2).filter { abs(now[$0].x - was[$0].x) > 1 }.count; #expect(moved > 2 && moved < was.count / 4 && now.count == was.count, "\(moved)"); Self.live(&t, 2.2, a); #expect(Self.told(t, "tide", a).lists[0] == was)
        func high() -> Double { let n = t.moving(a).first { $0.name == "moon" }!; return normalize(n.at - a.eye.at).y }; let stands = high(), dips = t.marvel(Self.asked("moon", .disc, a.eye.at + V3(0, 20, -300)), a); #expect(dips); Self.live(&t, 0.8, a); #expect(high() < stands - 0.015); var wet = false
        for _ in 0..<180 { Self.live(&t, 1 / 60.0, a); wet = wet || t.lapped(0, 0.6, a.land) }; #expect(wet && abs(high() - stands) < 1e-9 && !t.discovered); let arch = Self.asked("tide_rock", .stone, V3(1, 4, -20.5)); let birds = Self.times(&t, arch, a); #expect(birds == Self.firstAndFifth); let boulder = Self.times(&t, Self.asked("tide_rock", .stone, V3(-4.9, 0.3, -4.3)), a); #expect(!boulder.contains(true))
    }
    /// Somebody jumps off a leaf; a flower stirs when its stalk is touched; and a light goes on in a drowned tree.
    @Test func inTheMarsh() {
        var m = Self.country("marsh", Marsh.self); let a = Self.around("marsh"); Self.live(&m, 1, a); let pads = Self.times(&m, Self.asked("marsh_pad", .leaf, V3(1.5, 0.01, -1.2)), a), trees = Self.times(&m, Self.asked("marsh_ridge", .wood, V3(5, 4, -66)), a); #expect(pads == Self.firstAndFifth && trees == Self.firstAndFifth)
        let reeds = Self.times(&m, Self.asked("marsh_ridge", .reed, V3(5, 1, -31)), a); #expect(!reeds.contains(true)); let f = m.flowers[0], was = f.open; let own = m.marvel(Self.asked("marsh_stalk", .leaf, V3(f.top.x, 0.4, f.top.z)), a); #expect(!own); Self.live(&m, 0.2, a); #expect(m.flowers[0].open > was + 0.2 && m.flowers[1].open < 0.1)
    }

    // Canyon, Snow, Wood.

    /// Somebody who looks out of somewhere faces us, stays where they are, blinks once, and isn't there any more.
    @Test func whoLooksOut() {
        var l = Answers(); let a = Self.around("wood"), at = V3(1, 1, -2), eye = V3(4, 2, 2), us = normalize(V3(eye.x - at.x, 0, eye.z - at.z)); l.give([Answers.Part(.eyes, .looks, 1, 0.1, .pale, wide: 0)], at: at, .wood, wide: 0.24, eye: eye, country: "wood", ground: true); var seen = 0, places = Set<SIMD3<Float>>(), gaps = 0
        for _ in 0..<180 {
            l.step(a); let r = l.lists()[Answers.Shape.eyes.rawValue]; if r.isEmpty { if seen > 0, l.shows { gaps += 1 }; continue }
            seen += 1; places.insert(SIMD3(r[0].x, r[0].y, r[0].z)); let n = Turn(SIMD4(Double(r[1].x), Double(r[1].y), Double(r[1].z), Double(r[1].w))).apply(V3(0, 0, 1)); #expect(r.count == 4 && dot(n, us) > 0.99)
        }
        #expect(seen > 85 && seen < 130 && places.count == 1 && gaps > 2 && gaps < 9 && !l.shows, "\(seen) \(places.count) \(gaps)")
    }
    /// A pod bursts, a pebble takes its time down to the river, and somebody lives in the tree.
    @Test func inTheCanyon() {
        var c = Self.country("canyon", Canyon.self); let a = Self.around("canyon"); Self.live(&c, 0.5, a); let river = Self.asked("canyon_river", .water, V3(3, -14, -20))
        let pods = Self.times(&c, Self.asked("canyon_leaf", .leaf, V3(-4, 1.6, -1.9)), a), leaves = Self.times(&c, Self.asked("canyon_leaf", .leaf, V3(-4, 0.2, -1.9)), a), crown = Self.times(&c, Self.asked("canyon_crown", .leaf, V3(-1.7, 3, -6)), a)
        #expect(pods == Self.firstAndFifth && !leaves.contains(true) && crown == Self.firstAndFifth)
        let own = c.marvel(river, a), parts = c.thrown().flatMap(\.parts); #expect(own && parts.contains { $0.late == 0 }); #expect(parts.contains { $0.late > 1 && $0.ink == .water })
    }
    /// A mountain lets go of some snow, somebody was warm under a stone, and where the river is a finger meets ice.
    @Test func inTheSnow() {
        var s = Self.country("snow", Snow.self); let a = Self.around("snow"); Self.live(&s, 0.5, a)
        let peak = Self.times(&s, Self.asked("snow_peak", .hill, V3(17, 15, -170)), a), stone = Self.times(&s, Self.asked("snow_thing", .stone, V3(1.15, 0.3, -2.9)), a), fir = Self.times(&s, Self.asked("snow_thing", .leaf, V3(20, 3, -40)), a)
        #expect(peak == Self.firstAndFifth && stone == Self.firstAndFifth && !fir.contains(true)); let z = 2.0, middle = 0.5 + 2.3 * cos(z * 0.21 - 0.1); #expect(Snow.bank(middle, z) < -0.8 && Snow.bank(middle + 4, z) > 1)
        s.down(V3(middle + 4, 0, z), on: .ground, a); let none = s.thrown(); #expect(none.isEmpty); s.down(V3(middle, 0, z), on: .ground, a); let ice = s.thrown(); #expect(ice.count == 1 && ice.first?.matter == .ice)
    }
    /// A fold in the bark, the root that is a gate, a tall fern and the roof of leaves. Other roots and small ferns answer by what they are made of.
    @Test func inTheWood() {
        var w = Self.country("wood", Wood.self); let a = Self.around("wood"); Self.live(&w, 0.5, a)
        var fern = Self.asked("fern", .leaf, V3(-2.9, 2, -3.9), size: 2.8); fern.root = V3(-2.9, 0.3, -3.9); var small = Self.asked("fern", .leaf, V3(-2, 0.5, -2), size: 0.6); small.root = V3(-2, 0, -2)
        let bark = Self.times(&w, Self.asked("bark", .wood, V3(-3, 2, -5)), a), roof = Self.times(&w, Self.asked("sky", .leaf, V3(0, 9, -4)), a), tall = Self.times(&w, fern, a); #expect(bark == Self.firstAndFifth && roof == Self.firstAndFifth && tall == Self.firstAndFifth)
        let low = Self.times(&w, small, a), other = Self.times(&w, Self.asked("root_bark", .wood, V3(-3, 0.5, -1.5)), a); #expect(!low.contains(true) && !other.contains(true))
        let gate = V3(2.2, a.land.y(2.2, -7.3) + 2.05, -7.3), own = w.marvel(Self.asked("root_bark", .wood, gate), a), moss = w.thrown(); #expect(own && moss.count == 5 && moss.allSatisfy { length($0.at - gate) < 4 }, "\(moss.count)")
    }
}
