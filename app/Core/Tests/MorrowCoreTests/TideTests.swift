// Tidelands: what only they have. That their land, rocks, colors and moments are those of the web version, CountriesTests.swift tests for every country.
import Foundation
import Testing
@testable import MorrowCore

@Suite struct Tidelands {
    private let p = made["tide"]!
    private func tide() -> Tide { p.setting!.scenery as! Tide }
    private func around(_ f: (inout Around) -> Void = { _ in }) -> Around {
        var w = Wind(p.country.wind); w.step(1 / 60); var a = Around(wind: w, land: p.land); a.dt = 1 / 60; a.at = V3(0, 0.4, 0); a.size = 0.7; a.eye.look(from: V3(0, 1.4, 6), to: a.at); f(&a); return a
    }
    private func live(_ s: inout Tide, _ seconds: Double, _ a: Around) { var a = a; for i in 0..<Int(seconds * 60) { a.t = Double(i) / 60; s.step(a) } }
    private func up(_ s: Tide) -> Int { s.crabs.filter { $0.up > 0.8 }.count }

    @Test func shadersKnowTheSame() throws { #expect(try fields("TideTold", "Countries/Tide.metal") == fields(TideTold())); #expect(MemoryLayout<TideTold>.size == 38 * 16) }
    @Test func whatLivesThereIsTheSame() {
        let w = CountryNumbers.of("tide").own!; func three(_ m: Mesh) -> [Double] { [sum(m.vertices.flatMap { [$0.x, $0.y, $0.z] }), sum(m.vertices.flatMap { [$0.nx, $0.ny, $0.nz] })] }
        var s = World(p); s.step(1 / 60, Cast()); let kelp = s.picture(0.46).setting!.lists[0], n = kelp.count / 2; same([sum(four((0..<n).map { kelp[$0 * 2] })), sum(four((0..<n).map { kelp[$0 * 2 + 1] }))], w["kelp"]!)
        same(three(.crab) + [sum(Mesh.crab.vertices.flatMap { [$0.r, $0.g] })], w["crab"]!, 1e-4); same(three(.seastar), w["star"]!, 1e-4); same([three(.flatfish)[0]], [w["fish"]![0]])
    }
    /// The word calls one wave: it comes up over the sand, and runs back by itself, and the moon goes with it. Without the word the sea stays where it is.
    @Test func oneWaveComesAndGoes() {
        var s = tide(); let a = around(); live(&s, 60, a); #expect(s.level == Tide.out && !s.comes); s.happen(at: a.at, way: nil, a); var was = s.level
        for _ in 0..<15 { live(&s, 1, a); #expect(s.level > was); was = s.level }; live(&s, 1, a); #expect(abs(s.level - Tide.full) < 1e-9 && !s.comes); live(&s, 20, a); #expect(s.level < Tide.full - 0.05); live(&s, 20, a); #expect(abs(s.level - Tide.out) < 1e-9); live(&s, 90, a); #expect(s.level == Tide.out)
        // Asked again on its way out, it turns, and nothing jumps.
        s.happen(at: a.at, way: nil, a); live(&s, 32, a); let now = s.level; s.happen(at: a.at, way: nil, a); live(&s, 1, a); #expect(s.level > now && s.level < now + 0.1)
    }
    /// The sea stands where life says, goes there slowly once somebody is there, and a wave comes from there and goes back to it.
    @Test func itListensToLife() {
        var s = tide(); let a = around(); s.hear("Signal_Tide", 0.5); #expect(abs(s.level - (Tide.out + Tide.full) / 2) < 1e-9); s.hear("Signal_WarmRain", 1); s.hear("Signal_Tide", 0.6); live(&s, 1, a); #expect(s.level < s.low && s.comes); live(&s, 30, a); #expect(abs(s.level - s.low) < 1e-6 && !s.comes)
        let low = s.low; s.happen(at: a.at, way: nil, a); live(&s, 16, a); #expect(abs(s.level - Tide.full) < 1e-6); live(&s, 40, a); #expect(abs(s.level - low) < 1e-6)
    }
    /// While the sea is over the flats, they are the one dry rock. The arch is dry at any tide.
    @Test func thereIsADryPlace() {
        var s = tide(); let a = around(); #expect(s.spot("PlaceKind_TidalFlats") == nil); s.happen(at: a.at, way: nil, a); live(&s, 16, a)
        for n in ["PlaceKind_TidalFlats", "PlaceKind_TidePools"] { let q = s.spot(n)!; for i in 0..<8 { let g = Double(i) * 0.785; #expect(p.land.y(q.x + cos(g) * q.r, q.z + sin(g) * q.r) > Tide.full + 0.1, "\(n)") } }
        for n in ["PlaceKind_DryRock", "PlaceKind_SeaArch"] { let q = p.spots[n]!; #expect(s.spot(n) == nil && p.land.y(q.x, q.z) > Tide.full + 0.1, "\(n)") }
        live(&s, 40, a); #expect(s.spot("PlaceKind_TidalFlats") == nil); let d = p.spots["PlaceKind_TidePools"]!; #expect(s.surface(d.x + sin(d.face!) * 0.55, d.z + cos(d.face!) * 0.55) > p.land.y(d.x + sin(d.face!) * 0.55, d.z + cos(d.face!) * 0.55), "whoever drinks there has no water before them")
    }
    /// The sea takes the tracks with it, and only where it has been.
    @Test func itTakesTheTracks() {
        var t = Tracks(size: p.land.size, heal: 40), s = tide(); let a = around(); #expect(s.washes(p.land) == nil); s.happen(at: a.at, way: nil, a); live(&s, 16, a); let w = s.washes(p.land)!, dry = p.spots["PlaceKind_DryRock"]!
        func at(_ x: Double, _ z: Double) -> UInt8 { let n = Double(Tracks.n); return t.bytes[(Int((z / t.size + 0.5) * n) * Tracks.n + Int((x / t.size + 0.5) * n)) * 2] }
        t.press(0, 0, 0.5); t.press(dry.x, dry.z, 0.5); t.step(1 / 60); #expect(at(0, 0) > 100 && at(dry.x, dry.z) > 100); for _ in 0..<60 { t.fade(1 / 60, w); t.step(1 / 60) }; #expect(at(0, 0) < 5 && at(dry.x, dry.z) > 100)
    }
    /// Crabs are out while the sand is bare, never near anybody, and all gone at once when somebody is afraid, or when the sea is in.
    @Test func crabsComeAndGo() {
        var s = tide(); let a = around(); live(&s, 8, a); let out = up(s); #expect(out >= 4, "\(out)"); #expect(s.crabs.allSatisfy { c in c.up < 0.5 || (c.x * c.x + c.z * c.z).squareRoot() > 0.9 })
        live(&s, 2, around { $0.fear = 1 }); #expect(up(s) == 0); live(&s, 12, a); #expect(up(s) >= 4); s.happen(at: a.at, way: nil, a); live(&s, 18, a); #expect(up(s) == 0)
        for c in s.crabs { #expect((c.x - c.home.x).magnitude < 3 && (c.z - c.home.z).magnitude < 3) }
    }
    /// Fish keep to where it is deep enough, and away from whoever stands there.
    @Test func fishPartRoundThem() {
        var s = tide(); let a = around(); s.happen(at: a.at, way: nil, a); var near = 0, n = 0; live(&s, 14, a); for _ in 0..<80 { live(&s, 0.25, around()); s.happen(at: a.at, way: nil, a); for f in s.fish { n += 1; if (f.x * f.x + f.z * f.z).squareRoot() < 0.8 { near += 1 } } }; #expect(Double(near) < Double(n) * 0.03, "\(near) of \(n)")
    }
}
