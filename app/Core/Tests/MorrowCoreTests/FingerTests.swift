// A finger on the country itself (Kit/Finger.swift): on the ground, in plants and in water, the same in all ten.
import Foundation
import MorrowStandIn
import Testing
@testable import MorrowCore

extension Encounter {
    /// A short touch there, as on glass, and what life is asked for because of it, beside that something was touched (TellsTests).
    @discardableResult mutating func taps(_ p: (x: Double, y: Double), now: Second = 1_800_000_000, all: Bool = false) -> [Request] {
        let u = under(p.x, p.y); var h = Hands(), r: [Request] = []; point(p.x, p.y); for d in h.down(.init(1, p.x * 393, p.y * 852), at: 0, under: u) + h.up(1, at: 0.08, height: 852) { r += act(d, now: now) }; pointsNowhere(); return all ? r : r.filter { $0.act.map(Answers.Came.all.contains) != true }
    }
}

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
        let p = try #require(Self.find(e) { x, y in y < 0.9 && Self.ground(e, x, y) && e.world.asked(at: (x, y)) == nil && { var w = e; w.taps((x, y)); w.step(1 / 60); return w.hears.own.soil != Turf.Kind.water.rawValue }() }); e.taps(p); for _ in 0..<5 { e.step(1 / 60) }; q = e.picture(0.46) // five pictures are 0.08 s
        #expect(q.frame.touched.z > 0.5 && q.frame.mark.0.z < 0 && q.frame.mark.0.w > 0.9 && q.frame.burst.0.w > 1, "\(q.frame.mark.0) \(q.frame.burst.0)"); #expect(q.guests!.lists.suffix(2).joined().count >= 5 * 4); #expect(q.guests!.lists.count == (made[id] ?? Place.make(id)).there().pieces.count)
        #expect(e.hears.own.taps == 1 && e.hears.own.soil == Turf.of(id).kind.rawValue); let at = try #require(e.world.fingered); #expect(hypot(at.x - Double(q.frame.mark.0.x), at.z - Double(q.frame.mark.0.y)) < 0.05)
        for _ in 0..<270 { e.step(1 / 60) }; q = e.picture(0.46); #expect(q.frame.touched == .zero && q.guests!.lists.suffix(2).allSatisfy(\.isEmpty) && e.world.fingered == nil)
    }
    /// Rings from the finger.
    @Test(arguments: ids) func waterAnswers(_ id: String) throws {
        var e = Self.scene(id, "PlaceKind_StreamBank"); let before = e.picture(0.46); func wet(_ x: Double, _ y: Double) -> Bool { guard Self.ground(e, x, y) else { return false }; var w = e; w.taps((x, y)); w.step(1 / 60); return w.hears.own.soil == Turf.Kind.water.rawValue }
        let p = try #require(Self.find(e, wet), "no water in the picture"); e.taps(p); e.step(1 / 60); e.step(1 / 60); let after = e.picture(0.46)
        func rings(_ q: Picture) -> [F4] { [q.frame.ring.0, q.frame.ring.1, q.frame.ring.2, q.frame.ring.3, q.frame.ring.4, q.frame.ring.5, q.frame.ring.6, q.frame.ring.7, q.frame.ring.8, q.frame.ring.9] + (q.setting?.told ?? []) + q.guests!.lists.joined() }
        let at = e.world.fingered!; #expect(rings(after).contains { abs(Double($0.x) - at.x) < 0.02 && (abs(Double($0.y) - at.z) < 0.02 || abs(Double($0.z) - at.z) < 0.02) && $0 != .zero }, "\(at)"); #expect(before.guests!.lists.suffix(2).joined().isEmpty && !after.guests!.lists.suffix(2).joined().isEmpty)
    }
    /// Snow and sand keep the print when everything else has closed again.
    @Test func whatStays() {
        var s = Self.scene("snow"); _ = s.picture(0.46); s.taps((0.2, 0.9)); s.step(1 / 60); let at = s.world.fingered!; for _ in 0..<300 { s.step(1 / 60) }; #expect((s.world.theScenery as! Snow).sheet.deep(at.x, at.z) > 0.5)
    }
    /// Somebody and the ball are for other hands. The sky answers, too (TapsTests).
    @Test func notOnSomebody() throws {
        var e = Self.scene("wind"); let p = try #require(Self.find(e) { e.under($0, $1) == .somebody }); e.taps(p); e.step(1 / 60); #expect(e.hears.own.taps == 0); e.taps((0.1, 0.9)); e.step(1 / 60); #expect(e.hears.own.taps == 1); e.taps((0.5, 0.01)); e.step(1 / 60); #expect(e.hears.own.taps == 2)
    }
    /// Whatever it comes down on but them and what one can lift, a finger that is drawn turns the camera, quick or slow, also if it has rested first. Nothing there answers that.
    @Test(arguments: ids, [0.0, 1]) func aDragTurnsTheCamera(_ id: String, _ hour: Double) {
        var l = StandIn(now: Self.now, as: "known").seen; l.beings[0].place = "PlaceKind_Clearing"; var k = Kept(); k.found = [id]; var s = Encounter(World(made[id] ?? Place.make(id), hour: hour), l, kept: k); s.grow(by: StandIn(now: Self.now, as: "known")); for _ in 0..<60 { s.step(1 / 30) }; var n = 0
        for (i, rest) in [(0, 0.0), (1, 0), (2, 0.6)] { for j in 0..<24 { let x = 0.1 + 0.16 * Double(j % 6), y = 0.06 + 0.22 * Double(j / 6), u = s.under(x, y, finger: 26.0 / 852); switch u { case .somebody, .thing: continue; default: break }
            var e = s, h = Hands(), t = 0.0, asked: [Request] = []; func way() -> Double { atan2(e.world.eye.back.x, e.world.eye.back.z) }; let was = way(), taps = e.hears.own.taps, far = x < 0.5 ? 120.0 : -120, steps = i == 0 ? 6 : 30; func act(_ d: [Deed]) { for d in d { asked += e.act(d, now: Self.now) } }
            e.point(x, y); act(h.down(.init(1, x * 393, y * 852), at: 0, under: u)); while t < rest { t += 1 / 60; act(h.wait(until: t)); e.step(1 / 60) }
            for k in 1...steps { t += 1 / 60; let q = x * 393 + far * Double(k) / Double(steps); e.point(q / 393, y); act(h.moved(.init(1, q, y * 852), at: t)); e.step(1 / 60) }; act(h.up(1, at: t, height: 852)); e.pointsNowhere(); for _ in 0..<20 { e.step(1 / 60) }
            let turned = abs(atan2(sin(way() - was), cos(way() - was))); n += 1; #expect(turned > 0.1, "\(id) \(x) \(y) \(u): it turned \(turned)"); #expect(e.hears.own.taps == taps && asked.allSatisfy { $0.act == .raiseHand }, "\(id) \(u): \(asked.map(\.act))")
        } }; #expect(n > 30)
    }
    /// It is heard over the country, on every phone, never crackles, and where nobody touches anything nothing has changed.
    @Test(arguments: [8000.0, 24000, 48000]) func itIsHeard(_ rate: Double) {
        func play(_ soil: Int, _ brush: Double) -> Double { var s = Soundscape(rate: rate), most = 0.0, sum = 0.0; let n = Int(rate / 50); var l = [Float](repeating: 0, count: n), r = l; for i in 0..<60 { s.hearing.air.wind = 0; s.hearing.own.taps = i < 30 ? 3 : 4; s.hearing.own.soil = soil; s.hearing.own.struck = soil; s.hearing.own.note = soil == Turf.Kind.bone.rawValue ? 12 : 1; s.hearing.own.brush = i < 30 ? 0 : brush; s.render(&l, &r, n); if i >= 30 { for x in l { sum += Double(x) * Double(x) } }; most = max(most, l.map { Double(abs($0)) }.max()!) }; #expect(most < 0.999 && most.isFinite); return sum }
        for k in 0...Turf.Kind.bone.rawValue where k != Turf.Kind.light.rawValue && k != Turf.Kind.bone.rawValue && k != Turf.Kind.cloud.rawValue { let tap = play(k, 0), drag = play(k, 0.8); #expect(tap > 0 && drag > tap * 1.05, "\(k): \(tap) \(drag)") }; for k in [Turf.Kind.light, .bone, .cloud] { #expect(play(k.rawValue, 0) > 0) }
    }
}
