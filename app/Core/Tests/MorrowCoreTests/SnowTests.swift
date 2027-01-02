// Snow country: what only it has. That its land, plants, colors and moments are those of the web version, CountriesTests.swift tests for every country.
import Foundation
import Testing
@testable import MorrowCore

@Suite struct SnowCountry {
    private let p = made["snow"]!
    private func snow() -> Snow { p.setting!.scenery as! Snow }
    private func around(_ f: (inout Around) -> Void = { _ in }) -> Around {
        var w = Wind(p.country.wind); w.step(1 / 60); var a = Around(wind: w, land: p.land); a.dt = 1 / 60; a.at = V3(0, p.land.y(0, -0.8) + 0.45, -0.8); a.size = 0.7; a.eye.look(from: V3(0, 1.6, 5), to: a.at); f(&a); return a
    }
    private func live(_ s: inout Snow, _ seconds: Double, _ a: Around) { var a = a; for i in 0..<Int(seconds * 60) { a.t = Double(i) / 60; s.step(a) } }

    @Test func shadersKnowTheSame() throws { #expect(try fields("SnowTold", "Countries/Snow.metal") == fields(SnowTold())); #expect(MemoryLayout<SnowTold>.size == 35 * 16) }
    /// Firs, bowed ones, stones and mountains, each corner of them, and which of these it belongs to.
    @Test func whatStandsThereIsTheSame() {
        let w = CountryNumbers.of("snow").own!, m = p.setting!.meshes
        for n in ["near", "far", "peaks"] {
            let v = w[n]!, one = m.filter { Double($0.vertices.count) == v[0] }; #expect(one.count == 1, "\(n)"); guard let o = one.first else { continue }
            same([sum(o.vertices.flatMap { [$0.x, $0.y, $0.z] }), sum(o.vertices.flatMap { [$0.nx, $0.ny, $0.nz] }), sum(o.vertices.flatMap { [$0.r, $0.g, $0.b] })], Array(v.dropFirst()), 1e-3)
        }
        var s = World(p); s.step(1 / 60, Cast()); same([sum(four(s.picture(0.46).setting!.lists[0]))], w["shadows"]!)
    }
    /// A foot leaves one print where it stands, and none while it moves. It stays until it snows, and then nobody has ever been here.
    @Test func itRemembersUntilItSnows() {
        var s = snow(); let x = 1.6, z = -1.2, y = p.land.y(x, z), still = around { $0.feet = [SIMD4(x, y + 0.1, z, 0.12)] }; #expect(s.sheet.deep(x, z) == 0); live(&s, 1, still); #expect(s.sheet.deep(x, z) > 0.9 && s.sheet.deep(x + 0.3, z) == 0)
        live(&s, 240, around()); #expect(s.sheet.deep(x, z) > 0.9, "it has gone by itself"); #expect(s.sheet.deep(-1.3, -3) > 0 || (0..<40).contains { s.sheet.deep(-1.5 + Double($0) * 0.01, -3) > 0.3 }, "nobody came along here")
        let day = around { $0.hour = 0 }; s.happen(at: .zero, way: nil, day); live(&s, 12, day); #expect(s.sheet.deep(x, z) == 0 && s.sheet.filled == 0); #expect((0..<100).allSatisfy { s.sheet.deep(Double($0 % 10) - 5, Double($0 / 10) * -1.2) == 0 })
        var run = snow(); for i in 0..<60 { var a = around { $0.feet = [SIMD4(2 + Double(i) * 0.02, 0, -1, 0.12)] }; a.feet[0].y = p.land.y(a.feet[0].x, -1) + 0.1; run.step(a) }; #expect((0..<100).allSatisfy { run.sheet.deep(2.2 + Double($0) * 0.01, -1) == 0 }, "a foot that moves leaves nothing")
    }
    /// What is handed over is small, each size of it is where it belongs, and nothing is handed over twice.
    @Test func handsOverWhatIsNew() {
        var s = Sheet(x: 1, z: -1.5, wide: 30); let all = s.taken(); #expect(all.map(\.width) == [2048, 1024, 512, 256, 128, 64] && all.allSatisfy { $0.bytes.allSatisfy { $0 == 0 } }); #expect(s.taken().isEmpty)
        s.put(1, -1.5, 0.4, .paw, 0.1, 0.13); let l = s.taken(); #expect(l.count == 6 && l[0].width < 24 && l[5].width <= 2); for q in l { #expect(q.bytes.count == q.width * q.height && q.x <= (1024 >> q.level) && q.x + q.width >= (1024 >> q.level)) }
        #expect(l[0].bytes.contains(255)); s.fill(0.5); #expect(s.taken().isEmpty && s.deep(1, -1.52) > 0.3); s.fill(0.6); #expect(s.taken()[0].bytes.allSatisfy { $0 == 0 })
    }
    /// One sees them breathe, and when they are afraid, one doesn't.
    @Test func itHoldsItsBreath() {
        var s = snow(), w = World(p); w.step(1 / 60, Cast()); func breath(_ s: Snow, _ a: Around) -> Int { var d = Setting.Drawn(), f = Frame(); s.tell(a, p.country, &d, &f); return d.lists[1].count / 2 }
        let calm = around { $0.hour = 0 }, afraid = around { $0.fear = 1 }; var seen = 0; for _ in 0..<20 { live(&s, 0.5, calm); if breath(s, calm) > 0 { seen += 1 } }; #expect(seen > 10); live(&s, 4, afraid); #expect(breath(s, afraid) == 0); live(&s, 10, afraid); #expect(breath(s, afraid) == 0); live(&s, 2, calm); #expect(breath(s, calm) > 0)
    }
    /// The word: at night the lights take on a color, and nothing falls; by day it snows, and lies on whoever is there until it goes again.
    @Test func theSkyAnswers() {
        var n = snow(), d = snow(); let night = around { $0.hour = 1 }, day = around { $0.hour = 0 }; live(&n, 1, night); #expect(n.heard == 0); n.happen(at: .zero, way: nil, night); live(&n, 4, night); #expect(n.heard > 0.8 && n.far == 1 && n.falls == 0 && n.sight != nil); live(&n, 14, night); #expect(n.heard == 0 && n.sight == nil)
        d.happen(at: .zero, way: nil, day); live(&d, 7, day); #expect(d.falls > 0.9 && d.heard == 0 && d.white > 0.4); live(&d, 50, day); #expect(d.falls == 0 && d.white == 0)
    }
    /// The water of the ice hole is before whoever drinks there, and nobody stands in it.
    /// Life says that it snows: for hours, and less than when it is called. And on some nights that the sky moves, which then answers again and again.
    @Test func itHearsLife() {
        let night = around { $0.hour = 1 }, day = around { $0.hour = 0 }; var s = snow(); live(&s, 1, day); s.hear("Signal_Tide", 1); live(&s, 2, day); #expect(s.falls == 0)
        s.hear("Signal_Rain", 0.5); live(&s, 60, day); #expect(s.falls > 0.5 && s.falls < 0.65 && s.white > 0.35 && s.white < 0.6, "\(s.falls) \(s.white)"); s.happen(at: .zero, way: nil, day); live(&s, 6, day); #expect(s.falls > 0.9); live(&s, 20, day); #expect(s.falls < 0.65); s.hear("Signal_Rain", 0); live(&s, 40, day); #expect(s.falls == 0 && s.white == 0)
        var there = snow(); there.hear("Signal_Rain", 1); #expect(there.falls == 1); live(&there, 5, day); #expect(there.falls > 0.95)
        var n = snow(), times = 0, was = false; live(&n, 1, night); n.hear("Signal_SkyLights", 0.9); live(&n, 4, night); #expect(n.heard > 0.8 && n.news == "Happening_SkyLights"); for _ in 0..<180 { live(&n, 1, night); let now = n.news != nil; if now, !was { times += 1 }; was = now }; #expect(times >= 3 && times <= 7, "\(times)")
        n.hear("Signal_SkyLights", 0); live(&n, 60, night); #expect(n.heard == 0 && n.news == nil); var d = snow(); d.hear("Signal_SkyLights", 0.9); live(&d, 30, day); #expect(d.heard == 0)
    }
    @Test func thereIsWaterAllWinter() { let q = p.spots["PlaceKind_IceHole"]!, h = Place.iceHole, x = q.x + sin(q.face!) * 0.62, z = q.z + cos(q.face!) * 0.62; #expect(((x - h.x) * (x - h.x) + (z - h.z) * (z - h.z)).squareRoot() < 0.45 && ((q.x - h.x) * (q.x - h.x) + (q.z - h.z) * (q.z - h.z)).squareRoot() > 0.8) }
}
