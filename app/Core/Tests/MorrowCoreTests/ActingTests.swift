// What somebody does in the game is acted out by app/Beasts, with things that lie in the land.
import Foundation
import MorrowBeasts
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct Acting {
    private let now: Second = 1_800_000_000
    private func scene(_ country: String = "wind", _ who: String = "known") -> (StandIn, Encounter) {
        let l = StandIn(now: now, as: who); var s = Encounter(World(Place.make(country)), l.seen); s.grow(by: l); for _ in 0..<30 { s.step(1 / 30) }; return (l, s)
    }
    /// Where its blanket is in the picture that is drawn: the middle of all its corners.
    private func blanket(_ s: Encounter) -> V3? { var s = s; let p = s.picture(0.46), c = p.cloth; return p.items.contains { $0.surface == .cloth && $0.mesh != nil } && !c.isEmpty ? c.reduce(V3.zero) { $0 + $1.p } / Double(c.count) : nil }

    /// It goes to where its blanket is, and brings it here, in every country, and never into the water.
    @Test(arguments: ["wind", "marsh", "tide", "snow"]) func itBringsItsBlanket(_ country: String) throws {
        var (l, s) = scene(country); var seen = l.seen; seen.beings[0].activity = Activity(id: 9, action: "Action_BringForComfort", doer: 1, thing: 3, began: now, ends: now + 99); seen.beings[0].place = "PlaceKind_Clearing"; s.tell(seen); l = StandIn(now: now)
        s.step(1 / 30); let first = try #require(blanket(s)); var carried = false; for _ in 0..<(40 * 30) { s.step(1 / 30); let b = blanket(s)!, f = s.figure!; if b.y - s.world.place.land.y(b.x, b.z) > 0.12, length(b - f.head) < 1 { carried = true } }
        let last = try #require(blanket(s)), f = s.figure!; #expect(carried, "it never had it in its mouth"); #expect(length(last - first) > 0.5, "it is still where it was"); #expect(length(last - f.at) < 2); if let w = s.world.place.water ?? s.world.place.setting?.mirror { #expect(s.world.place.land.y(last.x, last.z) > w - 0.15, "in the water, and not only with its edge") }
    }
    /// It is wrapped up in its own blanket, and not in a second one.
    @Test func thereIsOneBlanket() throws {
        var (l, s) = scene(); for r in s.act(.give(.blanket), now: now) { l.ask(r) }; for i in 1...8 { l.live(until: now + Second(i)); s.tell(l.seen); for _ in 0..<30 { s.step(1 / 30) } }
        let b = try #require(blanket(s)), f = s.figure!; #expect(s.who?.activity?.action == "Action_WrapUp" && hypot(b.x - f.at.x, b.z - f.at.z) < 0.5 && b.y > f.at.y + 0.1, "\(b - f.at)")
    }
    /// What is given is held out before its face, lower than its head, and it eats from there. It gets less, and then it is gone.
    @Test(arguments: ["known", "hatched"]) func itEatsFromTheHand(_ who: String) throws {
        var (l, s) = scene("wind", who); for r in s.act(.give(.fruit), now: now) { l.ask(r) }; var sizes: [Float] = []; let high = s.figure!.head.y
        for i in 1...12 { l.live(until: now + Second(i)); s.tell(l.seen); for _ in 0..<30 { s.step(1 / 30) }; var q = s; let p = q.picture(0.46); if let k = p.items.first(where: { $0.surface == .prop }) { let a = [p.frame.prop.0, p.frame.prop.1, p.frame.prop.2][k.slot]; sizes.append(a.w); #expect(Double(a.y) < high && Double(a.y) > s.figure!.at.y + 0.3 * s.figure!.headHigh) } }
        #expect(sizes.count >= 5 && sizes.last! < sizes.first! * 0.9, "\(sizes)")
    }
}
