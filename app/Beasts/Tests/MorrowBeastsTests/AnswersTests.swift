// What it does when a hand is on it: at once, each place its own, by who it is, and nothing of it stays.
import Foundation
import Testing
@testable import MorrowBeasts

private let flat = Ground { _, _ in 0 }
private let some = Body.samples.map(\.id).filter { many > 96 || ["pip", "eddy", "tatter", "hark", "cobble", "umber", "lull", "winkle", "casement", "button"].contains($0) }

/// Somebody who stands there, and another one just like it that nobody touches.
private struct Both {
    var a: Beast, b: Beast, t = 0.0, T: Temper; let S: Double
    init(_ id: String, _ T: Temper = Temper(bold: 0.5, lively: 0.6, trusting: 0.8), day: Double? = nil) { let g = Grown(Body.samples.first { $0.id == id }!, day: day, detail: 0.5); a = Beast(g, flat); b = a; S = g.plan.S; self.T = T; live(1) }
    func now(_ change: (inout Now) -> Void) -> Now { var n = Now(); n.you = V3(S, 1.5 * S, 5 * S); n.temper = T; change(&n); return n }
    mutating func live(_ seconds: Double, both: (inout Now) -> Void = { _ in }, palm: ((Beast, Double) -> V3?)? = nil, look: ((Beast, Beast) -> Void)? = nil) {
        for k in 0..<Int((seconds * 60).rounded()) { b.step(1 / 60, t, now(both), flat); let p = palm?(a, Double(k) / 60); a.step(1 / 60, t, now { both(&$0); $0.palm = p }, flat); t += 1 / 60; look?(a, b) }
    }
    /// How far anything of the one is from where it is on the other, in its own size, and how far its lids are apart.
    var apart: Double { var m = zip(a.rig.spine, b.rig.spine).map { length($0 - $1) }.max()!; for (x, y) in zip(a.rig.hanging, b.rig.hanging) { m = max(m, length(x.pts.last! - y.pts.last!)) }; for (x, y) in zip(a.rig.legs, b.rig.legs) { m = max(m, length(x.w - y.w)) }; return max(m, length(a.front - b.front)) / S + abs(a.shut - b.shut) * 0.1 }
}

@Suite struct Answers {
    /// Whoever it is and wherever one taps: within a tenth of a second one sees something, nothing of it leaps, and a while later it stands there as if nothing had been.
    @Test(arguments: some) func atOnce(_ id: String) {
        for w in Touched.allCases { for trusting in [0.9, 0.1] {
            var x = Both(id, Temper(bold: 0.5, lively: 0.6, trusting: trusting)); guard let p = x.a.somewhere(w) else { continue }; x.a.tapped(at: p); x.live(0.1); let soon = x.apart; var most = soon, leap = 0.0, was = x.a.rig.spine, head = x.a.rig.head
            x.live(1.4, look: { a, _ in leap = max(leap, zip(was, a.rig.spine).map { length($0 - $1) }.max()!, length(a.rig.head - head)); was = a.rig.spine; head = a.rig.head }); most = max(most, x.apart)
            #expect(soon > 0.008, "\(id), \(w), trusting \(trusting): \(soon) after a tenth of a second"); /* whoever stands on stilts goes deep into its knees */ #expect(leap / x.S < 0.14 * max(1, x.a.rig.P.H / x.S / 3), "\(id), \(w) leaps by \(leap / x.S)"); x.live(9); #expect(x.a.performing.hands.over, "\(id), \(w): something of it stays")
        } }
    }
    /// A place on it is found again by a finger that is there.
    @Test(arguments: some) func whereItIs(_ id: String) { let x = Both(id); for w in [Touched.nose, .back, .tail, .ear] { if let p = x.a.somewhere(w), w == .nose || w == .back || !x.a.solid.contains(where: { length(p - V3($0.x, $0.y, $0.z)) < $0.w }) { let (got, part) = x.a.spot(at: p); /* something else of it may hang before that */ #expect(got == w || part != nil || (w == .back && x.a.rig.P.one), "\(id): \(w) is \(got)") } } }
    /// Nose, ear, back, tail and foot: each something else.
    @Test func eachItsOwn() {
        var l: [(Touched, [V3])] = []; for w in [Touched.nose, .ear, .crown, .back, .tail, .foot] { var x = Both("pip"); x.a.tapped(at: x.a.somewhere(w)!); var path: [V3] = []; x.live(1.2, look: { a, _ in path += [a.rig.head, a.rig.hanging[0].pts.last!]; path += [a.rig.hanging[1].pts.last!, a.rig.legs[0].w, a.rig.mid] }); l.append((w, path)) }
        for i in l.indices { for j in l.indices where j > i { let d = zip(l[i].1, l[j].1).map { length($0 - $1) }.max()!; #expect(d > 0.06, "\(l[i].0) and \(l[j].0) look the same: \(d)") } }
    }
    /// Stroked, whoever trusts you comes up into the hand with its eyes shut, and looks for it when it goes. Whoever doesn't goes away from it, and keeps an eye on it.
    @Test(arguments: ["pip", "umber", "eddy", "cobble", "lull"]) func stroked(_ id: String) {
        func hand(_ b: Beast, _ t: Double) -> V3? { b.somewhere(.crown)! + b.ahead * (0.2 * b.rig.P.S * cos(t * 5)) }; var x = Both(id), y = Both(id, Temper(bold: 0.3, lively: 0.5, trusting: 0.05)); x.live(2.5, palm: hand); y.live(1.2, palm: hand)
        #expect(x.a.shut > 0.7, "\(id) keeps its eyes open"); #expect(y.a.shut < 0.4, "\(id) shuts its eyes, and doesn't trust this"); #expect(x.a.rig.v[.crouch] < y.a.rig.v[.crouch]); x.live(0.8); #expect(x.a.shut < 0.5, "\(id) doesn't look for it")
    }
    /// It keeps on with what it does: who eats goes on eating, who sleeps sleeps on, and three taps wake it for a moment.
    @Test func overWhateverItDoes() {
        var x = Both("pip"); func eats(_ n: inout Now) { n.performance = Performance("Action_Romp", age: 3) }; x.live(1, both: eats); x.a.tapped(at: x.a.somewhere(.ear)!); x.live(0.1, both: eats); #expect(x.apart > 0.02); #expect(x.a.performing.action == "Action_Romp"); x.live(6, both: eats); #expect(x.a.performing.action == "Action_Romp")
        var z = Both("umber"); func sleeps(_ n: inout Now) { n.doing = .nap; n.age = 30 }; z.live(6, both: sleeps); #expect(z.a.shut > 0.9); z.a.tapped(at: z.a.somewhere(.back)!); z.live(0.8, both: sleeps); #expect(z.a.shut > 0.8, "one tap wakes it"); z.a.tapped(at: z.a.somewhere(.back)!); z.live(0.5, both: sleeps); z.a.tapped(at: z.a.somewhere(.back)!); z.live(0.5, both: sleeps); #expect(z.a.shut < 0.5, "three don't"); z.live(9, both: sleeps); #expect(z.a.shut > 0.9, "it doesn't fall asleep again")
    }
    /// More than five times in four seconds: it turns its back, and after eight seconds all is well.
    @Test func enough() { var x = Both("pip"); for _ in 0..<6 { x.a.tapped(at: x.a.somewhere(.back)!); x.live(0.3) }; #expect(x.a.performing.hands.sulks >= 0); x.live(3); let d = x.now { _ in }.you! - x.a.at; #expect(abs(angle(x.a.heading - atan2(d.x, d.z))) > 1.8, "it looks at us"); x.live(9); #expect(x.a.performing.hands.sulks < 0) }
    /// Against its coat that stands up; with it, it lies flat.
    @Test func coat() { var l: [Double] = []; for s in [1.0, -1] { var x = Both("umber"); x.live(2.5, palm: { b, t in let u: Double = (t * 1.2).truncatingRemainder(dividingBy: 1) - 0.5, far: Double = s * b.rig.P.S * 0.5 * u; return b.somewhere(.back)! + b.ahead * far }); l.append(x.a.performing.hands.ruffled); x.live(4); #expect(x.a.performing.hands.ruffled < 0.05) }; #expect(l[0] > 0.5 && l[1] < 0.1, "\(l)") }

    // What life says to it (PlaysTouched.swift).

    /// Tapped, and a second later life says which it is: the spot comes to the finger, or goes from it, whatever the body had begun. Measured against somebody whom nobody has tapped.
    @Test(arguments: some) func leansInOrShiesAway(_ id: String) {
        var l: [String] = []
        for w in Touched.allCases { for (a, trusting) in [("Action_LeanIn", 0.1), ("Action_ShyAway", 0.9)] {
            var x = Both(id, Temper(bold: 0.5, lively: 0.6, trusting: trusting)); guard let p = x.a.somewhere(w) else { continue }; x.a.tapped(at: p); x.live(1)
            func says(_ n: inout Now, _ t: Double) { n.performance = Performance(a, age: t, left: 4 - t, manner: Manner(trusting: trusting, wary: 1 - trusting)) }
            var shut = 0.0, near = 0.0, leap = 0.0, was = x.a.rig.spine; let to = way(x.a.rig.mid, p), from = x.b.rig.mid
            for k in 0..<108 { let t = Double(k) / 60; x.b.step(1 / 60, x.t, x.now { _ in }, flat); x.a.step(1 / 60, x.t, x.now { says(&$0, t) }, flat); x.t += 1 / 60; shut = x.a.shut; leap = max(leap, zip(was, x.a.rig.spine).map { length($0 - $1) }.max()! / x.S); was = x.a.rig.spine }
            near = dot(x.a.rig.mid - from, to) / x.S; l.append(String(format: "%@ %@ %.2f", w.rawValue, a == "Action_LeanIn" ? "in" : "away", near)); #expect(x.a.performing.action == a && leap < 0.12, "\(id) \(w) \(a) leaps by \(leap)")
            if a == "Action_LeanIn" { #expect(([.nose, .cheek, .crown, .tail].contains(w) ? near > 0.02 : x.apart > 0.05) /* to a back, a belly or a foot a finger comes from above, and that way isn't the one from its middle */ && (shut > 0.3 && shut < 0.9 || id == "hark" /* it has no lids */), "\(id), \(w): \(near), eyes \(shut)") } else { #expect(near < -0.05, "\(id), \(w): \(near)") }; x.live(10); #expect(x.a.performing.hands.over, "\(id), \(w): something of it stays")
        } }; print("TOUCHED \(id): " + l.joined(separator: ", "))
    }
    /// It goes to see what that was, stops a body length before it, and never gets into it: a stone there is never in its skin. It starts a hand high, and then stands quite still. And none of the six puts anything of it under the ground that isn't there when it stands.
    @Test(arguments: unlike.map(\.id)) func goesToSeeAndStarts(_ id: String) {
        let g = Grown(Body.samples.first { $0.id == id }!, detail: 0.35), S = g.plan.S; var none: [Stuff] = []
        func run(_ a: String, _ seconds: Double, _ each: (Beast, Double) -> Void) { var b = Beast(g, flat); b.put(0, 0, flat); for k in 0..<Int(seconds * 60) { let t = Double(k) / 60; var n = Now(); n.performance = Performance(a, age: t, left: seconds - t, manner: Manner(eager: 0.7, trusting: 0.7), other: .init(at: V3(2.5 * S, 0, 4 * S), head: V3(2.5 * S, 2 * S, 8 * S), player: true), spot: V3(-3 * S, 0.3 * S, 5 * S)); b.step(1 / 60, t, n, flat, &none); each(b, t) } }
        var deepest = 0.0, last: Beast?, there = V3(-3 * S, 0.3 * S, 5 * S); run("Action_GoAndSee", 12) { b, t in if Int(t * 60) % 10 == 0, length(b.middle - there) < 4 * g.size + S { deepest = max(deepest, Skin(b).deep(there, 0.3 * S) / S) }; last = b }; let nose = length(V3(last!.front.x, 0, last!.front.z) - V3(there.x, 0, there.z)) / S; #expect(deepest == 0 && nose > 0.3 && nose < 3, "\(id) is \(deepest) deep in the stone, its face \(nose) before it")
        var high = 0.0, feet = 9.0, moved = 0.0, was: V3?, when = ""; run("Action_Flinch", 3) { b, t in high = max(high, b.performing.lift); if t > 1.6 { if let w = was { let v = length(b.head - w) * 60 / S; if v > moved { moved = v; when = String(format: "%.2f s, look %.2f, turn %.2f, trip %.2f, stage %d, %@", t, b.rig.v[.look], b.heading, b.performing.tripping, b.performing.stage, "\(b.head - w)") } }; was = b.head }; feet = min(feet, b.performing.lift) }; #expect(high > 0.01 && high < 0.5 && moved < 0.35, "\(id) leaps \(high) and then moves by \(moved) a second, \(when)")
        there = V3(2.5 * S, 0, 4 * S); run("Action_GoAlong", 14) { b, _ in last = b }; let d = hypot(last!.at.x - there.x, last!.at.z - there.z); #expect(d < 2 * S + 1.5 * g.size && last!.performing.stage == 2, "\(id) is \(d / S) from them, at stage \(last!.performing.stage)")
        func under(_ a: String?) -> Double { var low = 0.0; run(a ?? "Action_KeepWatch", a == nil ? 2 : 7) { b, t in if Int(t * 60) % 12 == 5 { low = min(low, Skin(b).low.y / S) } }; return -low }
        let stands = under(nil); var l: [String] = []; for a in ["GoAlong", "ComeAlong", "LeanIn", "ShyAway", "GoAndSee", "Flinch"] { let u = under("Action_" + a); l.append(String(format: "%@ %.1f", a, u * 100)); #expect(u < stands + 0.075 /* a foot of somebody heavy as it turns */, "\(id) \(a): \(u) under the ground, and \(stands) when it stands") }; print(String(format: "UNDER %@ stands %.1f: ", id, stands * 100) + l.joined(separator: ", "))
    }
}
