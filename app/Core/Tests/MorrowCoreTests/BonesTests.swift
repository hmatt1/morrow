// Bone desert (Countries/Bones.swift).
import Foundation
import Testing
@testable import MorrowCore
import MorrowStandIn

private let pond = Pond(wind: 0, clear: 0, glow: .zero, Rings(), Eye(), 0)

@Suite struct BoneDesert {
    private let p = made["bones"]!, w = CountryNumbers.of("bones").own!
    private func bones() -> Bones { p.setting!.scenery as! Bones }
    private func here(_ f: (inout Around) -> Void = { _ in }) -> Around { around(p) { $0.hour = 0; $0.at = V3(0.3, 0.5, -0.4); $0.size = 1; $0.eye.look(from: V3(0.5, 1.6, 6.6), to: V3(0.3, 0.6, -0.4)); f(&$0) } }

    /// Its struct goes on with the ribs, two rows each.
    @Test func shadersKnowTheSame() throws { #expect(try fields("BonesTold", "Countries/Bones.metal") == fields(BonesTold(pond: pond)) + ["rib \(Rib.all.count * 2)"]); #expect(MemoryLayout<BonesTold>.size == 32 * 16 && Rib.all.count == 19); #expect(told(bones(), p, here()).0.told.count == 32 + 38) }
    @Test func whatIsThereIsTheSame() {
        let s = p.setting!; same([sum(four(s.always[0]))], w["rain"]!); let stars = Bones.stars.all; #expect(stars.count == 44000); let ways = stride(from: 0, to: stars.count, by: 2).map { stars[$0] }, chances = stride(from: 1, to: stars.count, by: 2).flatMap { [stars[$0].x, stars[$0].y] }; same([sum(four(ways)), sum(chances)], w["stars"]!)
        let one = Ancient(t: 3.217, bow: 0.4, glow: 0.3).drawn(0, 1); same([Double(one.count), sum(one.flatMap { [$0.x, $0.y, $0.z] })], w["ancient"]!, 1e-4); #expect(one.count == Ancient.count * 4)
        let i = s.pieces.first { $0.way.color == "bones_bone" }!; if case .mesh(let n) = i.of { same([s.meshes[n].vertices.reduce(0) { $0 + Double($1.r) }], w["hollow"]!) }; same([Double(p.clouds.count), sum(four(p.clouds.map(\.0))), sum(four(p.clouds.map(\.1)))], w["clouds"]!)
    }
    /// Only the stars in the picture are drawn, and none of them is missing.
    @Test func starsInThePicture() {
        let all = Bones.stars.all; var e = Eye(); e.fit(0.46)
        for (x, y, z) in [(0.0, 0.2, -1.0), (0.4, 1.2, 0.3), (-1, 0.02, 0.2), (0.01, 9, 0), (0.3, -0.4, 1)] {
            e.look(from: .zero, to: V3(x, y, z)); let seen = Bones.stars.seen(e), there = Set(stride(from: 0, to: seen.count, by: 2).map { seen[$0] }), m = e.matrix; #expect(seen.count < 6000, "\(seen.count)"); var missing = 0
            for i in stride(from: 0, to: all.count, by: 2) { let s = all[i], q = m * SIMD4(Double(s.x), Double(s.y), Double(s.z), 1); if q.w > 0, abs(q.x) < q.w * 1.02, abs(q.y) < q.w * 1.02, !there.contains(s) { missing += 1 } }; #expect(missing == 0)
        }
    }
    /// It rains, then it blooms, for one day by the clock, and then all of it is gone.
    @Test func itBloomsForOneDay() {
        var b = bones(); let a = here(); live(&b, 2, a); #expect(b.bloom == 0 && b.fall == 0 && told(b, p, a).0.hides.isSuperset(of: ["bones_flower", "bones_rain", "bones_star"])); b.happen(at: a.at, way: nil, a); live(&b, 3, a); #expect(b.fall > 0.9 && b.news == "Action_BatheInRain" && b.bloom == 0); #expect(told(b, p, a).1.center.y < 30)
        live(&b, 12, a); #expect(b.fall == 0 && b.bloom > 0.85 && b.news == nil && told(b, p, a).0.hides.contains("bones_rain") && !told(b, p, a).0.hides.contains("bones_flower")); b.resume(after: 20 * 3600); live(&b, 1, a); #expect(b.bloom > 0.85); b.resume(after: 23.5 * 3600); #expect(b.bloom < 0.4 && b.bloom > 0)
        _ = b.tread(); b.resume(after: 86399.5); live(&b, 1, a); #expect(b.bloom == 0); #expect(b.tread().contains { if case .forget = $0 { true } else { false } })
    }
    /// The same through a save: it has rained, the app is closed, and hours later the flowers are still there. Two days later they aren't.
    @Test func flowersWaitForSomebody() throws {
        let now: Second = 1_800_000_000, life = StandIn(now: now); var s = Encounter(World(p, hour: 0), life.seen); _ = s.act(.happen(nil), now: now); let save = try Save(Save(written: now, country: "bones", choices: Choices(), kept: s.kept, waiting: [], life: []).bytes())
        func open(after: Second) -> Bool { var l = life.seen; l.now = now + after; var s = Encounter(World(p, hour: 0), l, kept: save.kept); s.step(1 / 60); return !s.picture(0.46).setting!.hides.contains("bones_flower") }; #expect(open(after: 5 * 3600) && !open(after: 48 * 3600)); #expect(Encounter(World(p, hour: 0), life.seen).kept.said.isEmpty)
        // And while the app sleeps.
        var later = life.seen; later.now = now + 3 * 3600; s.tell(later); s.step(1 / 60); #expect(!s.picture(0.46).setting!.hides.contains("bones_flower")); later.now = now + 30 * 3600; s.tell(later); s.step(1 / 60); #expect(s.picture(0.46).setting!.hides.contains("bones_flower"))
    }
    /// Where somebody has walked the ground remembers it, and it has to reach the graphics card.
    @Test func tracksStay() {
        let now: Second = 1_800_000_000; let life = StandIn(now: now); var l = life.seen, s = Encounter(World(p, hour: 0), l); s.grow(by: life); _ = s.picture(0.46); l.beings[0].activity = Activity(id: 5, action: "Action_Wander", doer: 1, began: now, ends: now + 99); s.tell(l); var worn = 0
        for _ in 0..<900 { s.step(1 / 60); if let t = s.picture(0.46).tracks { worn = max(worn, stride(from: 1, to: t.bytes.count, by: 2).filter { t.bytes[$0] > 100 }.count) } }; #expect(worn > 10, "\(worn)")
    }
    /// Afraid, and the one in the stars bends down. By night stars fall, and flowers shine.
    @Test func itBendsDown() {
        var b = bones(); let a = here { $0.hour = 1; $0.fear = 1 }; live(&b, 8, a); #expect(b.sky.bow > 0.9 && b.sky.glow > 0.7); let head = Ancient.count * 4; #expect(told(b, p, a).0.lists[1].count == head); b.happen(at: a.at, way: nil, a); live(&b, 14, a); #expect(told(b, p, a).1.lamp.0.w > 0.5 && told(b, p, a).1.center.y < -100)
        b = bones(); live(&b, 8, here { $0.hour = 1 }); #expect(b.sky.bow == 0)
    }
}
