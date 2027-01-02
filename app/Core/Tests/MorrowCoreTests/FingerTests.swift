// A finger on the country itself (Kit/Finger.swift): on the ground, in plants and in water, the same in all ten.
import Foundation
import MorrowStandIn
import Testing
@testable import MorrowCore

@Suite struct FingerTests {
    private static let now: Second = 1_800_000_000, ids = Country.all.map(\.id)
    private static func scene(_ id: String, _ place: String = "PlaceKind_Clearing") -> Encounter {
        let l = StandIn(now: now, as: "known"); var s = l.seen; s.beings[0].place = place; var e = Encounter(World(made[id] ?? Place.make(id)), s); e.grow(by: l); for _ in 0..<90 { e.step(1 / 30) }; return e
    }
    /// Somewhere in the picture where that is so, from its lower edge up.
    private static func find(_ e: Encounter, _ good: (Double, Double) -> Bool) -> (x: Double, y: Double)? { for j in 0..<46 { for i in 0..<19 { let x = 0.05 + Double(i) * 0.05, y = 0.95 - Double(j) * 0.02; if good(x, y) { return (x, y) } } }; return nil }
    private static func ground(_ e: Encounter, _ x: Double, _ y: Double) -> Bool { switch e.under(x, y) { case .ground, .own: true; default: false } }

    /// In the very next pictures something is bent where the finger is, something flies up, it is heard, and whoever is there looks.
    @Test(arguments: ids) func theGroundAnswers(_ id: String) throws {
        var e = Self.scene(id), q = e.picture(0.46); #expect(q.frame.touched == .zero && q.guests!.lists.suffix(2).allSatisfy(\.isEmpty) && e.hears.own.taps == 0)
        let p = try #require(Self.find(e) { x, y in y < 0.9 && Self.ground(e, x, y) && { var w = e; w.finger(at: (x, y)); w.step(1 / 60); return w.hears.own.soil != Turf.Kind.water.rawValue }() }); e.finger(at: p); for _ in 0..<5 { e.step(1 / 60) }; q = e.picture(0.46) // five pictures are 0.08 s
        #expect(q.frame.touched.z > 0.5 && q.frame.mark.0.z < 0 && q.frame.mark.0.w > 0.9 && q.frame.burst.0.w > 1, "\(q.frame.mark.0) \(q.frame.burst.0)"); #expect(q.guests!.lists.suffix(2).joined().count >= 5 * 4); #expect(q.guests!.lists.count == (made[id] ?? Place.make(id)).there().pieces.count)
        #expect(e.hears.own.taps == 1 && e.hears.own.soil == Turf.of(id).kind.rawValue); let at = try #require(e.world.fingered); #expect(hypot(at.x - Double(q.frame.mark.0.x), at.z - Double(q.frame.mark.0.y)) < 0.05)
        e.finger(at: nil); for _ in 0..<270 { e.step(1 / 60) }; q = e.picture(0.46); #expect(q.frame.touched == .zero && q.guests!.lists.suffix(2).allSatisfy(\.isEmpty) && e.world.fingered == nil)
    }
    /// Drawn through, it parts along the way and closes behind it, and a quick finger isn't lost between two pictures.
    @Test func itParts() {
        var e = Self.scene("wind"); e.finger(at: (0.1, 0.86)); for i in 0..<30 { e.finger(at: (0.1 + 0.8 * Double(i) / 30, 0.86)); e.step(1 / 60) }; let f = e.picture(0.46).frame; var m = [f.mark.0, f.mark.1, f.mark.2, f.mark.3, f.mark.4, f.mark.5, f.mark.6, f.mark.7, f.mark.8, f.mark.9, f.mark.10, f.mark.11]; m.removeAll { $0.z == 0 }
        #expect(m.count > 3 && m[0].z < 0 && m.dropFirst().allSatisfy { $0.z > 0 && $0.w > 0.8 }); #expect(e.hears.own.brush > 0.2); for _ in 0..<30 { e.finger(at: (0.9, 0.86)); e.step(1 / 60) }; #expect(e.hears.own.brush < 0.1)
        for _ in 0..<150 { e.step(1 / 60) }; let g = e.picture(0.46).frame; #expect(g.mark.0.w > 0.9 && g.mark.2.z == 0) // where it still rests it stays open
        var t = Self.scene("wind"); t.finger(at: (0.3, 0.86)); t.finger(at: nil); t.step(1 / 60); #expect(t.hears.own.taps == 1 && t.picture(0.46).frame.burst.0.w > 0)
    }
    /// Rings from the finger, and a wake behind it.
    @Test(arguments: ids) func waterAnswers(_ id: String) throws {
        var e = Self.scene(id, "PlaceKind_StreamBank"); let before = e.picture(0.46); func wet(_ x: Double, _ y: Double) -> Bool { guard Self.ground(e, x, y) else { return false }; var w = e; w.finger(at: (x, y)); w.step(1 / 60); return w.hears.own.soil == Turf.Kind.water.rawValue }
        let p = try #require(Self.find(e, wet), "no water in the picture"); e.finger(at: p); e.step(1 / 60); e.step(1 / 60); let after = e.picture(0.46)
        func rings(_ q: Picture) -> [F4] { [q.frame.ring.0, q.frame.ring.1, q.frame.ring.2, q.frame.ring.3, q.frame.ring.4, q.frame.ring.5, q.frame.ring.6, q.frame.ring.7, q.frame.ring.8, q.frame.ring.9] + (q.setting?.told ?? []) + q.guests!.lists.joined() }
        let at = e.world.fingered!; #expect(rings(after).contains { abs(Double($0.x) - at.x) < 0.02 && (abs(Double($0.y) - at.z) < 0.02 || abs(Double($0.z) - at.z) < 0.02) && $0 != .zero }, "\(at)"); #expect(before.guests!.lists.suffix(2).joined().isEmpty && !after.guests!.lists.suffix(2).joined().isEmpty)
    }
    /// Snow and sand keep the line when everything else has closed again.
    @Test func whatStays() {
        var s = Self.scene("snow"); _ = s.picture(0.46); s.finger(at: (0.2, 0.9)); for i in 0..<40 { s.finger(at: (0.2 + 0.015 * Double(i), 0.9)); s.step(1 / 60) }; let at = s.world.fingered!; s.finger(at: nil); for _ in 0..<300 { s.step(1 / 60) }; #expect((s.world.theScenery as! Snow).sheet.deep(at.x, at.z) > 0.5)
    }
    /// Somebody, the ball and the sky are for other hands.
    @Test func notOnSomebody() throws {
        var e = Self.scene("wind"); let p = try #require(Self.find(e) { e.under($0, $1) == .somebody }); e.finger(at: p); e.step(1 / 60); #expect(e.hears.own.taps == 0); e.finger(at: (0.1, 0.9)); e.step(1 / 60); #expect(e.hears.own.taps == 0); e.finger(at: nil); e.finger(at: (0.1, 0.9)); e.step(1 / 60); #expect(e.hears.own.taps == 1)
        e.finger(at: nil); e.finger(at: (0.5, 0.01)); e.step(1 / 60); #expect(e.hears.own.taps == 1)
    }
    /// It is heard over the country, on every phone, never crackles, and where nobody touches anything nothing has changed.
    @Test(arguments: [8000.0, 24000, 48000]) func itIsHeard(_ rate: Double) {
        func play(_ soil: Int, _ brush: Double) -> Double { var s = Soundscape(rate: rate), most = 0.0, sum = 0.0; let n = Int(rate / 50); var l = [Float](repeating: 0, count: n), r = l; for i in 0..<60 { s.hearing.air.wind = 0; s.hearing.own.taps = i < 30 ? 3 : 4; s.hearing.own.soil = soil; s.hearing.own.struck = soil; s.hearing.own.note = soil == Turf.Kind.bone.rawValue ? 12 : 1; s.hearing.own.brush = i < 30 ? 0 : brush; s.render(&l, &r, n); if i >= 30 { for x in l { sum += Double(x) * Double(x) } }; most = max(most, l.map { Double(abs($0)) }.max()!) }; #expect(most < 0.999 && most.isFinite); return sum }
        for k in 0...Turf.Kind.bone.rawValue where k != Turf.Kind.light.rawValue && k != Turf.Kind.bone.rawValue && k != Turf.Kind.cloud.rawValue { let tap = play(k, 0), drag = play(k, 0.8); #expect(tap > 0 && drag > tap * 1.05, "\(k): \(tap) \(drag)") }; for k in [Turf.Kind.light, .bone, .cloud] { #expect(play(k.rawValue, 0) > 0) }
    }
}
