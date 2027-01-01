// What makes a newborn somebody whom one wants to pick up, where the web version had it otherwise.
import Foundation
import Testing
@testable import MorrowBeasts

private let flat = Ground { _, _ in 0 }
private func one(_ id: String) -> Body { Body.samples.first { $0.id == id }! }
private func wearsShell(_ g: Grown) -> Bool { g.pieces.contains { $0.what == 1 && $0.kind == Marks.spots && $0.much == 0 } }
/// How steeply the lids of its eyes fall toward its nose for somebody who looks at its face a little from above, in degrees: above 0 is a scowl.
private func scowl(_ b: Beast, from above: Double = 0.26) -> Double {
    let h = b.rig.headM, z = V3(h.z.x, 0, h.z.z), f = length(z) > 0.01 ? normalize(z) : V3(0, 0, 1), right = cross(UP, f), up = UP * cos(above) - f * sin(above); var most = -90.0
    func v(_ a: F4) -> V3 { V3(Double(a.x), Double(a.y), Double(a.z)) }
    for e in b.seen.eyes {
        let out = dot(v(e.at) - b.head, right); if e.lid.x > 0.8 || e.lid.x < 0.25 || abs(out) < 0.1 * b.rig.P.headR || dot(normalize(v(e.z)), f) < 0.5 { continue } // open, so that nobody sees its lid, or shut; in the middle; or seen from its side
        let d = v(e.x) + v(e.y) * Double(e.lid.y), along = dot(d, right), rise = dot(d, up) * (out > 0 ? 1 : -1) * (along < 0 ? -1 : 1); most = max(most, atan2(rise, abs(along)) / RAD)
    }
    return most
}

@Suite struct Newborn {
    /// Nobody is a bottle: of whoever stands upright the head is more than half of what there is. On day 12 nothing is left of that.
    @Test(arguments: Body.samples.filter { $0.leaning < 0.45 }.map(\.id)) func mostlyHead(_ id: String) {
        let g = Grown(one(id), day: 0), y = g.solid.corners.map { Double($0.y) }, high = y.max()! - y.min()!; #expect(2 * g.plan.headR / high > (g.plan.long ? 0.42 : 0.54), "\(id): \(2 * g.plan.headR / high)")
        let old = Grown(one(id), day: 12).plan, now = Plan(one(id)); #expect(abs(old.L - now.L) < 1e-9 && abs(old.R - now.R) < 1e-9)
    }
    /// A cap of shell, but for those whose eyes are where it would sit.
    @Test(arguments: Body.samples.map(\.id)) func shell(_ id: String) { #expect(wearsShell(Grown(one(id), day: 0, detail: 0.5)) == !["lull", "choir", "inkcap"].contains(id)); #expect(!wearsShell(Grown(one(id), day: 1, detail: 0.5))) }
    /// Its food is held up to it, its head bows to that, and it doesn't scowl. Nor does anybody whose lids are half shut because it is tired or glad. Whoever bares its teeth may.
    @Test(arguments: Body.samples.map(\.id)) func nobodyScowls(_ id: String) {
        for day in [0, nil] as [Double?] {
            var b = Beast(Grown(one(id), day: day, detail: 0.5), flat), s: [Stuff] = []; if b.fierce || b.grown.plan.eyes.allSatisfy(\.stalk) { return }
            let S = b.rig.P.S, hand = V3(0, b.head.y * 0.8, b.reach + 0.3 * S), eye = V3(0, b.head.y + 1.5 * S, 5 * S), who = "\(id), \(day == nil ? "grown" : "newborn")"; var most = -90.0
            for (act, feel) in [("Action_Feed", [:]), ("Action_Cuddle", [:]), (nil, [.tiredness: 0.8]), (nil, [.delight: 1])] as [(String?, Feelings)] { for k in 0..<300 {
                let t = Double(k) / 60; var n = Now(.watch, feel: feel, see: eye); if let act { n.performance = Performance(act, itself: false, age: t, other: .init(at: V3(0, 0, 3 * S), head: eye, player: true), hand: hand) }; b.step(1 / 60, t, n, flat, &s)
                // While it tilts its head everything on that is tilted.
                if k > 60, abs(b.rig.headM.x.y) < 0.05 { most = max(most, scowl(b)) }
            } }
            print("at most \(who) scowls by \(most) degrees"); #expect(most < 11, "\(who): \(most)")
        }
    }
    /// Nothing but a mouth is before a newborn's face.
    @Test func itsFaceIsFree() {
        for id in ["forfex", "fathom"] { let g = Grown(one(id), day: 0).plan; for q in g.pool[g.parts] where q.region == .muzzle && q.drawn && q.opening < 0.12 { #expect(q.len < 0.25 * g.headR, "\(id): \(q.id) \(q.len / g.headR)") } }
        let t = Grown(one("tarry"), day: 0).plan; #expect(t.pool[t.parts].contains { $0.region == .muzzle && $0.drawn && $0.len > 0.3 * t.headR }, "its bill is its mouth")
    }
}
