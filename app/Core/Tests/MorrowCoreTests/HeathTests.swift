// Ember heath (Countries/Heath.swift), and what tests of several countries ask.
import Foundation
import Testing
@testable import MorrowCore

/// What a mesh is, however it is cut into triangles: `form` in countries.mjs.
func form(_ m: Mesh) -> [Double] {
    var area = 0.0, at = V3.zero, way = V3.zero
    for t in stride(from: 0, to: m.indices.count, by: 3) {
        let v = (0..<3).map { m.vertices[Int(m.indices[t + $0])] }, a = length(cross(v[1].p - v[0].p, v[2].p - v[0].p)) / 2; area += a; at += (v[0].p + v[1].p + v[2].p) * (a / 3); way += (v[0].n + v[1].n + v[2].n) * (a / 3)
    }
    return [area, at.x / area, at.y / area, at.z / area, way.x / area, way.y / area, way.z / area]
}
/// Somebody in a country, as its `Scenery` hears of them.
func around(_ p: Place, _ f: (inout Around) -> Void) -> Around { var w = Wind(p.country.wind); w.step(1 / 60); var a = Around(wind: w, land: p.land); a.dt = 1 / 60; a.hour = 1; f(&a); return a }
func live<S: Scenery>(_ m: inout S, _ seconds: Double, _ a: Around) { var a = a; for i in 0..<Int(seconds * 60) { a.t = Double(i) / 60; m.step(a) } }
/// What its shaders are told, and its small lights.
func told(_ s: any Scenery, _ p: Place, _ a: Around) -> (Setting.Drawn, Frame) { var d = Setting.Drawn(), f = Frame(); s.tell(a, p.country, &d, &f); return (d, f) }

// Ember heath.

@Suite struct EmberHeath {
    private let p = made["heath"]!, w = CountryNumbers.of("heath").own!
    private func heath() -> Heath { p.setting!.scenery as! Heath }
    private func here(_ f: (inout Around) -> Void = { _ in }) -> Around { around(p) { $0.at = V3(0, 0.3, -0.9); $0.eye.look(from: V3(0.4, 1.4, 6), to: V3(0, 0.4, -0.9)); f(&$0) } }

    @Test func shadersKnowTheSame() throws { #expect(try fields("HeathTold", "Countries/Heath.metal") == fields(HeathTold())); #expect(MemoryLayout<HeathTold>.size == 19 * 16) }
    @Test func itsCrustIsTheSame() {
        let c = p.crust!, places = CountryNumbers.of("heath").places; same(places.flatMap { p -> [Double] in let q = c.at(p[0], p[1]); return [q.d, q.id] }, w["crust"]!, 1e-8); same(c.near(0.3, -0.9).prefix(4).flatMap { [$0.x, $0.y, $0.z] }, w["near"]!, 1e-8)
        let m = c.map(); same([sum((0..<(m.count / 2)).flatMap { [Float(m[$0 * 2]), Float(m[$0 * 2 + 1]), 0, 255] }), sum(c.points())], w["map"]!)
    }
    @Test func whatStandsThereIsTheSame() {
        let s = p.setting!; func of(_ corner: String, _ color: String) -> [Double] { let q = s.pieces.first { $0.way.corner == corner && $0.way.color == color }!; guard case .mesh(let i) = q.of else { return [] }; return form(s.meshes[i]) }
        same(of("heath_slab_corner", "heath_slab"), w["slabs"]!, 1e-4); same(of("thing_corner", "heath_mountain"), w["mountain"]!, 1e-4); same(of("thing_corner", "heath_stone"), w["bowl"]!, 1e-4); same(of("thing_corner", "heath_bowl"), w["water"]!, 1e-4)
        same([Double(p.clouds.count), sum(four(p.clouds.map(\.0))), sum(four(p.clouds.map(\.1)))], w["clouds"]!)
        // In place of how hard a vent blows the web version has its number.
        let l = told(heath(), p, here()).0.lists[0], at = stride(from: 0, to: l.count, by: 2).map { l[$0] }, how = stride(from: 1, to: l.count, by: 2).map { F4(l[$0].x, l[$0].y, Float($0 / 26), l[$0].w) }; same([Double(at.count), sum(four(at)), sum(four(how))], w["puffs"]!)
    }
    /// A wave goes out, and when it has come to a stone that one gets warm, and the one before cools down. Whoever wants to lie on the warm one goes there.
    @Test func aStoneGetsWarm() {
        var h = heath(); let a = here(); live(&h, 3, a); #expect(h.hot == 0 && h.spot("PlaceKind_WarmStones")!.x == -1.3); h.happen(at: a.at, way: nil, a); let to = h.due!.to, far = h.due!.left; #expect(to != 0 && far > 0.25 && far < 2.5); #expect(h.waves.contains { $0.z == 0 && $0.w > 1 })
        live(&h, far + 0.1, a); #expect(h.hot == to && h.spot("PlaceKind_Den")!.x == Heath.stones[to].x); live(&h, 12, a); #expect(h.warm[to] > 0.95 && h.warm[0] < 0.05 && h.looks[to] > 0.75); #expect(told(h, p, a).1.lamp.0.w > 1)
        // A finger says which.
        let s = Heath.stones[3]; #expect(h.under({ _ in 99 }, Spot(s.x + 0.2, s.y)) == 3 && h.under({ _ in 99 }, Spot(0, -0.9)) == nil && h.under({ _ in 99 }, nil) == nil); let called = h.touch(3, a); live(&h, 3, a); #expect(called && h.hot == 3)
    }
    /// The steam rises higher where a wave goes through.
    @Test func ventsAnswer() { var h = heath(); let a = here(); live(&h, 4, a); let was = h.force; h.happen(at: a.at, way: nil, a); var most = 0.0; for _ in 0..<40 { live(&h, 0.1, a); most = max(most, h.force[0]) }; #expect(most > was[0] + 0.25, "\(was[0]), then \(most)") }
    /// Afraid: everything goes dark but the cracks close by.
    @Test func theGroundKeepsWatch() {
        var h = heath(); let a = here { $0.fear = 1; $0.at = V3(1, 0.3, 1.2) }; live(&h, 3, a); let (d, f) = told(h, p, a); #expect(h.looks.allSatisfy { $0 < 0.02 || abs($0) < 0.02 } && h.calm.w == 1); #expect(f.lamp.0.w < 0.01 && f.lamp.1.w > 0.9); #expect(d.told.count == 19)
    }
    /// A slab between us and somebody goes away, and comes back.
    @Test func slabsMakeWay() {
        var h = heath(); let s = Heath.slabs[10], behind = here { $0.at = V3(s.x - 0.4, 0.3, s.z - 2.5); $0.eye.look(from: V3(s.x + 1.4, 1.4, s.z + 4), to: V3(s.x - 0.4, 0.3, s.z - 2.5)) }
        live(&h, 1, behind); #expect(h.gone[10] == 1 && h.gone[0] == 0); live(&h, 1, here()); #expect(h.gone.allSatisfy { $0 == 0 })
    }
    /// Somebody who drinks there reaches the water, and it shows.
    @Test func oneCanDrink() {
        var h = heath(); let q = p.spots["PlaceKind_SteamPool"]!, a = here { $0.doing = "Action_Paddle"; $0.at = V3(q.x, 0.3, q.z); $0.heading = q.face!; $0.nose = StandInBody.pip.front }; live(&h, 0.5, here()); #expect(h.sip.z > 9); live(&h, 0.5, a); let d = length(V3(h.sip.x - Heath.bowl.x, 0, h.sip.y - Heath.bowl.z)); #expect(h.sip.z < 0.5 && d < 0.3)
    }
}
