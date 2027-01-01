// How it moves, in numbers: what an eye would notice as a mistake before it notices what somebody is doing. A blanket that doesn't cover, two who lie
// in each other, a foot that is somewhere else at once.
//
//     STRANGERS=2000 swift test -Xswiftc -O --filter Motion
import Foundation
import Testing
@testable import MorrowBeasts

private let plain = Ground { _, _ in 0 }
private func somebody(_ id: String, _ day: Double? = nil) -> Grown { Grown(Body.samples.first { $0.id == id }!, day: day, detail: 0.5) }

/// How far two go into each other where they do so most, as a share of whoever is thinner there, and how much of the smaller one lies in the other.
private func within(_ a: Beast, _ b: Beast) -> (deep: Double, much: Double) {
    let A = a.solid, B = b.solid, small = A.reduce(0) { $0 + $1.w * $1.w } < B.reduce(0) { $0 + $1.w * $1.w } ? (A, B) : (B, A); var deep = 0.0, hit = 0.0, all = 0.0
    for p in small.0 { var most = 0.0; for q in small.1 { let d = V3(p.x - q.x, p.y - q.y, p.z - q.z); most = max(most, (p.w + q.w - length(d)) / min(p.w, q.w)) }; deep = max(deep, most); all += p.w; hit += p.w * clamp(most / 2) }; return (deep, hit / all)
}

@Suite struct Motion {
    /// Wrapped up, its back and both its sides are under the blanket, whatever shape it has.
    @Test(arguments: ["pip", "eddy", "tatter", "hark", "cobble", "umber", "vesper", "late3", "button", "dollop", "lull"]) func covers(_ id: String) {
        for day in [nil, 0.0] as [Double?] {
            let g = somebody(id, day), P = g.plan, S = P.S; var b = Beast(g, plain); b.put(0, 0, plain); var s = [Stuff(1, .cloth, at: V3(0, 0, S * 2), size: g.blanket, plain)]
            for k in 0..<480 { let t = Double(k) / 60; var n = Now(); n.performance = Performance("Action_WrapUp", itself: false, age: t, thing: 1, other: .init(at: V3(0, 0, 2 * S), head: V3(0, S, 3 * S), player: true)); b.step(1 / 60, t, n, plain, &s); Stuff.step(&s, 1 / 60, t, bodies: b.balls, plain) }
            let c = s[0].cloth!; var under = 0.0, all = 0.0; for i in 0..<P.NT { for a in [-1.2, -0.6, 0, 0.6, 1.2] { let n = b.rig.D[i] * cos(a) + b.rig.X[i] * sin(a), q = b.rig.spine[i] + n * P.r[i], near = c.p.contains { length($0 - q) < P.r[i] * 0.45 + c.d * 0.8 + b.shell * 1.4 }; if P.long && Double(i) < Double(P.NT) * 0.55 { continue }; all += 1; if near { under += 1 } } }
            print("at most \(id), day \(day ?? 40): covered \((under / all * 100).rounded()) %, blanket \(g.blanket / S) lengths to each side"); #expect(under / all > 0.7, "\(id), day \(day ?? 40): \(under / all)")
        }
    }
    /// Large and small beside each other, and neither in the other.
    @Test(arguments: [("pip", "umber"), ("umber", "pip"), ("hark", "umber"), ("umber", "hark"), ("cobble", "umber"), ("eddy", "umber"), ("umber", "eddy"), ("pip", "eddy"), ("eddy", "pip"), ("tatter", "cobble"), ("late3", "umber"), ("umber", "pip 0"), ("pip", "pip 0"), ("hark", "hark 0"), ("eddy", "eddy 0"), ("cobble", "cobble 0")]) func together(_ a: String, _ b: String) {
        func who(_ s: String) -> Grown { let p = s.split(separator: " "); return somebody(String(p[0]), p.count > 1 ? Double(p[1]) : nil) }
        for (act, last) in [("Action_SnuggleUp", 900), ("Action_RunToMeet", 480), ("Action_PromiseEachOther", 1500), ("Action_Race", 960), ("Action_Romp", 960), ("Action_Tumble", 600), ("Action_Quarrel", 600)] {
            // Who runs is looked at from the first moment.
            let runs = ["Action_Race", "Action_Romp", "Action_Tumble", "Action_Quarrel"].contains(act)
            let g = who(a), h = who(b); var x = Beast(g, plain), y = Beast(h, plain), none: [Stuff] = [], most = 0.0, sum = 0.0, n = 0.0; x.put(0, 0, plain); y.put(0.3, 2.4 * (g.plan.S + h.plan.S) * 0.5 + x.rig.foremost, heading: .pi * 0.85, plain)
            for k in 0..<last { let t = Double(k) / 60; var p = Now(), q = Now(); p.performance = Performance(act, age: t, left: act == "Action_Race" ? 16 - t : nil, other: .init(y)); q.performance = Performance(act, itself: false, age: t, left: act == "Action_Race" ? 16 - t : nil, other: .init(x)); x.step(1 / 60, t, p, plain, &none); y.step(1 / 60, t, q, plain, &none); if k > (runs ? 60 : last / 2) { let w = within(x, y); most = max(most, w.deep); sum += w.much; n += 1 } }
            print("at most \(act) \(a) with \(b): in each other \((sum / n * 100).rounded()) %, deepest \((most * 100).rounded()) %"); #expect(sum / n < 0.08, "\(act) \(a) with \(b): \(sum / n)")
        }
    }
    /// It looks into a box through the opening, and nothing of it goes through the sides.
    @Test(arguments: ["pip", "eddy", "tatter", "hark", "cobble", "umber", "late3", "vesper"]) func looksIn(_ id: String) {
        for turned in [0.5, 2.4, -1.8] {
            let g = somebody(id), S = g.plan.S; var b = Beast(g, plain); b.put(0, 0, plain); var s = [Stuff(1, .box, at: V3(0, 0, 2.2 * S + b.rig.foremost), size: 0.55 * S, high: 0.8 * S, heading: turned, plain)], through = 0, looked = 0
            for k in 0..<1800 { let t = Double(k) / 60; var n = Now(); n.performance = Performance("Action_Investigate", age: t, manner: Manner(trusting: 0.9), thing: 1); b.step(1 / 60, t, n, plain, &s)
                let o = s[0], f = V3(sin(turned), 0, cos(turned)), x = V3(cos(turned), 0, -sin(turned)); var bad = false; for q in b.solid where q.y - q.w * 0.6 < o.high { let d = V3(q.x, 0, q.z) - o.at, u = abs(dot(d, x)), v = dot(d, f); if v < o.size * 0.9 && v > -o.size && abs(u - o.size) < q.w * 0.6 || u < o.size && abs(v + o.size) < q.w * 0.6 { bad = true } }; if bad { through += 1 }
                let d = b.front - o.at; if dot(d, f) > 0 && dot(d, f) < o.size + 0.5 * S && abs(dot(d, x)) < o.size { looked += 1 } }
            print("at most \(id) box turned \(turned): through its sides \(through / 18) %, before its opening \(looked / 18) %"); #expect(through < 90, "\(id) \(turned): \(through)"); #expect(looked > 120, "\(id) \(turned): \(looked)")
        }
    }
    /// Ears and tails go over to another side, and are never there from one picture to the next.
    @Test(arguments: ["pip", "eddy", "tatter", "hark", "cobble", "umber", "late3", "vesper", "pip 0"]) func nothingFlips(_ id: String) {
        let w = id.split(separator: " "), g = somebody(String(w[0]), w.count > 1 ? 0 : nil), S = g.plan.S; var worst = 0.0, what = ""
        for a in Activity.looks.keys.sorted() + Performance.idles { var b = Beast(g, plain), s: [Stuff] = [], was: [(V3, [V3])] = []
            for k in 0..<420 { let t = Double(k) / 60; var n = Now(.watch); if k >= 30 { n.performance = Performance(a, itself: k % 840 < 420 && !a.contains("Cuddle"), age: t - 0.5, other: .init(at: V3(0, 0, 3 * S), head: V3(0, S, 3 * S), player: true)) }; b.step(1 / 60, t, n, plain, &s)
                let now = b.rig.hanging.map { ($0.W[0], $0.U) }; if k > 2 { for (i, (p, q)) in zip(was, now).enumerated() { let d = acos(clamp(dot(p.0, q.0), -1, 1)); if d > worst { worst = d; what = "\(a) part \(i) after \(t - 0.5) s, stage \(b.performing.stage)" } } }; was = now } }
        print("at most \(id) turns a part by \(worst) in one step: \(what)"); #expect(worst < 0.75, "\(id): \(worst) in \(what)")
    }
    /// It looks out, sees them, stands still for a moment, and is with them soon. If nobody comes, it goes away from there in the end.
    @Test(arguments: ["pip", "eddy", "tatter", "hark", "cobble", "umber", "late3", "pip 0"]) func looksOutForThem(_ id: String) {
        let w = id.split(separator: " "), g = somebody(String(w[0]), w.count > 1 ? 0 : nil), S = g.plan.S; var b = Beast(g, plain), s: [Stuff] = []; b.put(0, 0, heading: 2, plain); let gate = V3(0, 0, 5 * S), them = Performance.Other(at: V3(0.5 * S, 0, 9 * S), head: V3(0.5 * S, 1.5 * S, 10 * S), player: true); var there = 99.0, still = 0.0, high = 0.0, usual = 0.0
        for k in 0..<3600 { let t = Double(k) / 60; var n = Now(); n.performance = Performance("Action_LookOut", age: t, left: 300, other: t > 30 ? them : nil, spot: gate); b.step(1 / 60, t, n, plain, &s); let up = b.head.y; if t > 15 && t < 30 { usual = max(usual, up) }; if t > 30.2 && t < 30.5 { still = max(still, b.speed) }; if t > 30.2 && t < 31.5 { high = max(high, up) }; if t > 30 && there == 99 && b.performing.stage == 13 { there = t - 30 } }
        #expect(there < 14, "\(id) took \(there)"); #expect(still < 0.12 * S, "\(id) didn't stand still"); #expect(high > usual * 0.95, "\(id) stays low: \(high) and \(usual)"); print("at most \(id) is with them after \(there) s")
        var c = Beast(g, plain); for k in 0..<2400 { let t = Double(k) / 60; var n = Now(); n.performance = Performance("Action_LookOut", age: t, left: 40 - t, spot: gate); c.step(1 / 60, t, n, plain, &s) }; #expect(c.performing.stage == 5); if !g.plan.long { #expect(dot(V3(sin(c.heading), 0, cos(c.heading)), gate - c.at) < 0, "\(id) still looks there") }
    }
    /// It keeps away: in the end it is farther from them than before, and has them in sight.
    @Test(arguments: ["pip", "eddy", "tatter", "cobble", "umber"]) func keepsAway(_ id: String) {
        let g = somebody(id), S = g.plan.S; var b = Beast(g, plain), s: [Stuff] = []; b.put(0, 0, plain); let o = Performance.Other(at: V3(0, 0, 2.5 * S), head: V3(0, S, 2.5 * S), large: S); for k in 0..<1500 { let t = Double(k) / 60; var n = Now(); n.performance = Performance("Action_KeepAway", age: t, manner: Manner(wary: 0.8), other: o); b.step(1 / 60, t, n, plain, &s) }; #expect(hypot(b.at.x - o.at.x, b.at.z - o.at.z) > 4.5 * S, "\(id)")
    }
    /// On its back its legs are bent, and not stretched up as if it were dead. Everybody can lie there, and everybody can leap.
    @Test func onItsBack() {
        for d in Body.samples + strangers(valley: 3) + strangers(valley: 8) {
            let g = Grown(d, detail: 0.5); var b = Beast(g, plain), stuff: [Stuff] = []; var m = Manner(trusting: 1); m.wary = 0
            for k in 0..<1080 { let t = Double(k) / 60; var n = Now(); n.performance = Performance("Action_Bask", age: t, manner: m); b.step(1 / 60, t, n, plain, &stuff) }; if b.rolls && !g.plan.one { #expect(b.rig.v[.over] > 0.6, "\(d.id)") }; if !b.rolls { #expect(b.rig.v[.over] < 0.05) }
            for (j, l) in b.rig.legs.enumerated() where b.rolls { let n = l.node, hip = b.rig.spine[n] + b.rig.X[n] * l.hipAt.x + b.rig.D[n] * l.hipAt.y + b.rig.T[n] * l.hipAt.z, e = b.rig.bones[l.bones.last!].at; #expect(length(e - hip) < l.all * 0.93, "\(d.id): leg \(j) is stretched, \(length(e - hip) / l.all)") }
            for k in 0..<360 { let t = 18 + Double(k) / 60; var n = Now(); n.performance = Performance(k < 180 ? "Action_GoWithTheWind" : "Action_Soar", age: Double(k % 180) / 60); b.step(1 / 60, t, n, plain, &stuff) }; #expect(b.middle.y.isFinite)
        }
    }
    /// A foot takes its time from one place to the next, on whomever.
    @Test func feet() {
        var l: [(v: Double, s: String)] = []; let acts = Activity.looks.keys.sorted()
        for v in 0..<((many + 7) / 8) { for (i, d) in strangers(valley: v).enumerated() where v * 8 + i < many {
            let g = Grown(d, detail: 0.5), S = g.plan.S; var b = Beast(g, plain); if b.rig.legs.isEmpty { continue }; var stuff = [Stuff(1, .ball, at: V3(0, 0.2, 2 * S), size: 0.2 * S, plain), Stuff(2, .high, at: V3(1.5 * S, 0, 2 * S), size: S, plain)], was = b.rig.legs.map(\.w), most = 0.0, what = ""
            for k in 0..<5 { let a = acts[(v * 40 + i * 5 + k) % acts.count]; for j in 0..<150 { let t = Double(j) / 60; var n = Now(); n.performance = Performance(a, itself: k % 3 != 2, age: t, left: 9, thing: a.contains("limb") || a.contains("lide") ? 2 : 1, other: .init(at: V3(0, 0, 3 * S), head: V3(0, S, 3 * S), large: S)); b.step(1 / 60, Double(k) * 2.5 + t, n, plain, &stuff)
                let all = b.rig.legs.map(\.all).max()!, now = b.rig.legs.map(\.w); for (p, q) in zip(was, now) { let f = length(q - p) * 60 / (all + S * 0.5); if f > most { most = f; what = "\(a) stage \(b.performing.stage) after \(b.performing.s), kind \(g.plan.kind), flies \(b.rig.v[.fly]), speed \(b.speed)" } }; was = now } }
            l.append((most, "stranger \(v) \(i): \(what)"))
        } }
        l.sort { $0.v > $1.v }; for x in l.prefix(8) { print("at most \(x.v) leg lengths a second, \(x.s)") }; print("at most, of \(l.count) half are under \(l[l.count / 2].v)"); #expect(l[0].v < 20)
    }
}
