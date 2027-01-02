// How deep anybody goes into the ground, in everything they do, by the skin that is drawn and by which part of them it is. `DEEP=1` prints all of it.
import Foundation
import Testing
@testable import MorrowBeasts

private let flat = Ground { _, _ in 0 }

/// What of somebody each corner of their skin belongs to.
enum Which: String, CaseIterable { case head, trunk, leg, part
    static func all(_ g: Grown) -> [Which] {
        let P = g.plan; var bones = [Which](repeating: .leg, count: P.bones); for i in 0..<P.N { bones[i] = .trunk }; for n in P.parts { for b in P.pool[n].bones { bones[b] = P.pool[n].limb ? .leg : .part } }; bones[P.N] = .head
        return g.solid.corners.map { c in c.head > 0.5 && bones[Int(c.bones[0])] != .part ? .head : bones[Int(c.bones[0])] }
    }
}

@Suite struct TheGround {
    /// Everything there is a play for, and what shows by itself.
    static let plays = ["BringForComfort", "Eat", "Push", "PlayCatch", "Investigate", "Hide", "Climb", "Glide", "BuildNest", "ChaseOff", "Cuddle", "HoldClose", "WrapUp", "Feed", "SpoonFeed", "GiveMedicine", "BrushCoat", "DressWounds", "Praise", "RaiseHand", "RunToMeet", "Romp", "Quarrel", "SnuggleUp", "PromiseEachOther", "PartWays", "Race", "Tumble",
        "Sleep", "Bask", "SeekShelter", "Wander", "Scramble", "Hop", "BatheInRain", "Paddle", "KeepWatch", "ComeWhenCalled", "GoAlong", "ComeAlong", "LeanIn", "ShyAway", "GoAndSee", "Flinch", "TurnItsHead", "CallOut", "AnswerTheSky", "GreetTheGiant", "GoWithTheWind", "Soar", "LookOut", "Nap", "LieAbout", "KeepAway", "GreetGuest", "LookOn"].map { "Action_" + $0 } + Performance.idles
    private static func kind(_ a: String) -> Stuff.Kind? { switch a.dropFirst(7) { case "BringForComfort", "WrapUp", "Hide": .cloth; case "Eat", "Feed": .food; case "Push", "PlayCatch": .ball; case "Climb": .high; case "BuildNest": .nest; case "ChaseOff": .quick; case "Investigate": .other; default: nil } }
    /// For so many seconds: of each part how deep, how much of the time it was deeper than a little, and when that was.
    static func under(_ g: Grown, _ a: String?, _ seconds: Double = 14, others: ((Worst, Worst) -> Void)? = nil) -> [Which: Worst] {
        let S = g.plan.S, which = Which.all(g); var b = Beast(g, flat), t = 0.0, st: [Stuff] = [], l: [Which: Worst] = [:], itself = Worst(), jumps = Worst(), was: [V3] = []; b.put(0, 0, flat); for _ in 0..<40 { b.step(1 / 60, t, Now(.watch), flat, &st); t += 1 / 60 }
        let far = b.rig.foremost + 1.2 * S; if let a, let k = kind(a) { st = [Stuff(2, k, at: V3(0.1, k == .ball ? 0.16 : 0.05, far), size: k == .cloth ? g.blanket : k == .high ? 0.5 : k == .ball ? 0.16 : 0.03 + 0.057 * clamp(g.tall), high: k == .high ? 0.5 : nil, flat)] }
        for k in 0..<Int(seconds * 60) {
            let s = Double(k) / 60; var n = Now(.watch); if let a { n = Now(); n.performance = Performance(a, age: s, left: seconds - s, manner: Manner(eager: 0.6, trusting: 0.7), thing: st.isEmpty ? nil : 2, other: .init(at: V3(0.3, 0, far + 1.5 * S), head: V3(0.3, 2 * S, far + 4 * S), player: true), spot: V3(-2 * S, 0, far + S)) }
            b.step(1 / 60, t, n, flat, &st); Stuff.step(&st, 1 / 60, t, bodies: b.balls, tubes: b.tubes, flat); t += 1 / 60; let ends = b.rig.hanging.map { $0.pts.last! }; if was.count == ends.count { jumps.add((zip(was, ends).map { length($0 - $1) }.max() ?? 0) / S, 0.5, String(format: "%.2f", s)) }; was = ends; if k % 6 != 3 { continue }
            // And how deep what hangs on it goes into its own trunk or its head, beyond where it sits; and how quickly its ends go.
            var own = 0.0; for h in b.rig.hanging where h.q.drawn { for k in 1..<h.pts.count where Double(k) / Double(h.pts.count - 1) > 0.45 { let q = h.pts[k]; for i in 0..<b.rig.P.N { let m = (b.rig.spine[i] + b.rig.spine[i + 1]) / 2; own = max(own, b.rig.P.r[i] * b.rig.thin[i] - length(q - m)) }; own = max(own, b.rig.P.headR - length(q - b.head)) } }; itself.add(own / S, 0.08, String(format: "%.1f", s))
            let p = Skin(b).p; var low: [Which: Double] = [:]; for (i, q) in p.enumerated() { low[which[i]] = min(low[which[i]] ?? 9, q.y) }; for (w, y) in low { l[w, default: Worst()].add(max(0, -y / S), 0.05, String(format: "%.1f", s)) }
        }
        others?(itself, jumps); return l
    }
    @Test(.enabled(if: ProcessInfo.processInfo.environment["DEEP"] != nil), arguments: unlike.map { $0.id + ($0.day == nil ? "" : " new") }) func table(_ who: String) {
        let id = who.replacingOccurrences(of: " new", with: ""), g = Grown(Body.samples.first { $0.id == id }!, day: who == id ? nil : 0, detail: 0.35); var out = ""
        for a in [nil] + Self.plays.map(Optional.some) { for (w, x) in Self.under(g, a, others: { i, j in for (n, x) in [("itself", i), ("jump", j)] { out += String(format: "GROUND|%@|%@|%@|%.1f|%.2f|%@|%.1f\n", who, a ?? "stands", n, x.deep * 100, x.share, x.when, x.deep * g.plan.S * 100) } }) { out += String(format: "GROUND|%@|%@|%@|%.1f|%.2f|%@|%.1f\n", who, a ?? "stands", w.rawValue, x.deep * 100, x.share, x.when, x.deep * g.plan.S * 100) } }; print(out, terminator: "")
    }
    /// And so it stays, in what is done most: no head in the ground, no belly, no leg, and no tail but where it is soft. In parts of somebody's own size. Standing counts as nothing: a foot has its pads in the grass.
    @Test(arguments: unlike.map { $0.id + ($0.day == nil ? "" : " new") }) func nobodyIsInTheGround(_ who: String) {
        let id = who.replacingOccurrences(of: " new", with: ""), g = Grown(Body.samples.first { $0.id == id }!, day: who == id ? nil : 0, detail: 0.35), stands = Self.under(g, nil, 2)
        for a in ["Sleep", "Cuddle", "Feed", "SnuggleUp", "LieAbout", "RunToMeet", "ComeWhenCalled", "Hop", "Push", "Investigate", "Wander", "Eat", "ComeAlong"] { for (w, x) in Self.under(g, "Action_" + a, 11) {
            let usual = stands[w]?.deep ?? 0; switch w { case .head: #expect(x.deep < 0.08, "\(who) \(a): its head is \(x.deep) in the ground after \(x.when) s"); case .trunk: #expect(x.deep < usual + 0.11, "\(who) \(a): its trunk \(x.deep), \(x.when)"); case .leg: #expect(x.deep < usual + (id == "trestle" ? 0.24 : 0.07) /* eight legs as long as a house, all folded */, "\(who) \(a): a leg \(x.deep), \(x.when)"); case .part: #expect(x.deep < usual + (id == "cobble" ? 0.5 : 0.25) /* a shell it lies on */, "\(who) \(a): a part \(x.deep), \(x.when)") }
        } }
    }
}
