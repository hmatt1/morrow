// Red canyon (Countries/Canyon.swift).
import Foundation
import Testing
@testable import MorrowCore
import MorrowStandIn

private let pond = Pond(wind: 0, clear: 0, glow: .zero, Rings(), Eye(), 0)

// Red canyon.

@Suite struct RedCanyon {
    private let p = made["canyon"]!, w = CountryNumbers.of("canyon").own!
    private func canyon() -> Canyon { p.setting!.scenery as! Canyon }
    private func here(_ f: (inout Around) -> Void = { _ in }) -> Around { around(p) { $0.at = V3(-0.2, 0.5, -0.3); $0.size = 0.7; $0.eye.look(from: V3(0.2, 1.8, 6.5), to: V3(-0.2, 0.6, -0.3)); f(&$0) } }

    @Test func shadersKnowTheSame() throws { #expect(try fields("CanyonTold", "Countries/Canyon.metal") == fields(CanyonTold(pond: pond))); #expect(MemoryLayout<CanyonTold>.size == 30 * 16) }
    @Test func itsStoneIsTheSame() {
        let s = p.setting!; func of(_ i: Int) -> Mesh { guard case .mesh(let n) = s.pieces[i].of else { return Mesh() }; return s.meshes[n] }; func marks(_ m: Mesh) -> [Double] { [m.vertices.reduce(0) { $0 + Double($1.r) }, m.vertices.reduce(0) { $0 + Double($1.g) }] }
        for (i, n) in ["near", "far", "ledge", "sand", "plain"].enumerated() { same(form(of(i)), w[n]!, 1e-4) }; same(marks(of(0)) + marks(of(1)), w["marks"]!)
    }
    /// Nobody falls off, and nobody walks into the wall.
    @Test func nobodyFallsOff() {
        let world = World(p); for i in 0..<400 { let a = Double(i) * 0.7, r = Double(i % 23), q = world.free(-0.2 + cos(a) * r, 4 + sin(a) * r, 0.32); #expect(Canyon.across(Canyon.edge, q.z) - q.x > 0.3 && q.x - Canyon.across(Canyon.left, q.z) > 0.3 && q.z < 27, "\(q)") }
    }
    /// Called, a voice goes out twice, the other one answers as late as an echo is, and then a third one comes up the canyon.
    @Test func itAnswers() {
        var c = canyon(); let a = here(); live(&c, 2, a); #expect(c.voices.allSatisfy { $0.much == 0 } && c.news == nil); c.happen(at: a.at, way: nil, a); live(&c, 0.7, a); #expect(c.voices.filter { $0.much > 0 }.count == 1); live(&c, 0.8, a); #expect(c.voices.filter { $0.much > 0 }.count == 2)
        live(&c, 2, a); let far = c.voices.filter { $0.much > 0 }; #expect(far.count >= 3 && far.contains { $0.at.z < -5 }); #expect(far.contains { $0.far > 20 }); live(&c, 4.6, a); #expect(c.news == nil && c.voices.contains { $0.much > 1.1 }); live(&c, 2.6, a); #expect(c.news == "Happening_ThirdVoice" && c.sight != nil)
        live(&c, 20, a); #expect(c.voices.allSatisfy { $0.much == 0 } && c.news == nil)
    }
    /// Afraid, one says nothing. The other one stands up and calls, again and again.
    @Test func theOtherOneCalls() {
        var c = canyon(); let a = here { $0.fear = 1 }; live(&c, 12, a); #expect(c.echo!.calls == 2 && c.voices.contains { $0.much > 0 && $0.at.z < -5 }); let n = c.echo!.calls; live(&c, 1, here()); c.happen(at: a.at, way: nil, a); live(&c, 0.1, a); #expect(c.echo!.calls == n + 1)
        #expect(c.voices.allSatisfy { $0.much == 0 || $0.at.z < -5 })
    }
    /// The tower is in the picture, on the right of the middle, and its top about as high as the eye. Who stands there does what is done here, but later.
    @Test func theEchoIsLate() {
        let now: Second = 1_800_000_000, life = StandIn(now: now); var s = Encounter(World(p, hour: 0), life.seen); s.grow(by: life); for _ in 0..<60 { s.step(1 / 60) }
        let e = s.echo!, q = s.world.follow.seen(e.figure.at); #expect(q.far > 18 && q.far < 34 && q.x > 0.5 && q.x < 0.9 && q.y > 0.1 && q.y < 0.6, "\(q)"); let d = s.picture(0.46).setting!; #expect(d.other!.statue2.w > 0.5 && e.figure.at.z < -3 && s.parts.contains { if case .stone(let o, _) = $0 { o === s.figure!.outer } else { false } } && s.world.place.setting!.far == 42)
        // Somebody begins to tumble. The other one does something, too, but only as late as an echo is.
        var l = s.seen; l.beings[0].activity = Activity(id: 9, action: "Action_Tumble", doer: 1, began: now, ends: now + 99); s.tell(l); let from = (s.figure!.head.y, s.echo!.figure.head.y); var first: (Int?, Int?)
        for i in 0..<900 { s.step(1 / 60); if first.0 == nil, abs(s.figure!.head.y - from.0) > 0.15 { first.0 = i }; if first.1 == nil, abs(s.echo!.figure.head.y - from.1) > 0.15 { first.1 = i } }
        let late = Double((first.1 ?? 0) - (first.0 ?? 999)) / 60; #expect(late > 1 && late < 5, "\(late)"); #expect(abs(s.echo!.figure.at.y - e.figure.at.y) < 1e-6)
        l.beings[0].activity = nil; l.beings[0].death = .init(at: now, illness: nil); s.tell(l); s.step(1 / 60); #expect(s.echo == nil)
    }
}
