// A finger on somebody: where it lands, and that their body answers there. What each answer looks like is tested in app/Beasts.
import Foundation
import MorrowBeasts
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct TouchTests {
    private static let now: Second = 1_800_000_000
    /// Somebody of whom one knows the body, and who does nothing by themselves.
    private static func scene(_ body: String, day: Double, _ change: (inout Being) -> Void = { _ in }) -> Encounter {
        var l = StandIn(now: now, as: "known").seen; l.beings[0].hatched = now - Second(day * 86400); l.beings[0].stage = day < 1 ? "LifeStage_Newborn" : "LifeStage_Adult"; l.beings[0].activity = nil; change(&l.beings[0])
        var s = Encounter(World(Place.make("wind")), l); for n in s.needs { s.grown(Outer(Form(drawn: body, day: day)!, few: n.few, hatches: n.hatches, lies: n.lies), for: n.id) }; live(&s, 1); return s
    }
    private static func live(_ s: inout Encounter, _ seconds: Double, _ each: (Encounter) -> Void = { _ in }) { for i in 0..<Int((seconds * 30).rounded()) { s.step(1 / 30); if i % 30 == 29 { var l = s.seen; l.now += 1; s.tell(l) }; each(s) } }
    /// As `Game` does it, by `Hands`: what is asked of life comes back.
    private static func tap(_ s: inout Encounter, _ p: (x: Double, y: Double)) -> [Request] {
        var h = Hands(), r: [Request] = []; let d = h.down(.init(1, p.x * 393, p.y * 852), at: 0, under: s.under(p.x, p.y, finger: 26 / 852)); s.point(p.x, p.y); for x in d { r += s.act(x, now: now) }
        live(&s, 0.1); for x in h.up(1, at: 0.1, height: 852) { r += s.act(x, now: now) }; s.pointsNowhere(); return r
    }
    /// All of its pose, as the bones are now.
    private static func pose(_ s: Encounter) -> [Rows] { for case .body(_, let b) in s.parts { return b.bones }; return [] }
    private static func apart(_ a: Encounter, _ b: Encounter) -> Double { zip(pose(a), pose(b)).map { x, y in let d = SIMD3(x.x.w - y.x.w, x.y.w - y.y.w, x.z.w - y.z.w); return Double((d * d).sum()).squareRoot() }.max() ?? 0 }

    /// Every place that it has can be hit in the picture, from one side or another, and a tap there is answered there and at once. Life is asked what they think of that, by the spot.
    @Test(arguments: [("pip", 40.0), ("umber", 60), ("pip", 0.1)]) func eachPlaceAnswers(_ who: (String, Double)) throws {
        var s = Self.scene(who.0, day: who.1); let f = s.figure!; var left = Set(Touched.allCases.filter { f.somewhere($0) != nil }), said: [String] = []; #expect(left.isSuperset(of: [.nose, .crown, .cheek, .back]), "\(left)")
        for turn in 0..<8 where !left.isEmpty {
            s.turnWhoever(to: s.world.side(0) + Double(turn) * .pi / 4); Self.live(&s, 0.4); var found: [Touched: [(x: Double, y: Double)]] = [:]
            for j in 0..<200 { for i in 0..<100 { let p = (x: (Double(i) + 0.5) / 100, y: (Double(j) + 0.5) / 200); if s.under(p.x, p.y, finger: 26 / 852) == .somebody, let w = s.place(p.x, p.y), left.contains(w) { found[w, default: []].append(p) } } }
            for (w, l) in found.sorted(by: { $0.key.rawValue < $1.key.rawValue }) where l.count >= 4 { // about as large as a fingertip
                let m = (x: l.map(\.x).reduce(0, +) / Double(l.count), y: l.map(\.y).reduce(0, +) / Double(l.count)), p = l.min { hypot(($0.x - m.x) * 0.46, $0.y - m.y) < hypot(($1.x - m.x) * 0.46, $1.y - m.y) }!
                var a = s, b = s; let asked = Self.tap(&a, p); Self.live(&b, 0.1); guard a.tappedOn == w else { continue }; #expect(asked.map(\.act) == [.tap(w)] && asked[0].other == a.who?.id && a.felt().contains(w == .hard ? .knocked : .touched)); Self.live(&a, 0.25); Self.live(&b, 0.25); let moved = Self.apart(a, b); #expect(moved > 0.006 * a.figure!.tall, "\(who) \(w): it moves by \(moved)"); left.remove(w); said.append("\(w) \(l.count)")
            }
        }
        print("TOUCH", who, said); #expect(left.isEmpty, "\(who): nobody can reach \(left)")
    }
    /// Life is asked once a second at most, and never while a hand is busy with them: it would let go of them for that. Their body answers every time. And what life then says is done where they are, at once.
    @Test func lifeIsAskedOfATap() throws {
        var s = Self.scene("pip", day: 40); let p = try #require(s.sees(.cheek)); var n = 0; for _ in 0..<6 { n += Self.tap(&s, p).count; Self.live(&s, 0.1) }; #expect(n == 2, "\(n) in 1.2 s"); Self.live(&s, 9)
        var held = s; held.point(p.x, p.y); #expect(held.act(.touch, now: Self.now).map(\.act) == [.cuddle]); #expect(held.act(.tap, now: Self.now).isEmpty); var l = s.seen; l.beings[0].activity = .init(id: 70, action: "Action_Cuddle", doer: MorrowCore.Seen.caretaker, other: 1, began: l.now, ends: l.now + 60); var busy = s; busy.tell(l); Self.live(&busy, 0.2); #expect(Self.tap(&busy, try #require(busy.sees(.cheek))).isEmpty)
        for a in ["Action_LeanIn", "Action_ShyAway", "Action_TurnItsHead", "Action_Flinch"] { var x = s; _ = Self.tap(&x, p); let at = x.figure!.at; var l = x.seen; l.now += 1; l.beings[0].activity = .init(id: 71, action: a, doer: 1, began: l.now, ends: l.now + 4, answers: "Action_TapCheek"); x.tell(l); Self.live(&x, 0.3); #expect(x.figure!.playing == a, "\(a): \(x.figure!.playing ?? "nothing")"); Self.live(&x, 1.5); #expect(hypot(x.figure!.at.x - at.x, x.figure!.at.z - at.z) < 1, "\(a) goes somewhere") }
    }
    /// A hand that stays: they stay under it, and when it goes up, their head comes up into it.
    @Test(arguments: [("pip", 40.0), ("umber", 60), ("pip", 0.1)]) func strokingRaisesItsHead(_ who: (String, Double)) throws {
        var s = Self.scene(who.0, day: who.1) { $0.traits["Trait_Trustfulness"] = 0.95 }; let p = try #require(s.sees(.crown)); s.point(p.x, p.y); #expect(s.palm == nil); Self.live(&s, 0.1); #expect(s.palm != nil); let at = s.figure!.at; #expect(s.act(.touch, now: Self.now).map(\.act) == [.cuddle]); Self.live(&s, 1.5)
        var b = s; for i in 1...30 { s.point(p.x, p.y - 0.05 * Double(i) / 30); Self.live(&s, 1 / 30.0); Self.live(&b, 1 / 30.0) }; var up = 0.0; for _ in 0..<30 { Self.live(&s, 1 / 30.0); Self.live(&b, 1 / 30.0); up += (s.figure!.head.y - b.figure!.head.y) / 30 }
        #expect(up > min(0.05, 0.03 * s.figure!.tall), "\(who): its head comes up by \(up) of \(s.figure!.tall)"); #expect(length(s.figure!.at - at) < 0.4 * s.figure!.tall)
        #expect(s.act(.letGo, now: Self.now).map(\.kind) == [.stop]); s.pointsNowhere(); Self.live(&s, 0.1); #expect(s.palm == nil)
    }
    /// Whoever doesn't trust us goes down under a tap and shrinks from it, wherever that was. Whoever does is soon up again.
    @Test func aWaryOneDucks() throws {
        /// How far its head goes down, and how far it goes away from the finger, in the second after that.
        func shrinks(_ trust: Double) throws -> (down: Double, away: Double) {
            var s = Self.scene("pip", day: 40) { $0.traits["Trait_Trustfulness"] = trust }; let p = try #require(s.sees(.cheek)), at = s.figure!.somewhere(.cheek)!, to = s.figure!.middle - at, way = normalize(V3(to.x, 0, to.z)), was = s.figure!.head; _ = Self.tap(&s, p); var down = 0.0, away = 0.0
            for i in 0..<30 { Self.live(&s, 1 / 30.0); if i < 6 { continue }; let d = (s.figure!.head - was) / (24 * s.figure!.tall); down -= d.y; away += dot(d, way) }; return (down, away)
        }
        let wary = try shrinks(0.02), sure = try shrinks(0.95); #expect(wary.down > 0.03 && wary.away > sure.away + 0.02, "\(wary) \(sure)")
    }
    /// Asleep: an ear, half an eye, and only the third one wakes it.
    @Test func asleepItTakesThree() throws {
        func lids(_ taps: Int) throws -> Double {
            var s = Self.scene("pip", day: 40) { $0.activity = .init(id: 5, action: "Action_Sleep", doer: 1, began: Self.now - 600, ends: Self.now + 6000) }; Self.live(&s, 3); let p = try #require(s.sees(.back)); var open = 0.0
            for _ in 0..<taps { _ = Self.tap(&s, p); Self.live(&s, 0.4) }; for _ in 0..<15 { Self.live(&s, 1 / 30.0); if case .body(_, let b)? = s.parts.first(where: { if case .body = $0 { true } else { false } }) { open = max(open, b.eyes.map { Double($0.lid.x) }.max() ?? 0) } }; #expect(s.who?.activity?.action == "Action_Sleep"); return open
        }
        let l = try (0...3).map(lids); #expect(l[1] < 0.15 && l[2] > l[1] + 0.1 && l[3] > l[2] + 0.1, "\(l)")
    }
    /// Whoever is on their way stops for it, hops as anybody does, and only then goes on.
    @Test func aWandererStopsForIt() throws {
        var s = Self.scene("pip", day: 40) { $0.traits["Trait_Trustfulness"] = 0.9; $0.activity = .init(id: 7, action: "Action_Wander", doer: 1, began: Self.now, ends: Self.now + 600) }; for _ in 0..<300 where !s.figure!.going { Self.live(&s, 1 / 30.0) }; try #require(s.figure!.going)
        let p = try #require(s.sees(.back)); #expect(Self.tap(&s, p).map(\.act) == [.tap(.back)] && s.tappedOn == .back); let at = s.figure!.at, low = s.figure!.back.y - s.world.place.land.y(at.x, at.z); var high = 0.0; Self.live(&s, 1.2) { e in let f = e.figure!; high = max(high, f.back.y - e.world.place.land.y(f.at.x, f.at.z) - low) }
        #expect(high > 0.04 * s.figure!.tall, "it only rises by \(high)"); #expect(hypot(s.figure!.at.x - at.x, s.figure!.at.z - at.z) < 0.3); var goes = false; Self.live(&s, 8) { goes = goes || $0.figure!.going }; #expect(goes, "it never goes on")
    }
    /// Whoever knows that we are there takes small steps of their own, and never so far that they leave the picture. Not while they get a name, not while a hand has the ball, and never out from under a finger.
    @Test func itsOwnSteps() throws {
        func way(_ trust: Double, _ seconds: Double, _ change: (inout Encounter) -> Void = { _ in }) -> (far: Double, out: Int) {
            var s = Self.scene("pip", day: 40) { $0.traits["Trait_Trustfulness"] = trust }; change(&s); let at = s.figure!.at; var far = 0.0, out = 0
            Self.live(&s, seconds) { e in let f = e.figure!, h = e.world.follow.seen(f.middle); far = max(far, hypot(f.at.x - at.x, f.at.z - at.z)); if h.x < 0.05 || h.x > 0.95 || h.y < 0.05 || h.y > 0.95 { out += 1 } }; return (far, out)
        }
        for trust in [0.05, 0.95] { let w = way(trust, 40); #expect(w.far > 0.1 && w.far < 1.6 && w.out == 0, "\(trust): \(w)") }
        for trust in [0.05, 0.95] { let w = way(trust, 15) { $0.buttonsFrom = 0.69 }; #expect(w.far < 0.06, "it walks off while it gets a name: \(w)") }
        do { var s = Self.scene("pip", day: 40) { $0.traits["Trait_Trustfulness"] = 0.95 }; let b = s.world.follow.seen(s.ballAt!); s.point(b.x, b.y); _ = s.act(.take(s.ballId!), now: Self.now); Self.live(&s, 0.5); func off() -> Double { hypot(s.figure!.at.x - s.ballAt!.x, s.figure!.at.z - s.ballAt!.z) }; let was = off(); Self.live(&s, 8); #expect(off() < was + 0.15, "it walks off while one holds the ball: \(was) \(off())") }
        var s = Self.scene("pip", day: 40) { $0.traits["Trait_Trustfulness"] = 0.05 }; let p = try #require(s.sees(.back)), at = s.figure!.at; s.point(p.x, p.y); Self.live(&s, 10); let gone = hypot(s.figure!.at.x - at.x, s.figure!.at.z - at.z); #expect(gone < 0.3 && s.under(p.x, p.y, finger: 26 / 852) == .somebody, "it has gone \(gone) away from under the finger")
    }
    /// What was there before: the ball comes along, and the ground beside them is the ground.
    @Test func whatIsBesideThemStays() {
        let s = Self.scene("pip", day: 40), b = s.world.follow.seen(s.ballAt!); #expect(s.under(b.x, b.y) == .thing(s.ballId!)); var e = s; e.point(b.x, b.y); _ = e.act(.take(s.ballId!), now: Self.now); Self.live(&e, 0.2); #expect(e.palm == nil && e.held != nil)
        var ground = 0; for y in stride(from: 0.8, to: 0.98, by: 0.02) { for x in stride(from: 0.1, to: 0.9, by: 0.1) { switch s.under(x, y) { case .ground, .own, .thing: ground += 1; default: break } } }; #expect(ground > 70, "\(ground) of 81")
        e = s; e.point(0.15, 0.93); Self.live(&e, 0.2); #expect(e.palm == nil)
    }
}
