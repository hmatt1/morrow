// Rain terraces: what only they have. That their land, plants, colors and moments are those of the web version, CountriesTests.swift tests for every country.
import Foundation
import Testing
@testable import MorrowCore

@Suite struct RainTerraces {
    private let p = made["rain"]!
    private func rain() -> Rain { p.setting!.scenery as! Rain }
    private func around(_ f: (inout Around) -> Void = { _ in }) -> Around {
        var w = Wind(p.country.wind); w.step(1 / 60); var a = Around(wind: w, land: p.land); a.dt = 1 / 60; a.at = V3(0.1, 0.4, -0.1); a.back = V3(0.1, 0.6, -0.1); a.size = 0.9; a.eye.look(from: V3(0, 1.6, 6), to: a.at); f(&a); return a
    }
    private func live(_ s: inout Rain, _ seconds: Double, _ a: Around) { var a = a; for i in 0..<Int(seconds * 60) { a.t = Double(i) / 60; s.step(a) } }
    private func told(_ s: Rain, _ a: Around) -> (Setting.Drawn, Frame) { var d = Setting.Drawn(), f = Frame(); s.tell(a, p.country, &d, &f); return (d, f) }

    @Test func shadersKnowTheSame() throws { #expect(try fields("RainTold", "Countries/Rain.metal") == fields(RainTold())); #expect(MemoryLayout<RainTold>.size == 39 * 16) }
    /// Walls, water, the mound, leaves in heaps and a frog, corner by corner, with all that their shaders read in place of colors.
    @Test func whatStandsThereIsTheSame() {
        let w = CountryNumbers.of("rain").own!, m = p.setting!.meshes
        for n in ["walls", "water", "mound", "heaps", "frog"] {
            let v = w[n]!, one = m.filter { Double($0.vertices.count) == v[0] }; #expect(one.count == 1, "\(n)"); guard let o = one.first?.vertices else { continue }
            var is_ = [sum(o.flatMap { [$0.x, $0.y, $0.z] }), sum(o.flatMap { [$0.nx, $0.ny, $0.nz] })]; if v.count > 3 { is_ += [sum(o.flatMap { [$0.r, $0.g, $0.b] }), sum(o.flatMap { [$0.r2, $0.g2, $0.b2] })] }; for (a, b) in zip(is_, v.dropFirst()) { #expect(abs(a - b) < 2e-3 * max(1, abs(b)), "\(n): \(a), not \(b)") }
        }
        var s = rain(); let a = around(); s.happen(at: .zero, way: nil, a); live(&s, 4, a); let d = told(s, a).0; same([sum(four(d.lists[1]))], w["rice"]!); same([sum(four(d.lists[2])), sum(four(d.lists[3]))], w["lines"]!)
    }
    /// The word brings a short warm rain: the cloud comes first, then the drops, and then it is over. Asked once more, it goes sooner. And life can say so, too.
    @Test func itRainsForAWhile() {
        var s = rain(); let a = around(); live(&s, 90, a); #expect(!s.raining && s.hard == 0 && told(s, a).0.lists[2].isEmpty && s.news == nil); s.happen(at: .zero, way: nil, a); live(&s, 1, a); #expect(s.raining && s.hard == 0)
        live(&s, 8, a); let (d, f) = told(s, a); #expect(s.hard == 1 && !d.lists[2].isEmpty && s.news != nil && f.air_clouds.w > 1.6); live(&s, 32, a); #expect(!s.raining && s.hard == 0); #expect(told(s, a).1.air_clouds.w < 1)
        s.happen(at: .zero, way: nil, a); live(&s, 5, a); s.happen(at: .zero, way: nil, a); live(&s, 5, a); #expect(s.hard == 0); s.hear("Signal_WarmRain", 0.8); live(&s, 90, a); #expect(s.hard == 1); s.hear("Signal_Tide", 1); s.hear("Signal_WarmRain", 0); live(&s, 5, a); #expect(s.hard == 0)
    }
    /// A leaf for whoever fits under one, and while it rains that is where one lives. Whoever bathes stays out, and whoever is too large has none.
    /// An ordinary rain, which comes from far: softer than the warm one, and nobody calls it that. The warm one can still be called into it, and goes again.
    @Test func itHearsLife() {
        let a = around(); var s = rain(); live(&s, 1, a); s.hear("Signal_Rain", 0.5); live(&s, 8, a); #expect(s.raining && abs(s.hard - 0.65) < 1e-9 && s.news == nil, "\(s.hard)"); s.happen(at: .zero, way: nil, a); live(&s, 4, a); #expect(s.hard == 1 && s.news != nil); s.happen(at: .zero, way: nil, a); live(&s, 4, a); #expect(abs(s.hard - 0.65) < 1e-9 && s.news == nil)
        s.hear("Signal_Rain", 0); live(&s, 5, a); #expect(s.hard == 0 && !s.raining); s.hear("Signal_WarmRain", 0.8); live(&s, 5, a); #expect(s.news != nil); s.hear("Signal_WarmRain", 0); live(&s, 0.5, a); #expect(s.news != nil); live(&s, 4, a); #expect(s.hard == 0 && s.news == nil)
        var there = rain(); there.hear("Signal_Rain", 1); #expect(there.hard == 1 && told(there, a).0.lists[2].count > 0)
    }
    /// Lightning: the whole picture turns light, seldom, and never the moon.
    @Test func thereIsLightning() {
        let a = around(); var s = rain(), last = -99.0, t = 0.0, times = 0, most = 0.0, was = 0.0; s.hear("Signal_Rain", 1); for _ in 0..<(60 * 60) { s.step(a); #expect(s.flash == 0) }; s.hear("Signal_Thunderclap", 1); let dark = told(s, a)
        for _ in 0..<(90 * 60) {
            s.step(a); t += 1 / 60; most = max(most, s.flash); if s.flash > 0.3, was <= 0.3 { times += 1; #expect(t - last > 6.9); last = t }; was = s.flash
            if s.flash > 0.95 { let (d, f) = told(s, a); #expect(f.hour.low.x >= dark.1.hour.low.x && f.hour.ground2.x != dark.1.hour.ground2.x || f.hour.ground2 == .zero); #expect(f.hour.disc == dark.1.hour.disc && f.hour.dim_moon_heat == dark.1.hour.dim_moon_heat && d.told != dark.0.told) }
        }
        #expect(times >= 6 && times <= 13 && most > 0.95, "\(times) \(most)"); s.hear("Signal_Thunderclap", 0); live(&s, 12, a); #expect(s.flash == 0)
    }
    @Test func thereIsARoof() {
        var s = rain(); let a = around(); #expect(s.spot("PlaceKind_Terraces") == nil); s.happen(at: .zero, way: nil, a); live(&s, 6, a); let q = s.spot("PlaceKind_Terraces")!; #expect(s.dry(V3(q.x, 0.5, q.z)) && !s.dry(a.at)); #expect(s.spot("PlaceKind_BigLeaf")!.x == q.x)
        live(&s, 1, around { $0.doing = "Action_BatheInRain" }); #expect(s.spot("PlaceKind_Terraces") == nil); live(&s, 1, around { $0.size = 4 }); #expect(s.spot("PlaceKind_Terraces") == nil && s.roof(for: 4) == nil); #expect(s.roof(for: 0.5)!.top.y < s.roof(for: 2)!.top.y)
        for n in ["PlaceKind_Terraces", "PlaceKind_Paddies", "PlaceKind_BigLeaf"] { let k = p.spots[n]!; #expect(Steps.at(k.x, k.z).n == 0, "\(n) is on another step") }; let d = p.spots["PlaceKind_DryMound"]!; #expect(p.land.y(d.x, d.z) > 0.03)
    }
    /// Leaves fill and tip over, again and again, and what runs off them makes rings.
    @Test func leavesTipOver() { var s = rain(), was = s.leaves[0].full, tips = 0; let a = around(); s.hear("Signal_WarmRain", 1); for _ in 0..<(40 * 60) { s.step(a); if s.leaves[0].full < was - 0.5 { tips += 1 }; was = s.leaves[0].full; #expect(s.leaves[0].nod.magnitude < 2) }; #expect(tips >= 3 && tips < 12, "\(tips)"); #expect(s.rings.list.allSatisfy { $0.w > 0 }) }
    /// Afraid: the leaves near by bow down round them, and the frogs are under water. Poorly: one frog comes and stays.
    @Test func itFeelsWithThem() {
        var s = rain(); let calm = around(), afraid = around { $0.fear = 1 }, poorly = around { $0.low = 1 }; live(&s, 5, calm); let was = s.leaves[2].nod; live(&s, 6, afraid); #expect(s.leaves[2].nod > was + 0.25 && s.frogs.allSatisfy { $0.down > 0.9 }); live(&s, 8, calm); #expect(s.frogs.allSatisfy { $0.down < 0.1 })
        live(&s, 15, poorly); func far(_ f: Rain.Frog) -> Double { ((f.x - 0.1) * (f.x - 0.1) + (f.z + 0.1) * (f.z + 0.1)).squareRoot() }; #expect(far(s.frogs[0]) < 1.35, "\(far(s.frogs[0]))"); live(&s, 60, calm); #expect(s.frogs.allSatisfy { ($0.x - $0.home.x).magnitude < 4 && ($0.z - $0.home.z).magnitude < 4 })
    }
    /// Rain lands on whoever stands in it, and not on whoever found a leaf.
    @Test func itLandsOnThem() {
        var s = rain(); let out = around(); s.hear("Signal_WarmRain", 1); live(&s, 6, out); #expect(told(s, out).0.lists[4].count == 7); let f = s.roof(for: 0.9)!.middle, under = around { $0.at = V3(f.x, 0.4, f.z); $0.back = V3(f.x, 0.6, f.z) }; live(&s, 2, under); #expect(told(s, under).0.lists[4].isEmpty)
    }
}
