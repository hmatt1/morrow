// The first minute in each country, and what stays after a goodbye (Beginning.swift).
import Foundation
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct Beginnings {
    private let now: Second = 1_800_000_000
    private static let drawn = ["wind"] + Countries.all.map(\.id)
    private func place(_ id: String) -> Place { made[id] ?? Place.make(id) }
    /// Somebody at that moment, in the place where eggs lie there.
    private func game(_ id: String, _ what: String, hour: Double = 0, kept: Kept = Kept()) -> Encounter { let l = StandIn(now: now, as: what); var s = l.seen; s.beings[0].place = Beginning.of(id).place; var e = Encounter(World(place(id), hour: hour), s, kept: kept); e.grow(by: l); return e }
    private func live(_ e: inout Encounter, _ seconds: Double) { for _ in 0..<Int(seconds * 60) { e.step(1 / 60) } }
    private func scenery<T>(_ e: Encounter, _: T.Type) -> T { e.world.theScenery as! T }

    @Test func allTenAreThere() { #expect(Set(Beginning.all.keys) == ["wind", "tide", "marsh", "canyon", "snow", "wood", "heath", "rain", "bones", "high"]) }

    /// The ontology says in which of its places the egg lies.
    private static let ontology = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../ontology/samples/countries.jsonld")
    @Test(.enabled(if: (try? String(contentsOf: ontology, encoding: .utf8).contains("eggLiesIn")) == true, "the ontology on this branch doesn't say yet where eggs lie")) func theyLieWhereTheOntologySays() throws {
        let all = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.ontology)) as! [String: Any], homes = (all["@graph"] as! [[String: Any]]).filter { $0["eggLiesIn"] != nil }; #expect(homes.count == 10)
        for h in homes { let id = (h["@id"] as! String).replacingOccurrences(of: "life:HomeKind_", with: "").lowercased(); #expect(Beginning.all[id]?.place == (h["eggLiesIn"] as! String).replacingOccurrences(of: "life:", with: ""), "\(id)") }
    }

    /// Plain, short, without a number and without asking for anything.
    @Test func whatIsSaid() {
        for (id, b) in Beginning.all {
            #expect(b.found.count == 2 && b.next.count == 2 && b.stays.count == 1 && b.before.contains("{name}"), "\(id)")
            for l in b.found + b.next + b.stays + [b.before] { #expect(l.rangeOfCharacter(from: .decimalDigits) == nil && !l.contains("!") && !l.contains("'") && l.hasSuffix("."), "\(l)"); for s in l.components(separatedBy: ". ") { #expect(s.split(separator: " ").count <= 15, "\(s)") } }
        }
        #expect(Set(Beginning.all.values.map { $0.found[0] }).count == 10 && Set(Beginning.all.values.map { $0.stays[0] }).count == 10)
    }

    /// It lies in its place, dry, and in nobody's way. Where half its shell goes there is water or ground.
    @Test(arguments: drawn) func itLiesThere(_ id: String) {
        let b = Beginning.of(id), p = place(id), w = World(p), spot = w.spot(b.place)!, q = w.free(b.x, b.z, 0.2), y = p.land.y(b.x, b.z); #expect(length(V3(b.x - spot.x, 0, b.z - spot.z)) < 1.3, "\(id)"); #expect(abs(q.x - b.x) + abs(q.z - b.z) < 1e-9, "\(id)")
        if let water = w.water(b.x, b.z), id != "wind" { #expect(y > water, "\(id): \(y), and water at \(water)") }
        if let g = b.goes { let water = w.water(g[0], g[1]); #expect(water != nil, "\(id)"); if id != "tide" { #expect(water! > p.land.y(g[0], g[1]) + 0.02, "\(id)") } }
    }

    /// Found: nothing is written, and its own line is spoken; in the picture, and not at its edge. Held: nearer. After a goodbye, other words.
    @Test(arguments: drawn) func howOneMeetsIt(_ id: String) {
        var e = game(id, "egg"); live(&e, 3); let b = Beginning.of(id); #expect(e.line.isEmpty && e.line.spoken == b.found[0]); let at = e.figure!.at; #expect(abs(at.x - b.x) + abs(at.z - b.z) < 1e-9)
        let q = e.world.follow.seen(at + V3(0, 0.25, 0)); #expect(q.x > 0.35 && q.x < 0.65 && q.y > 0.45 && q.y < 0.85, "\(id): \(q)")
        _ = e.act(.touch, now: now); live(&e, 12); let n = e.world.follow.seen(at + V3(0, 0.25, 0)); #expect(n.far < q.far); #expect(e.world.wind.hush > 0.95)
        _ = e.act(.letGo, now: now); live(&e, 4); #expect(e.world.wind.hush < 0.05)
        var kept = Kept(); kept.parted = [99]; #expect(game(id, "egg", kept: kept).line.spoken == b.next[0])
        var g = game(id, "gone"); live(&g, 1); #expect(g.line.after.isEmpty && g.line.spoken.hasSuffix(b.stays[0]))
    }

    private func held(_ id: String, _ seconds: Double = 14) -> Encounter { var e = game(id, "egg"); live(&e, 2); _ = e.act(.touch, now: now); live(&e, seconds); return e }
    /// The second knock, and so long after it.
    private func hatched(_ id: String, _ seconds: Double, hour: Double = 0) -> Encounter {
        var e = game(id, "ripe", hour: hour); live(&e, 1); let l = StandIn(now: now, as: "hatched"); var s = l.seen; s.beings[0].place = Beginning.of(id).place; e.tell(s); e.grow(by: l); _ = e.act(.knock, now: now); _ = e.act(.knock, now: now); live(&e, seconds); return e
    }
    @Test func theSeaComesToLook() { var e = game("tide", "egg"); live(&e, 2); #expect(scenery(e, Tide.self).level < -0.25); _ = e.act(.touch, now: now); live(&e, 14); #expect(scenery(e, Tide.self).level > -0.08); _ = e.act(.letGo, now: now); live(&e, 40); #expect(scenery(e, Tide.self).level < -0.25) }
    /// Two flowers open for it even by day, and no others.
    @Test func lightsComeToTheHand() { var e = game("marsh", "egg"); live(&e, 2); #expect(scenery(e, Marsh.self).flowers.allSatisfy { $0.open < 0.05 }); _ = e.act(.touch, now: now); live(&e, 14); #expect(scenery(e, Marsh.self).flowers.filter { $0.open > 0.9 }.count == 2) }
    @Test func thereIsMoreRoomInTheSnow() { let b = Beginning.of("snow"); var e = game("snow", "egg"); live(&e, 2); #expect(scenery(e, Snow.self).sheet.deep(b.x, b.z + 0.2) > 0.5 && scenery(e, Snow.self).sheet.deep(b.x - 0.5, b.z) < 0.2); #expect(scenery(held("snow"), Snow.self).sheet.deep(b.x - 0.5, b.z) > 0.5) }

    /// Before the shell falls nothing happens. Then the country says its word by itself.
    @Test func theCountrySaysItsWord() {
        #expect(scenery(hatched("rain", 2), Rain.self).hard == 0); #expect(scenery(hatched("rain", 7), Rain.self).hard > 0.3)
        #expect(scenery(hatched("snow", 6), Snow.self).falls > 0.5); let night = scenery(hatched("snow", 6, hour: 1), Snow.self); #expect(night.news != nil && night.falls < 0.1)
        #expect(scenery(hatched("tide", 9), Tide.self).level > -0.1); #expect(scenery(hatched("marsh", 7), Marsh.self).flowers.filter { $0.open > 0.5 }.count > 5); #expect(scenery(hatched("wood", 6), Wood.self).shafts.allSatisfy { $0.on > 0.95 })
        #expect(hatched("wind", 2.1).world.wind.gusts.isEmpty && !hatched("wind", 3).world.wind.gusts.isEmpty)
    }
    /// The light stays where somebody lay, also where it had wandered off.
    @Test func theLightStays() { var e = game("wood", "gone"); live(&e, 8); let s = scenery(e, Wood.self).shafts[0]; #expect(length(V3(s.x - e.figure!.at.x, 0, s.z - e.figure!.at.z)) < 0.4) }
}
