// What somebody does by itself about a thing that a finger has: before any life has said a word, and never for long.
import Foundation
import Testing
@testable import MorrowBeasts

private let flat = Ground { _, _ in 0 }

@Suite struct ThingsInAHand {
    private struct Scene {
        var b: Beast, s: [Stuff], t = 0.0, temper = Temper(bold: 0.6, lively: 0.9, trusting: 0.9), hungry: Double? = nil, wrapped: Bool? = nil
        init(_ id: String, _ s: [Stuff], day: Double? = nil) { b = Beast(Grown(Body.samples.first { $0.id == id }!, day: day, detail: 0.5), flat); b.put(0, 0, flat); self.s = s }
        var S: Double { b.rig.P.S }
        mutating func live(_ seconds: Double, _ each: (inout Scene) -> Void = { _ in }) { for _ in 0..<Int(seconds * 60) { each(&self); var n = Now(); n.you = V3(0, S, 6 * S); n.temper = temper; n.hungry = hungry; n.wrapped = wrapped; b.step(1 / 60, t, n, flat, &s); Stuff.step(&s, 1 / 60, t, bodies: b.balls, flat); t += 1 / 60 } }
    }
    private func ball(_ id: String, _ at: V3) -> Scene { let size = 0.16; return Scene(id, [Stuff(2, .ball, at: at, size: size, flat)]) }

    /// It turns to where that is in the hand, whoever it is, and lets it be once that is gone.
    @Test(arguments: ["pip", "umber", "eddy"]) func itsEyesAreOnIt(_ id: String) {
        var w = ball(id, V3(0, 0.2, 1)); w.live(0.5); let at = V3(-1.6 * w.S - 0.4, 0.6 * w.S, -0.4 * w.S); w.s[0].take(at: w.s[0].at); w.live(4) { $0.s[0].move(to: at) }
        let to = atan2(at.x - w.b.at.x, at.z - w.b.at.z), off = atan2(sin(to - w.b.heading), cos(to - w.b.heading)); #expect(abs(off) < 1, "\(id) looks \(off) past it"); #expect(!w.b.performing.held.over); w.s[0].drop(); w.live(6); #expect(w.b.performing.held.over, "\(id) still thinks of it")
    }
    /// Laid over it that is round it, also with an end of that in its mouth, and wherever above them the hand was: over its back or its head.
    @Test(arguments: ["pip", "umber", "eddy", "lull"]) func aBlanketComesDown(_ id: String) {
        for day in [nil, 0] as [Double?] { for head in [false, true] {
            var w = Scene(id, [], day: day); w.s = [Stuff(1, .cloth, at: V3(0.8 * w.S, 0, 1.4 * w.S), size: w.b.grown.blanket, flat)]; w.live(0.3); w.s[0].take(at: w.s[0].cloth!.p[0]); func over(_ w: Scene) -> V3 { let p = head ? w.b.head : w.b.middle; return V3(p.x, w.b.highest + w.b.grown.blanket * 0.9, p.z) }
            let a = w.s[0].cloth!.p[0]; for i in 0..<90 { let q = over(w); w.s[0].move(to: lerp(a, q, smooth(0, 1, Double(i) / 80))); w.live(1.0 / 60 + 1e-9) }; w.s[0].drop(); w.live(3); #expect(w.b.wears == 1, "\(id) \(day == nil ? "grown" : "new") \(head ? "head" : "back")")
        } }
    }
    /// Who is lively gets hold of the end that drags before it, and pulls; and after some seconds one of the two has lost it. Who is tired or afraid never does.
    @Test func itTugs() {
        func drags(_ t: Temper) -> (had: Bool, tug: Double, over: Bool) {
            var w = Scene("pip", []); w.temper = t; w.s = [Stuff(1, .cloth, at: V3(0, 0, 2 * w.S), size: w.b.grown.blanket, flat)]; w.live(0.3); w.s[0].take(at: w.s[0].cloth!.p[0]); var had = false, tug = 0.0, over = false
            w.live(16) { w in let end = had ? 2.4 * 2 * w.b.grown.blanket : 2.2 * w.S; w.s[0].move(to: V3(0.5 * w.S * sin(w.t * 2), 0.7 * w.S, end)); if w.b.performing.hold?.id == 1 { had = true }; tug = max(tug, w.s[0].tug); if had, w.b.performing.hold == nil || w.s[0].finger == nil { over = true } }; return (had, tug, over)
        }
        let a = drags(Temper(bold: 0.7, lively: 1, trusting: 0.9)); #expect(a.had && a.tug > 0.3 && a.over, "\(a)"); let b = drags(Temper(bold: 0.1, lively: 0.1, trusting: 0.1)); #expect(!b.had, "\(b)")
    }
    /// A blanket is as large as it is for whoever it is for, before they have it on.
    @Test func itFits() { var w = Scene("umber", []); w.s = [Stuff(1, .cloth, at: V3(0, 0, 3 * w.S), size: 0.5, flat)]; let big = w.b.grown.blanket; w.s[0].take(at: w.s[0].cloth!.p[0]); w.live(2.5) { $0.s[0].move(to: V3(0, 2 * big, 3 * $0.S)); $0.s[0].fits(big, 1 / 60) }; #expect(abs(w.s[0].size - big) < 0.02); let c = w.s[0].cloth!.p; #expect(length(c[0] - c[1]) * Double(Cloth.n - 1) > 1.5 * big && big > 1) }
}
