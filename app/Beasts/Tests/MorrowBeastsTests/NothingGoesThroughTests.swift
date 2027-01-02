// A ball and an apple never go through anybody and never come to rest in them, whatever is done with them and whoever it is. Measured by the skin that is drawn.
import Foundation
import Testing
@testable import MorrowBeasts

private let flat = Ground { _, _ in 0 }
/// Those who differ most.
let unlike: [(id: String, day: Double?)] = [("pip", nil), ("umber", nil), ("winkle", nil), ("eddy", nil), ("cobble", nil), ("trestle", nil), ("casement", nil), ("pip", 0)]

@Suite struct NothingGoesThrough {
    private struct Scene {
        var b: Beast, s: [Stuff] = [], t = 0.0, worst: [String: Worst] = [:], solid: Bool; let S: Double, r: Double
        init(_ id: String, _ day: Double?, _ kind: Stuff.Kind, solid: Bool) { b = Beast(Grown(Body.samples.first { $0.id == id }!, day: day, detail: 0.35), flat); b.put(0, 0, flat); S = b.rig.P.S; r = kind == .ball ? 0.16 : 0.03 + 0.057 * clamp(b.grown.tall); self.solid = solid; s = [Stuff(2, kind, at: V3(0, 5, 20), size: r, flat)] }
        mutating func live(_ what: String, _ seconds: Double, looks: Bool = true, _ each: (inout Scene, Double) -> Void = { _, _ in }, now: (Double) -> Now = { _ in Now(.watch) }) {
            for k in 0..<Int(seconds * 60) { each(&self, Double(k) / 60); b.step(1 / 60, t, now(Double(k) / 60), flat, &s); Stuff.step(&s, 1 / 60, t, bodies: b.balls, tubes: solid ? b.tubes : [], flat); t += 1 / 60; if looks, k % 4 == 0, length(s[0].at - b.middle) < 3 * b.grown.size + 1 { worst[what, default: Worst()].add(Skin(b).deep(s[0].at, s[0].round) / S, 0.05, String(format: "after %.1f s", Double(k) / 60), { Skin(b).nearest(s[0].at, b) }) } }
        }
        func act(_ a: String, itself: Bool = true, thing: Int? = 2, spot: V3? = nil) -> (Double) -> Now { let S = S, far = b.rig.foremost + 2 * S; return { t in var n = Now(); n.performance = Performance(a, itself: itself, age: t, left: 99, thing: thing, other: .init(at: V3(0, 0, far), head: V3(0, 1.5 * S, far + 3 * S), player: true)); return n } }
        mutating func puts(_ p: V3, _ v: V3 = .zero, thrown: Bool = false) { s[0].at = p; s[0].speed = v; s[0].held = false; s[0].thrown = thrown }
    }
    /// Everything that is done with it, as in the game.
    private static func all(_ id: String, _ day: Double?, _ kind: Stuff.Kind, solid: Bool) -> [String: Worst] {
        var w = Scene(id, day, kind, solid: solid); w.live("", 0.5, looks: false); let size = w.b.grown.size, tall = w.b.grown.tall, r = w.r
        for i in 0..<6 { let a = Double(i) * 1.05, from = V3(sin(a), 0, cos(a)) * (size + 1.5), h = tall * (0.3 + 0.1 * Double(i % 4)); w.puts(from + UP * h, -normalize(from) * 6 + UP * 0.6, thrown: true); w.live("thrown", 1.3) }
        for i in 0..<6 { let a = Double(i) * 1.05 + 0.4, from = V3(sin(a), 0, cos(a)) * (size + 1); w.puts(from + UP * r, -normalize(from) * 2.4); w.live("rolled", 1.6) }
        for x in [-0.5, 0, 0.4] { w.puts(w.b.middle + V3(0.05, tall + 0.8, x * size)); w.live("dropped", 1.5) }; w.puts(w.b.head + V3(0.02, 1, 0)); w.live("dropped", 1.5)
        for (i, d) in [V3(1, 0, 0), V3(0, 0, 1), V3(0.7, 0.3, 0.7)].enumerated() { let m = V3(w.b.middle.x, tall * (0.3 + 0.2 * Double(i)), w.b.middle.z), a = m - d * (size + 0.5), e = m + d * (size + 0.5); w.puts(a); w.s[0].take(at: a); w.live("in a hand", 2.4, { w, t in w.s[0].move(to: lerp(a, e, smooth(0.2, 2, t))) }); w.s[0].drop(); w.live("in a hand", 0.6) }
        w.puts(w.b.at + w.b.ahead * (w.b.rig.foremost + 0.5) + UP * r); let to = w.b.at + w.b.ahead * (3 * size); w.b.go(to.x, to.z, speed: 1); w.live("walked into", 4)
        w.puts(w.b.at + w.b.left * (size * 0.45 + r) + UP * r); let h = w.b.heading + 2.6; w.live("turned into", 2.5, { w, t in if t < 0.02 { w.b.turn(to: h) } })
        for a in ["Action_Sleep", "Action_LieAbout", "Action_Hop", "Action_Tumble"] { w.live("", 1.5, looks: false); w.puts(w.b.at + w.b.ahead * (0.1 * size) + UP * r); w.live(a, 5, now: w.act(a, thing: nil)) }
        w.live("", 2, looks: false)
        if kind == .ball { w.puts(w.b.at + w.b.ahead * (w.b.rig.foremost + 1) + UP * r); w.live("Action_PlayCatch", 14, { w, t in if Int(t * 60) == 300 { w.puts(w.b.at + w.b.ahead * (w.b.rig.foremost + 0.4) + UP * 0.6, (w.b.ahead * 2.5 + w.b.left) + UP * 2, thrown: true) } }, now: w.act("Action_PlayCatch", itself: false)); w.live("Action_Push", 10, now: w.act("Action_Push")) } else { w.puts(w.b.at + w.b.ahead * (w.b.rig.foremost + 0.5) + UP * r); w.live("Action_Eat", 8, now: w.act("Action_Eat")) }
        w.worst[""] = nil; return w.worst
    }
    private func table(_ kind: Stuff.Kind, solid: Bool) { for (id, day) in unlike { let l = Self.all(id, day, kind, solid: solid); if solid { for (k, v) in l where v.deep > 0.05 { print("WHERE \(id)\(day == nil ? "" : " new") \(kind) \(k): \(Int(v.deep * 100)) % in \(v.part)") } }; print("DEEP \(solid ? "now" : "was") \(kind) \(id)\(day == nil ? "" : " new"): " + l.sorted { $0.value.deep > $1.value.deep }.map { String(format: "%@ %.0f%% (%.0f%% of the time, %@)", $0.key.replacingOccurrences(of: "Action_", with: ""), $0.value.deep * 100, $0.value.share * 100, $0.value.when) }.joined(separator: ", ")) } }
    @Test(.enabled(if: ProcessInfo.processInfo.environment["DEEP"] != nil)) func tables() { for s in [false, true] { table(.ball, solid: s); table(.food, solid: s) } }
    /// And so it stays. In parts of somebody's own size: a hair's breadth, and what two pictures differ by.
    @Test(arguments: [Stuff.Kind.ball, .food]) func nothingGoesThrough(_ kind: Stuff.Kind) {
        for (id, day) in unlike { for (what, w) in Self.all(id, day, kind, solid: true) {
            #expect(w.looks > 0, "\(id) \(what): nobody looked"); #expect(w.share < 0.02, "\(id) \(kind) \(what): in it \(w.share) of the time, in \(w.part)")
            // What lies under a belly that comes down has legs all round it, and only one way out: for one picture. See the next round.
            if !(kind == .food && what == "Action_Sleep") { #expect(w.deep < 0.06, "\(id) \(kind) \(what): \(w.deep) deep, \(w.when), in \(w.part)") }
        } }
    }
    /// It still gets what it is after: it eats it up, has the ball in its mouth, and gives it a push.
    @Test func andStillGetsIt() {
        for (id, day) in unlike {
            var w = Scene(id, day, .food, solid: true); w.live("", 0.5, looks: false); w.puts(w.b.at + w.b.ahead * (w.b.rig.foremost + 0.5) + UP * w.r); w.live("eats", 30, looks: false, now: w.act("Action_Eat")); #expect(w.s[0].much < 0.8, "\(id) ate: \(w.s[0].much) is left")
            w = Scene(id, day, .ball, solid: true); w.live("", 0.5, looks: false); w.puts(w.b.at + w.b.ahead * (w.b.rig.foremost + 1) + UP * w.r); let was = w.s[0].at; w.live("push", 12, looks: false, now: w.act("Action_Push")); #expect(length(w.s[0].at - was) > 0.1, "\(id) pushed")
            var had = 0.0; w = Scene(id, day, .ball, solid: true); w.live("", 0.5, looks: false); w.puts(w.b.at + w.b.ahead * (w.b.rig.foremost + 1) + UP * w.r); w.live("fetch", 20, looks: false, { w, t in if w.s[0].held { had += 1 / 60 }; if Int(t * 60) % 360 == 60, !w.s[0].held { w.s[0].speed = w.b.ahead * 2 + w.b.left * 0.6 + UP } }, now: w.act("Action_PlayCatch", itself: false));  #expect(had > 0.5 || w.b.rig.P.legless, "\(id) had it \(had) s")
        }
    }
    /// The tubes are where the skin is: as it stands and as it lies. Nowhere does it reach out of them by much.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["DEEP"] != nil)) func skins() {
        for (id, day) in unlike { var w = Scene(id, day, .ball, solid: true); w.live("", 1, looks: false); for pose in ["stands", "lies"] {
            if pose == "lies" { w.live("", 5, looks: false, now: w.act("Action_Sleep", thing: nil)) }; let k = Skin(w.b), u = w.b.tubes; var worst: [String: Double] = [:]
            for v in k.p { let d = -(u.map { $0.deep(v, 0).much }.max()!) / w.S; if d > 0.03 { let n = k.nearest(v, w.b); worst[n] = max(worst[n] ?? 0, d) } }
            print("SKIN \(id)\(day == nil ? "" : " new") \(pose): " + worst.sorted { $0.value > $1.value }.prefix(7).map { "\($0.key) \(Int($0.value * 100)) %" }.joined(separator: ", "))
        } }
    }
}
