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
    private static func signs(_ e: inout Encounter, _ s: Double) -> [Double] { var l: [Double] = []; for i in 0..<Int(s * 30) { let was = e.world.sounds.taps; e.step(1 / 30); if e.world.sounds.taps != was { l.append(Double(i) / 30) } }; return l }

    /// By day and by night there is one within twenty seconds, soft, and whoever lives there has somewhere to look. Then it is quiet for a while.
    @Test(arguments: ids, [0.0, 1]) func everyCountryHasOne(_ id: String, _ hour: Double) {
        var e = Self.scene(id, hour: hour); let l = Self.signs(&e, 62); #expect(l.count >= 2 && l.count <= 4 && l[0] > 8 && l[0] < 20, "\(l)"); #expect(zip(l, l.dropFirst()).allSatisfy { $1 - $0 > 12 }, "\(l)"); #expect(e.world.sounds.force < 0.5 && !e.world.found && e.kept.found.isEmpty)
    }
    /// At every place that life can send somebody to.
    @Test(arguments: ids) func everywhere(_ id: String) {
        for n in Nature.all.homes[id]!.places.keys.sorted() where (made[id] ?? Place.make(id)).spots[n] != nil { var e = Self.scene(id, n); #expect(!Self.signs(&e, 30).isEmpty, "\(n)") }
    }
    /// Never while somebody has just touched the land, and no more once somebody has found it. That is kept, also in a save, and holds for this country only.
    @Test func untilItIsFound() throws {
        var e = Self.scene("wind"); for _ in 0..<5 { e.taps((0.06, 0.95)); Self.live(&e, 5) }; #expect(e.world.sounds.taps == 5); #expect(e.world.sounds.taps == 5); Self.live(&e, 6); #expect(e.world.sounds.taps > 5)
        var p: (Double, Double)?; for j in 0..<90 where p == nil { for i in 0..<45 { let x = 0.05 + Double(i) * 0.02, y = 0.95 - Double(j) * 0.01; if case .own(let n) = e.under(x, y), n < World.over { p = (x, y); break } } }; let q = try #require(p); e.taps((q.0, q.1)); Self.live(&e, 0.1); #expect(e.kept.found == ["wind"]); Self.live(&e, 1); let taps = e.world.sounds.taps; Self.live(&e, 90); #expect(e.world.sounds.taps == taps)
        let k = try JSONDecoder().decode(Kept.self, from: JSONEncoder().encode(e.kept)); #expect(k == e.kept); var again = Self.scene("wind", kept: k); #expect(Self.signs(&again, 40).isEmpty); var other = Self.scene("bones", kept: k); #expect(!Self.signs(&other, 20).isEmpty); #expect(try JSONDecoder().decode(Kept.self, from: Data("{}".utf8)).found.isEmpty)
    }
    /// What is found on the ground counts, too: the wave, and the light that comes. A sign itself doesn't.
    @Test func onTheGround() {
        var t = Self.scene("tide"); Self.live(&t, 14); #expect(!t.world.found && t.world.sounds.taps == 1); for (x, y) in [(0.3, 0.84), (0.7, 0.86), (0.2, 0.9)] where !t.world.found { t.taps((x, y)); Self.live(&t, 0.4) }; #expect(t.world.found)
        var h = Self.scene("high"); Self.live(&h, 9.5); let s = h.world.theScenery as! High; #expect(s.lifted != 0 && !h.world.found)
    }
    /// By day too there is something in the snow: a fir lets go of what lies on it. By night a tap on a fir is for the fir and not for the sky.
    @Test(arguments: [0.0, 1]) func aFir(_ hour: Double) throws {
        var e = Self.scene("snow", hour: hour); Self.live(&e, 2); func s() -> Snow { e.world.theScenery as! Snow }; var p: (Double, Double)?; for j in 0..<90 where p == nil { for i in 0..<45 { let x = 0.05 + Double(i) * 0.02, y = 0.95 - Double(j) * 0.01; if e.under(x, y) == .own(World.wall), e.world.asked(at: (x, y)) == nil { p = (x, y); break } } }
        let q = try #require(p, "no fir"); #expect(e.taps((q.0, q.1)).isEmpty); Self.live(&e, 0.1); #expect(s().shed == 1 && e.world.sounds.struck == Turf.Kind.snow.rawValue && e.world.sounds.force == 1)
    }
}
