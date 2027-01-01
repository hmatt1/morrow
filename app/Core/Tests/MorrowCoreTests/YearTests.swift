// The year: what life says of it, and that it changes a country without anybody seeing it change.
import Foundation
import Testing
@testable import MorrowCore

@Suite struct Years {
    /// As the simulation works out a cycle (SIMULATION.md, section 5).
    private func strength(_ y: Double, _ peak: Double) -> Double { (1 + cos(2 * .pi * (y - peak))) / 2 }
    private func cycles(_ y: Double) -> [String: Double] { ["Signal_Winter": strength(y, Year.winter), "Signal_Harvest": strength(y, Year.harvest), "Signal_Daylight": 1] }
    private var here: [Country] { Country.all.filter { Year.all[$0.id] != nil } }
    /// How far two colors are from one another for an eye (Oklab). 0.02 is hardly to be seen side by side.
    private func apart(_ a: String, _ b: String) -> Double {
        func lab(_ h: String) -> V3 { let c = light(h), l = cbrt(0.4122214708 * c.x + 0.5363325363 * c.y + 0.0514459929 * c.z), m = cbrt(0.2119034982 * c.x + 0.6806995451 * c.y + 0.1073969566 * c.z), s = cbrt(0.0883024619 * c.x + 0.2817188376 * c.y + 0.6299787005 * c.z); return V3(0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s) }
        return length(lab(a) - lab(b))
    }

    /// Winter alone is as deep in autumn as in spring. With the harvest there is only one day it can be.
    @Test func twoNumbersSayWhichDayItIs() {
        for d in stride(from: 0, to: 365, by: 3) { let y = Double(d) / 365, g = Year(cycles(y))!.at, off = abs(g - y); #expect(min(off, 1 - off) < 1e-9, "day \(d): \(g)") }
        #expect(Year([:]) == nil && Year(["Signal_Winter": 1]) == nil)
    }
    @Test func winterIsWhenTheOntologyHasIt() throws {
        var up = URL(fileURLWithPath: #filePath); while up.path.count > 4, !FileManager.default.fileExists(atPath: up.appendingPathComponent("ontology/samples/time.jsonld").path) { up.deleteLastPathComponent() }
        guard let d = try? Data(contentsOf: up.appendingPathComponent("ontology/samples/time.jsonld")) else { return } // the app can be built without it
        let graph = try #require((JSONSerialization.jsonObject(with: d) as? [String: Any])?["@graph"] as? [[String: Any]])
        for (id, at) in [("life:Cycle_Winter", Year.winter), ("life:Cycle_Harvest", Year.harvest)] { #expect(graph.first { $0["@id"] as? String == id }?["peaksAt"] as? Double == at) }
    }
    /// Every country has a year, and none of it is misspelled.
    @Test func itSpeaksOfWhatIsThere() {
        #expect(Set(Country.all.map(\.id)).isSubset(of: Set(Year.all.keys)))
        for c in here { let l = Year.all[c.id]!, p = Place.make(c.id)
            for m in l.marks { for n in Array((m.colors ?? [:]).keys) + Array((m.dusk ?? [:]).keys) { #expect(c.hours[0].colors[n] != nil, "\(c.id) has no color \(n)") }; for n in (m.numbers ?? [:]).keys { #expect(c.hours[0].numbers[n] != nil, "\(c.id) has no number \(n)") }; #expect(m.own?.count == l.own?.count || m.own == nil); if p.setting != nil { #expect((m.plants?.count ?? 0) <= p.setting!.growths.count, "\(c.id)") } }
        }
    }
    /// At the time of year it was drawn in, it is the country of the web version, to the last bit.
    @Test func itsDayIsTheOneItWasDrawnIn() {
        for c in here {
            let y = Year(Year.all[c.id]!.drawn), d = y.over(c); for (a, b) in zip(c.hours, d.hours) { #expect(a.numbers == b.numbers); for (n, v) in a.colors { #expect(apart(v, b.colors[n]!) < 1e-6, "\(c.id) \(n)") } }; #expect(c.sun == d.sun)
            let drawn = Place.make(c.id); var w = World(drawn), v = World(drawn.at(y)); let p = w.picture(0.46), q = v.picture(0.46)
            #expect(p.plants == q.plants); #expect(p.fresh.map(\.plants) == q.fresh.map(\.plants)); if let s = p.setting, let t = q.setting { #expect(s.plants == t.plants && s.fresh.map { $0.map(\.plants) } == t.fresh.map { $0.map(\.plants) }); #expect(s.lists == Array(t.lists.prefix(s.lists.count)) && t.lists.dropFirst(s.lists.count).allSatisfy(\.isEmpty)) }
        }
    }
    /// Nobody sees it from one day to the next. After two weeks at its quickest it is there, but for Bone desert.
    @Test func itGoesOverSlowly() {
        for c in here {
            let days = (0...378).map { Year(Double($0) / 365).over(c) }; var day = 0.0, weeks = 0.0
            for d in 0..<364 { for h in 0..<c.hours.count { for n in c.hours[h].colors.keys { let a = days[d].hours[h].colors[n]!; day = max(day, apart(a, days[d + 1].hours[h].colors[n]!)); weeks = max(weeks, apart(a, days[d + 14].hours[h].colors[n]!)) } } }
            print("YEAR \(c.id) most in a day \(String(format: "%.4f", day)), in two weeks \(String(format: "%.3f", weeks))")
            #expect(day < 0.012, "\(c.id): \(day)"); if c.id != "bones" { #expect(weeks > 0.03, "\(c.id): \(weeks)") } else { #expect(weeks < 0.01) }
        }
    }
    /// It never asks more of the phone than the country as it was drawn has room for.
    @Test func lessGrowsAndNeverTooMuch() {
        for c in here { let drawn = Place.make(c.id); for m in stride(from: 0.04, to: 1, by: 0.125) {
            let p = drawn.at(Year(m)); for g in p.setting?.growths ?? [] { for (i, l) in g.lods.enumerated() { for k in 0..<12 { #expect(g.plant(.init(lod: i, i: k - 6, j: k % 3 - 2)).count <= Int((l.per * g.square * g.square).rounded(.up)), "\(c.id) \(m)") } } }
        } }
        func blades(_ y: Double?) -> Int { var w = World(Place.make("wind", y.map { Year($0) })); return w.picture(0.46).plants.reduce(0) { $0 + $1.count } }; #expect(blades(0.04) < blades(nil))
    }
    /// What only one of them has.
    @Test func leavesFallAndBirdsPass() {
        func lists(_ id: String, _ y: Double, _ t: Double = 0) -> [[F4]] { var w = World(Place.make(id, Year(y))); let c = Cast(); for _ in 0..<Int(t * 10) { w.step(0.1, c) }; return w.picture(0.46).setting?.lists ?? [] }
        if here.contains(where: { $0.id == "wood" }) { #expect(lists("wood", 0.8)[2].count == 90 && lists("wood", 0.3)[2].isEmpty); #expect(lists("wood", 0.8)[2].allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }) }
        if here.contains(where: { $0.id == "tide" }) { #expect(lists("tide", 0.79, 4).last!.count == lists("tide", 0.5, 4).last!.count + 57) }
        if here.contains(where: { $0.id == "marsh" }) { let winter = lists("marsh", 0.04)[0], summer = lists("marsh", 0.62)[0]; #expect(winter[2].x < summer[2].x * 0.5) }
    }
}
