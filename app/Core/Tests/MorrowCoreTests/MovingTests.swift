// What moves in a country by itself answers a tap, too (Scenery.moving and Scenery.marvel, and Wind country's birds).
import Foundation
import MorrowStandIn
import Testing
@testable import MorrowCore

@Suite struct MovingTests {
    private static let now: Second = 1_800_000_000
    private static func country<T: Scenery>(_ id: String, _ as: T.Type) -> T { made[id]!.setting!.scenery as! T }
    private static func around(_ id: String, hour: Double = 0) -> Around {
        let p = made[id]!; var w = Wind(p.country.wind); w.step(1 / 60); var a = Around(wind: w, land: p.land); a.dt = 1 / 60; a.hour = hour; a.at = V3(0, p.land.y(0, 0) + 0.4, 0); a.eye.at = V3(0, p.land.y(0, 0) + 1.6, 7); return a
    }
    private static func live<T: Scenery>(_ s: inout T, _ seconds: Double, _ a: Around) { var a = a; for i in 0..<Int((seconds * 60).rounded()) { a.t = Double(i) / 60; s.step(a) } }
    /// As `World.asked` says it.
    private static func asked(_ m: Moving) -> Asked { Asked(matter: m.matter, name: m.name, at: m.at, far: 6, size: m.size, which: m.which) }

    /// Each is where it can be seen, of a kind that is known, and only when it is there.
    @Test func whoIsThere() {
        func names<T: Scenery>(_ s: T, _ a: Around) -> [String: Int] { var d: [String: Int] = [:]; for m in s.moving(a) { d[m.name, default: 0] += 1; #expect(m.at.x.isFinite && m.at.y.isFinite && m.size > 0 && Matter.kinds[m.name]?.how == .moves, "\(m.name)") }; return d }
        var t = Self.country("tide", Tide.self); let a = Self.around("tide"); Self.live(&t, 8, a); #expect((names(t, a)["crab"] ?? 0) >= 4 && names(t, a)["fish"] == nil && names(t, a)["flock"] == 5); t.happen(at: a.at, way: nil, a); Self.live(&t, 14, a); #expect((names(t, a)["fish"] ?? 0) > 3, "\(names(t, a))")
        var r = Self.country("rain", Rain.self); Self.live(&r, 1, Self.around("rain")); #expect(names(r, Self.around("rain")) == ["frog": 7]); var h = Self.country("heath", Heath.self); Self.live(&h, 1, Self.around("heath")); #expect(names(h, Self.around("heath")) == ["heath_steam": Heath.vents.count])
        for (day, n) in [(0.0, 0), (1, 20)] { var m = Self.country("marsh", Marsh.self); let b = Self.around("marsh", hour: day); Self.live(&m, 12, b); #expect((names(m, b)["light"] ?? 0) >= n, "\(names(m, b))"); if n == 0 { #expect(names(m, b).isEmpty) } }
        var c = Self.country("canyon", Canyon.self), g = Self.country("high", High.self); for (hour, x, y) in [(0.0, 7, 5), (1, 0, 0)] { let b = Self.around("canyon", hour: hour), d = Self.around("high", hour: hour); Self.live(&c, 1, b); Self.live(&g, 1, d); #expect((names(c, b)["flock"] ?? 0) == x && (names(g, d)["flock"] ?? 0) == y) }
    }
    /// It is under the sand at once, and comes up again. The next time it only gets out of the way.
    @Test func aCrab() throws {
        var t = Self.country("tide", Tide.self); let a = Self.around("tide"); Self.live(&t, 8, a); let m = try #require(t.moving(a).first { $0.name == "crab" }), i = m.which
        let own = t.marvel(Self.asked(m), a); #expect(!own); Self.live(&t, 0.5, a); #expect(t.crabs[i].up < 0.1, "\(t.crabs[i].up)"); Self.live(&t, 8, a); #expect(t.crabs[i].up > 0.5, "\(t.crabs[i].up)")
        let n = try #require(t.moving(a).first { $0.name == "crab" }), k = n.which, was = (t.crabs[k].x, t.crabs[k].z); _ = t.marvel(Self.asked(n), a); Self.live(&t, 0.4, a); #expect(hypot(t.crabs[k].x - was.0, t.crabs[k].z - was.1) > 0.1)
    }
    @Test func theFish() throws {
        var t = Self.country("tide", Tide.self); let a = Self.around("tide"); t.happen(at: a.at, way: nil, a); Self.live(&t, 14, a); let m = try #require(t.moving(a).first { $0.name == "fish" }), i = m.which
        _ = t.marvel(Self.asked(m), a); #expect(t.fish[i].v > 2); Self.live(&t, 0.5, a); let far = hypot(t.fish[i].x - m.at.x, t.fish[i].z - m.at.z); #expect(far > 0.3, "\(far)")
    }
    /// It says one thing and is gone, and comes up again. The next time the others say it after it.
    @Test func aFrog() throws {
        var r = Self.country("rain", Rain.self); let a = Self.around("rain"); Self.live(&r, 1, a); let m = try #require(r.moving(a).last), i = m.which
        let own = r.marvel(Self.asked(m), a); #expect(own); Self.live(&r, 0.3, a); #expect(r.frogs[i].puff > 0.8 && r.frogs[i].down < 0.1); Self.live(&r, 1.3, a); #expect(r.frogs[i].down > 0.7, "\(r.frogs[i].down)"); Self.live(&r, 1.6, a); #expect(r.frogs[i].down < 0.2)
        _ = r.marvel(Self.asked(m), a); var most = [Double](repeating: 0, count: r.frogs.count); for _ in 0..<150 { Self.live(&r, 1 / 60.0, a); for k in most.indices { most[k] = max(most[k], r.frogs[k].puff) } }; #expect(most.allSatisfy { $0 > 0.8 }, "\(most)")
    }
    /// It comes nearer to us and goes back. The next time all of them are dark for a moment.
    @Test func aLight() throws {
        var m = Self.country("marsh", Marsh.self); let a = Self.around("marsh", hour: 1); Self.live(&m, 15, a); let l = try #require(m.moving(a).first { length($0.at - a.eye.at) > 3 }), was = length(l.at - a.eye.at)
        let own = m.marvel(Self.asked(l), a); #expect(own); Self.live(&m, 1.8, a); #expect(length(m.lights.list[l.which].p - a.eye.at) < was * 0.85, "\(was) \(length(m.lights.list[l.which].p - a.eye.at))")
        Self.live(&m, 5, a); func on() -> Int { m.lights.list.filter { $0.on > 0.3 }.count }; let all = on(); _ = m.marvel(Self.asked(l), a); Self.live(&m, 0.9, a); #expect(on() < all / 2, "\(all) \(on())"); Self.live(&m, 5, a); #expect(on() > all * 2 / 3, "\(all) \(on())")
    }
    /// It holds its breath, and then lets go of all of it. Afterwards it is as it was.
    @Test func aVent() throws {
        var h = Self.country("heath", Heath.self); let a = Self.around("heath"); Self.live(&h, 3, a); let m = h.moving(a)[1]; _ = h.marvel(Self.asked(m), a); Self.live(&h, 0.8, a); #expect(h.force[1] < 0.2, "\(h.force[1])"); Self.live(&h, 0.9, a); #expect(h.force[1] > 1.8, "\(h.force[1])")
        Self.live(&h, 5, a); #expect(h.force[1] < 1.1); _ = h.marvel(Self.asked(m), a); var most = [Double](repeating: 0, count: Heath.vents.count); for _ in 0..<270 { Self.live(&h, 1 / 60.0, a); for k in most.indices { most[k] = max(most[k], h.force[k]) } }; #expect(most.allSatisfy { $0 > 1.7 }, "\(most)")
    }
    /// They fly apart, nobody jumps, and after a while they are together again.
    @Test func theBirds() throws {
        var c = Self.country("canyon", Canyon.self); let a = Self.around("canyon"); Self.live(&c, 2, a); var calm = c; let one = try #require(c.moving(a).first), own = c.marvel(Self.asked(one), a); #expect(own); var was = c.moving(a).map(\.at), most = 0.0
        for _ in 0..<90 { Self.live(&c, 1 / 60.0, a); let now = c.moving(a).map(\.at); most = max(most, zip(now, was).map { length($0 - $1) }.max()!); was = now }; Self.live(&calm, 1.5, a); #expect(most < 1.2 && zip(was, calm.moving(a).map(\.at)).allSatisfy { length($0 - $1) > 0.8 }, "\(most)")
    }
    /// Wind country's birds, in the game: a finger on one of them means it, and they are gone up. Life hears nothing of it.
    @Test func inWindCountry() throws {
        let l = StandIn(now: Self.now, as: "known"); var s = l.seen; s.beings[0].place = "PlaceKind_Clearing"; var e = Encounter(World(Place.make("wind")), s); e.grow(by: l); var p: (x: Double, y: Double)?
        for _ in 0..<1200 where p == nil { e.step(1 / 30); let b = e.world.air!.drawnBirds(0); for i in stride(from: 0, to: b.count, by: 3) { let q = e.world.follow.seen(V3(Double(b[i].x), Double(b[i].y), Double(b[i].z))); if q.far > 0, q.x > 0.05, q.x < 0.95, q.y > 0.03, q.y < 0.9, e.under(q.x, q.y) != .somebody, e.world.asked(at: (q.x, q.y))?.name == "birds" { p = (q.x, q.y) } } }
        let at = try #require(p, "no bird in the picture for forty seconds"); func high() -> Double { stride(from: 0, to: e.world.air!.drawnBirds(0).count, by: 3).map { Double(e.world.air!.drawnBirds(0)[$0].y) }.reduce(0, +) }
        let was = high(); _ = e.taps(at); #expect(e.world.marvelled); for _ in 0..<40 { e.step(1 / 30) }; #expect(high() > was + 6, "\(was) \(high())")
    }
}
