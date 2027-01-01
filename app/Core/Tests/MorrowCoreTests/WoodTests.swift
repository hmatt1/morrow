// Giant wood: what only it has. That its land, plants, colors and moments are those of the web version, CountriesTests.swift tests for every country.
import Foundation
import Testing
@testable import MorrowCore

@Suite struct GiantWood {
    private let p = made["wood"]!
    private func wood() -> Wood { p.setting!.scenery as! Wood }
    /// Somebody in the glade, and we look at them from the south.
    private func around(_ f: (inout Around) -> Void = { _ in }) -> Around {
        var w = Wind(p.country.wind); w.step(1 / 60); var a = Around(wind: w, land: p.land); a.dt = 1 / 60; a.at = V3(0, p.land.y(0, -0.8) + 0.4, -0.8); a.size = 0.7; a.eye.look(from: V3(0, 1.4, 5), to: a.at); f(&a); return a
    }
    private func live(_ w: inout Wood, _ seconds: Double, _ a: Around) { var a = a; for i in 0..<Int(seconds * 60) { a.t = Double(i) / 60; w.step(a) } }

    @Test func shadersKnowTheSame() throws { #expect(try fields("WoodTold", "Countries/Wood.metal") == fields(WoodTold())); #expect(MemoryLayout<WoodTold>.size == 24 * 16) }
    @Test func itsBarkIsTheSame() {
        let w = CountryNumbers.of("wood").own!, m = p.setting!.meshes
        for (name, way) in [("trunks", "bark"), ("roots", "root_bark")] {
            guard case .mesh(let i) = p.setting!.pieces.first(where: { $0.way.color == way })!.of else { Issue.record("no mesh"); continue }
            let v = m[i].vertices; same([sum(v.flatMap { [$0.x, $0.y, $0.z] }), sum(v.flatMap { [$0.nx, $0.ny, $0.nz] })], Array(w[name]![0..<2]), 1e-3); same([sum(v.flatMap { [$0.r, $0.g] })], [w[name]![2]])
            #expect(v.allSatisfy { Int($0.r / 64) == Int($0.b) }, "a trunk that takes another one's number")
        }
        var s = World(p); s.step(1 / 60, Cast()); let d = s.picture(0.46).setting!.lists[1]; same([sum(four(stride(from: 0, to: d.count, by: 3).map { d[$0] }))], w["dust"]!)
        #expect(d.count / 3 == Wood.dust * 4); let pool = p.setting!.meshes.first { $0.vertices.count == 66 }!; same([Double(pool.vertices[0].y)], w["level"]!)
    }
    /// The word sends the light a few steps off, and the glade goes along. It stays in the wood, and never lies where nobody can.
    @Test func theLightGoesWhereItIsSent() {
        var w = wood(); let a = around(); live(&w, 2, a); let was = w.shafts[0]; #expect(abs(was.x) < 0.3 && abs(was.z + 0.8) < 0.3)
        for i in 0..<60 {
            let from = w.goal; w.happen(at: a.at, way: i % 3 == 0 ? 1 : nil, a); let g = w.goal, s = w.spot("PlaceKind_Glade")!; #expect(s.x == g.x && s.z == g.z && w.spot("PlaceKind_Rill") == nil)
            if i == 0 { #expect(g.x - from.x > 1, "\(g)") }
            #expect(abs(g.x) < 5.5 && g.z > -7.5 && g.z < 6); #expect(p.blocks.allSatisfy { b in ((g.x - b.x) * (g.x - b.x) + (g.z - b.y) * (g.z - b.y)).squareRoot() > b.z }, "\(g)")
        }
        live(&w, 4, a); #expect(abs(w.shafts[0].x - w.goal.x) < 0.2 && abs(w.shafts[0].z - w.goal.z) < 0.2)
    }
    /// Afraid: the light steps back behind them, as seen from us, and comes again.
    @Test func itStepsBackFromFear() {
        var w = wood(); let a = around { $0.fear = 1 }; live(&w, 5, a); let s = w.shafts[0]; #expect(s.z < a.at.z - s.r - 0.1, "\(s)"); live(&w, 6, around()); #expect(abs(w.shafts[0].z + 0.8) < 0.3)
    }
    /// A trunk between us and whoever we look at opens, the others don't, and it shuts again.
    @Test func nothingHidesThem() {
        var w = wood(); live(&w, 2, around()); #expect(w.gone.allSatisfy { $0 == 0 }); let behind = around { $0.eye.look(from: V3(-7.5, 1.6, -11), to: $0.at) }
        live(&w, 2, behind); #expect(w.gone[0] == 1 && w.gone.filter { $0 > 0 }.count < 4, "\(w.gone)"); live(&w, 2, around()); #expect(w.gone.allSatisfy { $0 == 0 })
    }
    @Test func whoDrinksMakesRings() {
        var w = wood(); let s = p.spots["PlaceKind_Rill"]!; live(&w, 3, around()); #expect(w.rings.list.allSatisfy { $0.w == 0 })
        live(&w, 3, around { $0.at = V3(s.x, 0.4, s.z); $0.heading = s.face!; $0.doing = "Action_Paddle" }); #expect(w.rings.list.filter { $0.w > 0 }.count >= 5)
    }
}
