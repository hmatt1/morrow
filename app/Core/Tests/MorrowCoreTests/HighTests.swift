// High meadow (Countries/High.swift), and the picture of its own that a country can have (`Chart`).
import Foundation
import Testing
@testable import MorrowCore

private let pond = Pond(wind: 0, clear: 0, glow: .zero, Rings(), Eye(), 0)

@Suite struct HighMeadow {
    private let p = made["high"]!, w = CountryNumbers.of("high").own!
    private func high() -> High { p.setting!.scenery as! High }
    private func here(_ f: (inout Around) -> Void = { _ in }) -> Around { around(p) { $0.hour = 0; $0.at = V3(0.1, 0.8, -0.7); $0.size = 1; $0.eye.look(from: V3(0.5, 1.9, 6.4), to: V3(0.1, 0.8, -0.7)); f(&$0) } }
    private func mesh(_ color: String) -> Mesh { let s = p.setting!; for q in s.pieces where q.way.color == color { if case .mesh(let i) = q.of { return s.meshes[i] } }; return Mesh() }

    @Test func shadersKnowTheSame() throws { #expect(try fields("HighTold", "Countries/High.metal") == fields(HighTold(pond: pond))); #expect(MemoryLayout<HighTold>.size == 38 * 16) }
    @Test func itsRockAndSeaAreTheSame() {
        same(form(mesh("high_rock")), w["near"]!, 1e-4); same([mesh("high_rock").vertices.reduce(0) { $0 + Double($1.r) }], w["rock"]!); let sea = mesh("high_sea"); same([sum(sea.vertices.flatMap { [$0.x, $0.y, $0.z] }), sum(sea.indices.map { Float($0) })], w["sea"]!)
        same([sum(p.setting!.chart!.levels[0].map { Float($0) })], w["heaps"]!, 1e-4); same([Double(p.clouds.count), sum(four(p.clouds.map(\.0))), sum(four(p.clouds.map(\.1)))], w["clouds"]!)
    }
    /// The ground ends at the edge, nothing of it is left out within, and its surface is the one it was cut from.
    @Test func theGroundIsCutAtItsEdge() {
        let m = mesh("high_ground"), whole = p.land.mesh(rings: 84, around: 150, far: 10.5, near: 0.2, power: 1.25, center: (0, -0.6)); #expect(m.vertices.allSatisfy { High.inside(Double($0.x), Double($0.z)) > -1e-4 })
        func flat(_ m: Mesh, _ count: (V3) -> Bool = { _ in true }) -> Double { stride(from: 0, to: m.indices.count, by: 3).reduce(0) { s, t in let v = (0..<3).map { m.vertices[Int(m.indices[t + $0])].p }; return count((v[0] + v[1] + v[2]) / 3) ? s + cross(V3(v[1].x - v[0].x, 0, v[1].z - v[0].z), V3(v[2].x - v[0].x, 0, v[2].z - v[0].z)).y / 2 : s } }
        let area = (0..<20000).reduce(0.0) { s, i in let e = High.edge(Double(i) / 20000 * 2 * .pi); return s + e * e / 2 * (2 * .pi / 20000) }; #expect(abs(flat(m) - area) < 0.01, "\(flat(m)) of \(area), and \(flat(whole)) before")
        #expect(m.indices.count / 3 < 32000, "\(m.indices.count / 3) triangles")
    }
    /// Called, the cloud takes everything, and then somebody very large stands in it. It doesn't stay.
    @Test func theCloudComesAndGoes() {
        var h = high(); let a = here(); live(&h, 2, a); #expect(h.mist == 0 && h.news == nil && told(h, p, a).0.outline == nil); h.happen(at: a.at, way: nil, a); live(&h, 9, a); #expect(h.mist > 0.97 && h.giant > 0.95 && h.news == "Action_GreetTheGiant" && h.sight!.z < -5)
        let (d, f) = told(h, p, a); #expect(d.hides == ["high_away"] && d.outline != nil && f.air_clouds.x < 10 && f.center.y < -100); live(&h, 16, a); #expect(h.mist < 0.05 && h.giant == 0 && h.news == nil && told(h, p, a).0.hides.isEmpty)
    }
    /// Who is afraid is hidden by it, and there is nobody else.
    @Test func itHides() { var h = high(); let a = here { $0.fear = 1 }; live(&h, 8, a); #expect(h.mist > 0.85 && h.giant == 0 && h.news == nil); h.happen(at: a.at, way: nil, a); live(&h, 6, a); #expect(h.giant == 0); live(&h, 14, here()); #expect(h.mist < 0.05) }
    /// The large one is whoever lives here, from their feet to their head, seen from where we are.
    @Test func itIsTheirOwnShadow() {
        var h = high(); let a = here { $0.heading = 1.2 }; h.happen(at: a.at, way: nil, a); live(&h, 9, a); let m = told(h, p, a).0.outline!.to_own; func at(_ v: V3) -> SIMD3<Float> { let q = m.a * Float(v.x) + m.b * Float(v.y) + m.c * Float(v.z) + m.d; return SIMD3(q.x, q.y, q.z) / q.w }
        let y = p.land.y(a.at.x, a.at.z), foot = at(V3(a.at.x, y, a.at.z)), top = at(V3(a.at.x, y + 1, a.at.z)), right = at(a.at + a.eye.right * 0.5), near = at(a.at + a.eye.back * 0.5)
        #expect(foot.y > -1 && foot.y < -0.9 && top.y > -0.3 && top.y < 1 && abs(foot.x) < 0.7 && right.x > foot.x); #expect(near.z < foot.z && foot.z > 0 && foot.z < 1)
    }
    @Test func nobodyFallsOff() { let world = World(p); for i in 0..<400 { let a = Double(i) * 0.7, r = Double(i % 23), q = world.free(cos(a) * r, sin(a) * r, 0.32); #expect(High.inside(q.x, q.z) > 0.5) }; for s in p.spots.values { #expect(High.inside(s.x, s.z) > 0.9) } }
    /// Numbers as graphics cards have them in half the room.
    @Test func halves() { for (x, h) in [(0, 0), (1, 0x3c00), (-2, 0xc000), (65504, 0x7bff), (0.1, 0x2e66), (5.96e-8, 1), (1e-9, 0), (1e9, 0x7c00), (0.33325195, 0x3555)] as [(Float, UInt16)] { #expect(Chart.half(x) == h, "\(x)") }; let c = Chart(4, (0..<64).map(Float.init)); #expect(c.levels.map(\.count) == [64, 16, 4] && c.levels[2][0] == Chart.half(30)) }
}
