// A country does by itself, now and then, what it does under a finger (Kit/Signs.swift), until somebody has found that out.
import Foundation
import MorrowStandIn
import Testing
@testable import MorrowCore

@Suite struct SignsTests {
    private static let now: Second = 1_800_000_000, ids = Country.all.map(\.id)
    private static func scene(_ id: String, _ place: String = "PlaceKind_Clearing", hour: Double = 0, kept: Kept = Kept()) -> Encounter {
        let l = StandIn(now: now, as: "known"); var s = l.seen; s.beings[0].place = place; var e = Encounter(World(made[id] ?? Place.make(id), hour: hour), s, kept: kept); e.grow(by: l); _ = e.picture(0.46); return e
    }
    private static func live(_ e: inout Encounter, _ s: Double) { for _ in 0..<Int((s * 30).rounded()) { e.step(1 / 30) } }
    /// How many signs there are in so many seconds, and when.
    private static func signs(_ e: inout Encounter, _ s: Double) -> [Double] { var l: [Double] = []; for i in 0..<Int(s * 30) { let was = e.hears.own.taps; e.step(1 / 30); if e.hears.own.taps != was { l.append(Double(i) / 30) } }; return l }

    /// By day and by night there is one within twenty seconds, soft, and whoever lives there has somewhere to look. Then it is quiet for a while.
    @Test(arguments: ids, [0.0, 1]) func everyCountryHasOne(_ id: String, _ hour: Double) {
        var e = Self.scene(id, hour: hour); let l = Self.signs(&e, 62); #expect(l.count >= 2 && l.count <= 4 && l[0] > 8 && l[0] < 20, "\(l)"); #expect(zip(l, l.dropFirst()).allSatisfy { $1 - $0 > 12 }, "\(l)"); #expect(e.hears.own.force < 0.5 && !e.world.found && e.kept.found.isEmpty)
    }
    /// At every place that life can send somebody to.
    @Test(arguments: ids) func everywhere(_ id: String) {
        for n in Nature.all.homes[id]!.places.keys.sorted() where (made[id] ?? Place.make(id)).spots[n] != nil { var e = Self.scene(id, n); #expect(!Self.signs(&e, 30).isEmpty, "\(n)") }
    }
    /// Never while a finger is down or just was, and no more once somebody has found it. That is kept, also in a save, and holds for this country only.
    @Test func untilItIsFound() throws {
        var e = Self.scene("wind"); for i in 0..<(25 * 30) { e.finger(at: (0.06, 0.95 - 0.0001 * Double(i % 2))); e.step(1 / 30) }; #expect(e.hears.own.taps == 1); e.finger(at: nil); Self.live(&e, 5); #expect(e.hears.own.taps == 1); Self.live(&e, 6); #expect(e.hears.own.taps > 1)
        var p: (Double, Double)?; for j in 0..<90 where p == nil { for i in 0..<45 { let x = 0.05 + Double(i) * 0.02, y = 0.95 - Double(j) * 0.01; if case .own = e.under(x, y) { p = (x, y); break } } }; let q = try #require(p); e.finger(at: (q.0, q.1)); Self.live(&e, 0.1); e.finger(at: nil); #expect(e.kept.found == ["wind"]); Self.live(&e, 1); let taps = e.hears.own.taps; Self.live(&e, 90); #expect(e.hears.own.taps == taps)
        let k = try JSONDecoder().decode(Kept.self, from: JSONEncoder().encode(e.kept)); #expect(k == e.kept); var again = Self.scene("wind", kept: k); #expect(Self.signs(&again, 40).isEmpty); var other = Self.scene("bones", kept: k); #expect(!Self.signs(&other, 20).isEmpty); #expect(try JSONDecoder().decode(Kept.self, from: Data("{}".utf8)).found.isEmpty)
    }
    /// What is found on the ground counts, too: the wave, and the light that is pulled. A sign itself doesn't.
    @Test func onTheGround() {
        var t = Self.scene("tide"); Self.live(&t, 14); #expect(!t.world.found && t.hears.own.taps == 1); for (x, y) in [(0.3, 0.84), (0.7, 0.86), (0.2, 0.9)] where !t.world.found { t.finger(at: (x, y)); Self.live(&t, 0.2); t.finger(at: nil); Self.live(&t, 0.2) }; #expect(t.world.found)
        var h = Self.scene("high"); Self.live(&h, 9.5); let s = h.world.theScenery as! High; #expect(s.lifted != 0 && !h.world.found)
    }
    /// By day too there is something in the snow: a fir lets go of what lies on it. By night a tap on a fir is for the fir and not for the sky.
    @Test(arguments: [0.0, 1]) func aFir(_ hour: Double) throws {
        var e = Self.scene("snow", hour: hour); Self.live(&e, 2); func s() -> Snow { e.world.theScenery as! Snow }; var p: (Double, Double)?; for j in 0..<90 where p == nil { for i in 0..<45 { let x = 0.05 + Double(i) * 0.02, y = 0.95 - Double(j) * 0.01; if e.under(x, y) == .own(World.wall) { p = (x, y); break } } }
        let q = try #require(p, "no fir"); e.finger(at: (q.0, q.1)); Self.live(&e, 0.1); #expect(s().shed == 1 && e.hears.own.struck == Turf.Kind.snow.rawValue && e.hears.own.force == 1); e.finger(at: nil); #expect(e.act(.own(World.wall), now: Self.now).isEmpty)
    }
    /// Many ribs stand there, and still there is enough to turn the camera by: a far one is only for a tap.
    @Test func theCameraIsFree() {
        for n in ["PlaceKind_RibHall", "PlaceKind_LastPool", "PlaceKind_Dunes", "PlaceKind_SkullHollow"] { var e = Self.scene("bones", n); Self.live(&e, 3); var ribs = 0, holds = 0; for j in 0..<36 { for i in 0..<18 { let x = (Double(i) + 0.5) / 18, y = (Double(j) + 0.5) / 36; if e.under(x, y) == .own(World.wall) { ribs += 1; if e.world.plays(x, y) { holds += 1 } } } }; #expect(ribs > 60 && holds > 5 && holds < 90, "\(n) \(ribs) \(holds)") }
        // Drawn from a far one it turns, though that has rung.
        var e = Self.scene("bones"); Self.live(&e, 3); for j in 0..<36 { for i in 2..<9 { let x = (Double(i) + 0.5) / 18, y = (Double(j) + 0.5) / 36; if e.under(x, y) == .own(World.wall), !e.world.plays(x, y) { let was = e.world.eye.back; e.finger(at: (x, y)); e.step(1 / 60); #expect((e.world.theScenery as! Bones).rung[0].ago < 0.1); for k in 1...20 { e.finger(at: (x + Double(k) * 0.01, y)); _ = e.act(.look(5, 0), now: Self.now); e.step(1 / 60) }; #expect(length(e.world.eye.back - was) > 0.1); return } } }; Issue.record("no far rib")
    }
}
