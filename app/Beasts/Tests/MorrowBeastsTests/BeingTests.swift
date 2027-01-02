// Two with one body are told apart by what they have become, also while nothing happens. And the larger of two doesn't hide the smaller.
import Foundation
import Testing
@testable import MorrowBeasts

private let flat = Ground { _, _ in 0 }
private func somebody(_ id: String, _ day: Double? = nil) -> Grown { Grown(Body.samples.first { $0.id == id }!, day: day, detail: 0.5) }
private let bodies8 = ["pip", "eddy", "tatter", "hark", "cobble", "umber", "casement", "late3"]

/// What one could count, standing before it with a watch: how far it has come nearer, how much of the time it looks at you, for how long at a time, and how often.
/// How high it holds its head, how far its ears are back, for how long it has sat or lain, and how many small things it has done.
private struct Counted { var nearer = 0.0, looks = 0.0, long = 0.0, times = 0, head = 0.0, back = 0.0, sits = 0.0, does = 0, faces = 0.0, jump = 0.0 }
private func watched(_ g: Grown, _ T: Temper, seconds: Int = 120, feel: Feelings = [:], seed: UInt32 = 5) -> Counted {
    var b = Beast(g, flat, seed: seed), s: [Stuff] = [], c = Counted(), on = false, due = 99.0, was = V3.zero; let S = g.plan.S, you = V3(0, 1.6 * S, 5 * S); b.put(0, 0, heading: 0.4, flat); var now = Now(nil, feel: feel); now.you = you; now.temper = T; let n = seconds * 60
    for k in 0..<n {
        b.step(1 / 60, Double(k) / 60, now, flat, &s); let q = b.performing.being; if q.onYou { c.looks += 1; if !on { c.times += 1 } }; on = q.onYou; if q.due > due { c.does += 1 }; due = q.due; c.back += b.rig.v[.flatten]; c.head += b.rig.v[.headUp]; c.sits += b.rig.v[.crouch] > 0.5 || b.rig.v[.pitch] < -0.25 ? 1 : 0
        let to = way(b.at, V3(you.x, 0, you.z)); c.faces += dot(b.ahead, to); if k > 0 { c.jump = max(c.jump, length(b.at - was) / S) }; was = b.at
    }
    let m = Double(n); c.nearer = (5 * S - length(V3(b.at.x, 0, b.at.z - 5 * S))) / S; c.long = c.looks / 60 / Double(max(1, c.times)); c.looks /= m; c.back /= m; c.head /= m; c.sits /= m; c.faces /= m; return c
}

@Suite struct BeingThere {
    /// One that was met kindly and likes what is new, and one that is shy and has learned to be careful: in the same body, and so that a stranger with a watch could say which is which.
    @Test(arguments: bodies8) func whoTrustsYou(_ id: String) {
        let g = somebody(id), open = watched(g, Temper(bold: 0.9, lively: 0.6, trusting: 0.9)), shy = watched(g, Temper(bold: 0.1, lively: 0.4, trusting: 0.1))
        #expect(open.nearer > 0.4 && shy.nearer < -0.2, "\(id): \(open.nearer) \(shy.nearer)"); #expect(open.long > 2.5 * shy.long, "\(id) looks for \(open.long) and \(shy.long) s"); #expect(shy.times > open.times, "\(id): \(shy.times) \(open.times)")
        #expect(open.head > shy.head + 0.2 && shy.back > open.back + 0.3); if !g.plan.long { #expect(open.faces > 0.85 && shy.faces < 0.75, "\(id): \(open.faces) \(shy.faces)") }; #expect(max(open.jump, shy.jump) < 0.08)
        print("at most \(id): trusting, nearer by \(open.nearer), looks \(open.looks) of the time, \(open.long) s each, \(open.times) times; wary, \(shy.nearer), \(shy.looks), \(shy.long) s, \(shy.times) times")
    }
    /// Who is calm has sat down after a while, and who is lively does one small thing after the other.
    @Test(arguments: bodies8) func whoIsCalm(_ id: String) {
        let g = somebody(id), calm = watched(g, Temper(bold: 0.5, lively: 0.05, trusting: 0.8)), lively = watched(g, Temper(bold: 0.5, lively: 0.95, trusting: 0.8)); #expect(calm.sits > lively.sits + 0.3, "\(id): \(calm.sits) \(lively.sits)"); #expect(lively.does > 2 * calm.does, "\(id): \(lively.does) \(calm.does)")
    }
    /// What it feels goes before who it is. Who is ill or afraid lies there as it does without this.
    @Test(arguments: [Feeling.listless, .cowering, .queasy, .sulking]) func feelingsFirst(_ f: Feeling) {
        let g = somebody("pip"); var a = Beast(g, flat), b = a, s: [Stuff] = []; for k in 0..<300 { let t = Double(k) / 60; var n = Now(nil, feel: [f: 1]); a.step(1 / 60, t, n, flat, &s); n.you = V3(0, 1, 4); n.temper = Temper(bold: 1, lively: 1, trusting: 1); b.step(1 / 60, t, n, flat, &s) }
        for m in [Move.crouch, .headUp, .curl, .raise, .flatten] { #expect(abs(a.rig.v[m] - b.rig.v[m]) < 0.06, "\(f) \(m.name): \(a.rig.v[m]) \(b.rig.v[m])") }; #expect(length(a.at - b.at) < 0.01)
    }
    /// Somebody sends it somewhere while nothing happens: it goes there, and not where it would like to stand.
    @Test func goesWhereItIsSent() {
        var b = Beast(somebody("umber"), flat), s: [Stuff] = [], now = Now(); now.you = V3(0, 1, 5); now.temper = Temper(bold: 0.2, lively: 0.9, trusting: 0.1); for k in 0..<400 { b.step(1 / 60, Double(k) / 60, now, flat, &s) }; b.go(4, 3, speed: 1); for k in 400..<1400 { b.step(1 / 60, Double(k) / 60, now, flat, &s); if !b.going { break } }; #expect(hypot(b.at.x - 4, b.at.z - 3) < 0.4)
    }
    /// Without where you look from, and without who it is, it comes to the numbers of the web version as before.
    @Test func otherwiseAsBefore() { let c = Components(); #expect(Now(c, nil, at: 0).temper == nil && Now(c, nil, at: 0, you: .zero).temper != nil); var b = Beast(somebody("pip"), flat); for k in 0..<60 { b.step(1 / 60, Double(k) / 60, Now(), flat) }; #expect(!b.performing.settling) }
    /// It comes from its traits, and from what it has learned of you more than from what it thinks of everybody.
    @Test func fromItsLife() {
        var c = Components(); c.hatched = 0; c.traits = ["life:Trait_Curiosity": 0.9, "life:Trait_Trustfulness": 0.2, "life:Trait_Vigor": 0.8]; let now = 30 * 86400.0, a = c.temper(at: now), b = c.temper(at: now, trust: 0.95); #expect(a.bold > 0.9 && a.trusting < 0.15 && a.lively > 0.7); #expect(b.trusting > 0.7)
        #expect(c.temper(at: 110 * 86400).lively < a.lively && Now(c, nil, at: now, you: .zero, trust: 0.95).temper == b)
    }
    /// Of two who do something together the large one makes room, seen from where you look.
    @Test(arguments: ["Action_Romp", "Action_Race", "Action_Tumble", "Action_RunToMeet", "Action_SnuggleUp", "Action_GreetGuest"]) func theSmallOneIsSeen(_ action: String) {
        func hidden(_ makesRoom: Bool) -> Double {
            var all = 0.0, n = 0.0; for (large, small) in [("umber", "pip"), ("cobble", "whisk")] { for side in [0.9, 1.57, 2.2] {
                let G = somebody(large), g = somebody(small, 6); var A = Beast(G, flat), B = Beast(g, flat), s: [Stuff] = []; let S = G.plan.S, you = V3(sin(side) * 9 * S, 2 * S, cos(side) * 9 * S), v = way(.zero, V3(you.x, 0, you.z)), x = V3(v.z, 0, -v.x); A.put(0, 0, flat); B.put(0, 2.6 * S, heading: .pi, flat)
                for k in 0..<(14 * 60) {
                    let t = Double(k) / 60; func now(_ itself: Bool, _ o: Beast) -> Now { var n = Now(); n.performance = Performance(action, itself: itself, age: t, left: 16 - t, other: .init(o)); if makesRoom { n.you = you }; return n }
                    let p = now(true, B), q = now(false, A); A.step(1 / 60, t, p, flat, &s); B.step(1 / 60, t, q, flat, &s); if k < 180 { continue }; n += 1
                    let hit = B.solid.filter { b in A.solid.contains { a in let d = V3(a.x - b.x, a.y - b.y, a.z - b.z); return dot(d, v) > 0 && hypot(dot(d, x), d.y) < a.w } }.count; all += Double(hit) / Double(B.solid.count)
                }
            } }; return all / n
        }
        let was = hidden(false), is0 = hidden(true); print("at most \(action): of the small one \(was) is hidden, and \(is0) if the large one makes room"); #expect(is0 < 0.08 || is0 < 0.5 * was, "\(action): \(was) \(is0)")
    }
}
