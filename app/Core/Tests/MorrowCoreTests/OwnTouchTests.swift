// What only one country does when a finger comes down in it (Scenery.down, Kit/Heads.swift).
import Foundation
import MorrowStandIn
import Testing
@testable import MorrowCore

@Suite struct OwnTouchTests {
    private static let now: Second = 1_800_000_000
    private static func scene(_ id: String, _ place: String = "PlaceKind_Clearing", hour: Double = 0) -> Encounter {
        let l = StandIn(now: now, as: "known"); var s = l.seen; s.beings[0].place = place; var e = Encounter(World(made[id] ?? Place.make(id), hour: hour), s); e.grow(by: l); for _ in 0..<90 { e.step(1 / 30) }; _ = e.picture(0.46); return e
    }
    private static func find(_ e: Encounter, _ good: (Under) -> Bool) -> (x: Double, y: Double)? { for j in 0..<94 { for i in 0..<47 { let x = 0.04 + Double(i) * 0.02, y = 0.97 - Double(j) * 0.01; if good(e.under(x, y)) { return (x, y) } } }; return nil }
    private static func live(_ e: inout Encounter, _ s: Double) { for _ in 0..<Int((s * 60).rounded()) { e.step(1 / 60) } }

    /// It bursts under the finger, the wind takes the seeds along, life hears the country's word once, and later there are new ones.
    @Test func aSeedHead() throws {
        var e = Self.scene("wind"); let p = try #require(Self.find(e) { if case .own = $0 { true } else { false } }, "no seed head to be seen"); guard case .own(let i) = e.under(p.x, p.y) else { return }
        let was = e.hears.own.taps; e.finger(at: p); Self.live(&e, 0.05); #expect(e.world.seedHeads.all[i].left == 0 && e.picture(0.46).guests!.lists.suffix(2).first!.count >= 20 * 4); #expect(e.hears.own.taps > was && e.hears.own.struck == Turf.Kind.puff.rawValue || e.hears.own.struck == Turf.Kind.grass.rawValue); #expect(!e.world.wind.gusts.isEmpty && e.world.fingered != nil)
        e.finger(at: nil); #expect(e.act(.own(i), now: Self.now).count == 1 && e.act(.own(i), now: Self.now).isEmpty); #expect(e.under(p.x, p.y) != .own(i)); Self.live(&e, 45); #expect(e.world.seedHeads.all[i].left == 1)
    }
    /// A finger drawn through them takes them along, and so does the wind that somebody sends, but not every breath of air.
    @Test func moreOfThem() {
        var w = World(Place.make("wind")), c = Cast(); c.focus = V3(0.4, w.place.land.y(0.4, -1.2) + 0.5, -1.2); for _ in 0..<600 { w.step(1 / 60, c) }; #expect(w.seedHeads.all.allSatisfy { $0.left == 1 }); w.happen(at: c.focus, way: 1); for _ in 0..<150 { w.step(1 / 60, c) }; #expect(w.seedHeads.all.contains { $0.left < 1 })
    }
    /// One wave comes up to the finger and no farther, takes the tracks with it, and is gone again. Nobody has to leave for the dry rock because of it.
    @Test func aWave() throws {
        var e = Self.scene("tide"); let p = try #require(Self.find(e) { if case .ground(let s) = $0 { s.z > -1.5 && s.z < 2 && e.world.place.land.y(s.x, s.z) < 0.1 && e.world.place.land.y(s.x, s.z) > e.world.water(s.x, s.z)! + 0.02 } else { false } }); e.finger(at: p); Self.live(&e, 0.05); let at = try #require(e.world.fingered); e.finger(at: nil)
        func sea() -> Tide { e.world.theScenery as! Tide }; var reached = false, farthest = -99.0
        for _ in 0..<(60 * 7) { e.step(1 / 60); let s = sea(); for k in -40...20 { let z = at.z + Double(k) * 0.1; if s.lapped(at.x, z, e.world.place.land) { farthest = max(farthest, z); reached = reached || abs(z - at.z) < 0.11 } }; #expect(s.spot("PlaceKind_Clearing") == nil) }
        #expect(reached && farthest < at.z + 0.15, "\(farthest) \(at.z)"); #expect(!sea().lapped(at.x, at.z - 3, e.world.place.land) && sea().washes(e.world.place.land) == nil)
    }
    /// The stone carries the knock, the other side answers, and then the third voice. Life is told, and what it says back doesn't make another one.
    @Test func aWall() throws {
        var e = Self.scene("canyon"); let p = try #require(Self.find(e) { $0 == .own(World.wall) }); func c() -> Canyon { e.world.theScenery as! Canyon }; let said = c().said.count; e.finger(at: p); Self.live(&e, 0.1); #expect(c().voices.contains { $0.much > 0.9 && $0.far < 3 }); #expect(e.hears.own.struck == Turf.Kind.rock.rawValue && e.picture(0.46).frame.touched == .zero); e.finger(at: nil)
        #expect(e.act(.own(World.wall), now: Self.now).count == 1); Self.live(&e, 1.5); #expect(c().said.count > said && c().said.who == 1); e.world.hear("Signal_Echo", 0.8); Self.live(&e, 2.4); #expect(c().third > 0 && c().said.who == 2)
        for (x, y) in [(0.3, 0.97), (0.5, 0.01)] { #expect(e.under(x, y) != .own(World.wall), "\(x) \(y)") }
    }
    /// Round whoever lives there a finger is busy with the ground. Anywhere else it turns the camera, and lets go of the ground.
    @Test func whoTurnsTheCamera() throws {
        var e = Self.scene("wind"); let at = e.figure!.at; func way() -> V3 { e.world.eye.back }
        let near = try #require(Self.find(e) { if case .ground(let s) = $0 { hypot(s.x - at.x, s.z - at.z) < 1.3 } else { false } }), far = try #require(Self.find(e) { if case .ground(let s) = $0 { hypot(s.x - at.x, s.z - at.z) > 6 } else { false } })
        func draw(_ p: (x: Double, y: Double)) -> Double { e.finger(at: p); e.step(1 / 60); let was = way(); for i in 1...20 { e.finger(at: (p.x + Double(i) * 0.01, p.y)); _ = e.act(.look(4, 0), now: Self.now); e.step(1 / 60) }; let d = length(way() - was); e.finger(at: nil); return d }
        let a = draw(near); #expect(a < 0.03, "\(a)"); Self.live(&e, 3); let b = draw(far); #expect(b > 0.1, "\(b)"); _ = e.act(.look(90, 0), now: Self.now); let was = way(); e.step(1 / 60); Self.live(&e, 0.5); #expect(length(way() - was) > 0.05)
    }
}
