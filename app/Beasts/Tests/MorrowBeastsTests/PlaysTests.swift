// Everything the game's creatures do, acted out by everybody. Whether it can be told what they do only eyes can say; here it is held that nothing
// breaks, nothing jumps, and that what the play is about really happens: the blanket gets to whom it is for.
//
//     STRANGERS=2000 swift test -Xswiftc -O --filter Plays
import Foundation
import Testing
@testable import MorrowBeasts

private let plain = Ground { _, _ in 0 }, hilly = Ground { x, z in 0.12 * sin(x * 0.9) + 0.1 * cos(z * 0.7) }
private let all = Activity.looks.keys.sorted() + Performance.idles
private let eight: [(String, Double?)] = [("pip", nil), ("eddy", nil), ("tatter", nil), ("hark", nil), ("cobble", nil), ("umber", nil), ("pip", 0), ("late3", nil)]
private func somebody(_ id: String, _ day: Double? = nil) -> Grown { Grown(Body.samples.first { $0.id == id }!, day: day, detail: 0.5) }

/// Somebody with everything round them that any play could ask for.
private struct Scene {
    var b: Beast, stuff: [Stuff] = [], S: Double, t = 0.0, r: Chance, ground: Ground, most = 0.0, worst = "", what = "", was: [V3] = [], last = ""
    init(_ g: Grown, _ ground: Ground, seed: UInt32 = 5) {
        self.ground = ground; b = Beast(g, ground); S = g.plan.S; r = Chance(seed); let s = S
        for (i, k) in Stuff.Kind.allCases.enumerated() { let a = Double(i) * 0.7, x = sin(a) * 2.5 * s, z = cos(a) * 2.5 * s; stuff.append(Stuff(i, k, at: V3(x, ground.y(x, z) + (k == .ball || k == .food ? 0.25 * s : 0), z), size: s * ([.box, .high, .nest].contains(k) ? 1.1 : k == .cloth ? 0.7 : 0.2), ground)) }
    }
    static func thing(_ a: String) -> Int { let k: Stuff.Kind = switch a { case "Action_Eat", "Action_Feed": .food; case "Action_Push", "Action_PlayCatch", "Action_ChaseTogether": .ball; case "Action_Hide": .box; case "Action_Climb", "Action_Glide": .high; case "Action_BuildNest": .nest; case "Action_ChaseOff": .quick; case "Action_Investigate": .other; default: .cloth }; return Stuff.Kind.allCases.firstIndex(of: k)! }
    /// One step. How far anything of it has gone in that is kept, in its own lengths a second.
    mutating func step(_ p: Performance?, _ dt: Double = 1 / 60, feel: Feelings = [:]) {
        var n = Now(feel: feel); n.performance = p; b.step(dt, t, n, ground, &stuff); Stuff.step(&stuff, dt, t, bodies: b.balls, ground); t += dt
        let now = b.rig.spine + [b.head] + b.rig.legs.map(\.w); if was.count == now.count { for (i, (p, q)) in zip(was, now).enumerated() { let v = length(p - q) / dt / (S + 0.3); if v > most { most = v; worst = last; what = "\(i) of \(now.count), \(p) to \(q), curl \(b.rig.v[.curl]), up \(b.performing.lift)" } } }; was = now; last = "\(p?.action ?? "nothing") stage \(b.performing.stage) after \(b.performing.s)"
    }
    func play(_ a: String, itself: Bool, age: Double, left: Double?, manner: Manner, mate: Bool, declined: Bool = false) -> Performance {
        let o = mate ? Performance.Other(at: V3(1.2 * S, 0, 2.4 * S), head: V3(1.2 * S, S, 2 * S), heading: 3, large: S) : .init(at: V3(0.5 * S, 0, 2.2 * S), head: V3(0.5 * S, 1.6 * S, 3 * S), player: true)
        return Performance(a, itself: itself, declined: declined, age: age, left: left, manner: manner, thing: Self.thing(a), other: o, spot: V3(-2 * S, 0, 3 * S), hand: itself ? nil : V3(0.1 * S, 0.8 * S, 1.1 * S))
    }
    var sound: Bool { (b.middle.x + b.middle.y + b.middle.z).isFinite && abs(b.middle.x) + abs(b.middle.z) < 60 * (S + 0.3) && b.middle.y > ground.y(b.middle.x, b.middle.z) - 0.3 * S && b.seen.bones.allSatisfy { $0.x.w.isFinite && $0.y.w.isFinite && $0.z.w.isFinite } && stuff.allSatisfy { $0.at.y.isFinite && ($0.cloth?.p.allSatisfy { $0.y.isFinite && $0.y < 8 * (S + 1) } ?? true) } }
}
private func manner(_ r: inout Chance) -> Manner { Manner(eager: r.next(), tired: r.next(), trusting: r.next(), wary: r.next(), sure: r.next(), skill: r.next(), hurt: r.next(), strong: r.next()) }

@Suite struct Plays {
    /// Each of the eight does every one of them from beginning to end, and has it done with it.
    @Test(arguments: 0..<8) func everybodyDoesEverything(_ i: Int) {
        let g = somebody(eight[i].0, eight[i].1); var r = Chance(UInt32(i + 1))
        for (n, a) in all.enumerated() { for itself in [true, false] {
            var s = Scene(g, n % 3 == 0 ? hilly : plain, seed: UInt32(n)); let m = manner(&r); for k in 0..<360 { let t = Double(k) / 30; s.step(s.play(a, itself: itself, age: t, left: 12 - t, manner: m, mate: n % 2 == 0), 1 / 30) }
            #expect(s.sound, "\(eight[i].0) \(a) \(itself)"); #expect(!s.b.performing.strange); for _ in 0..<150 { s.step(nil, 1 / 30) }; #expect(!s.b.performing.settling || s.b.wears != nil || s.b.performing.on != nil, "\(eight[i].0) goes on with \(a)")
        } }
    }
    /// Broken off at any moment and at once at something else, with any feeling: no part of it is anywhere else from one picture to the next.
    @Test(arguments: 0..<8) func brokenOff(_ i: Int) {
        let g = somebody(eight[i].0, eight[i].1); var s = Scene(g, hilly, seed: UInt32(40 + i)), r = Chance(UInt32(90 + i))
        for _ in 0..<60 {
            let a = all[min(all.count - 1, Int(r.next() * Double(all.count)))], itself = r.next() < 0.7, m = manner(&r), mate = r.next() < 0.5, long = r.next(0.2, 5), later = r.next() < 0.2 ? 30.0 : 0, nothing = r.next() < 0.15, declined = r.next() < 0.1; var f = Feelings(); f[Feeling.allCases[Int(r.next() * 21) % Feeling.allCases.count]] = r.next(); var t = 0.0
            while t < long { s.step(nothing ? nil : s.play(a, itself: itself, age: later + t, left: r.next() < 2 ? long + 3 - t : nil, manner: m, mate: mate, declined: declined), feel: f); t += 1 / 60 }
        }
        #expect(s.sound, "\(eight[i].0)"); #expect(s.most < 24, "\(eight[i].0) goes \(s.most) lengths a second in \(s.worst)"); print("at most \(eight[i].0) \(s.most) in \(s.worst): \(s.what)")
    }
    /// Strangers from the far future, each with a few acts after one another.
    @Test(arguments: 0..<((many + 7) / 8)) func anybody(_ v: Int) {
        for (i, d) in MorrowBeastsTests.strangers(valley: v).enumerated() where v * 8 + i < many {
            var s = Scene(Grown(d, day: [nil, nil, 0, 5][(v + i) % 4], detail: 0.5), v % 2 == 0 ? plain : hilly), r = Chance(UInt32(v * 8 + i + 1))
            for k in 0..<6 { let a = all[(v * 48 + i * 6 + k) % all.count], itself = (v + k) % 4 != 0, m = manner(&r); for j in 0..<90 { s.step(s.play(a, itself: itself, age: Double(j) / 30, left: 9, manner: m, mate: k % 2 == 0), 1 / 30) }; if !s.sound { Issue.record("valley \(v), \(i): \(a)"); return } }
        }
    }

    /// The one that matters most. Whoever it is, and whatever it has to hold on with: in the end the blanket lies at its owner, and it lies there too and looks at them.
    @Test(arguments: Body.samples.map(\.id).filter { many > 96 || ["pip", "eddy", "tatter", "hark", "cobble", "umber", "vesper", "late3"].contains($0) }) func theBlanketGetsThere(_ id: String) {
        for (wary, day) in [(0.0, nil), (0.9, nil), (0.3, 3)] as [(Double, Double?)] {
            let g = somebody(id, day), S = g.plan.S; var b = Beast(g, plain); b.put(0, 0, heading: 1, plain); let o = Performance.Other(at: V3(1.5 * S, 0, 2.5 * S), head: V3(1.5 * S, 1.5 * S, 3.5 * S), player: true); var stuff = [Stuff(3, .cloth, at: V3(-2.2 * S, 0, -S), size: 0.7 * S, plain)], held = 0, dropped = 0, was = false
            for k in 0..<(60 * 60) { let t = Double(k) / 60; var n = Now(feel: [.cowering: wary]); n.performance = Performance("life:Action_BringForComfort", age: t, left: 60 - t, manner: Manner(wary: wary, sure: day == nil ? 1 : 0.1), thing: 3, other: o); b.step(1 / 60, t, n, plain, &stuff); Stuff.step(&stuff, 1 / 60, t, bodies: b.balls, plain); if stuff[0].held { held += 1 }; if was && !stuff[0].held { dropped += 1 }; was = stuff[0].held }
            let c = stuff[0].cloth!.middle, d = hypot(c.x - o.at.x, c.z - o.at.z), to = atan2(o.at.x - b.at.x, o.at.z - b.at.z), me = "\(id), day \(day ?? 40), wary \(wary)"
            #expect(held > 60, "\(me) never had it"); #expect(!stuff[0].held, "\(me) still has it"); #expect(d < 1.9 * S + g.plan.L * 0.5, "\(me) left it \(d / S) lengths away"); #expect(hypot(b.at.x - o.at.x, b.at.z - o.at.z) < 2 * S + b.rig.foremost, "\(me) isn't there"); #expect(abs(angle(to - b.heading)) < 0.9 || g.plan.long, "\(me) looks elsewhere"); #expect(b.rig.v[.crouch] > 0.5, "\(me) doesn't lie"); if day == 3 { #expect(dropped >= 1) }
        }
    }
    /// The ball is pushed about, and never so far that nobody sees it any more.
    @Test(arguments: 0..<8) func theBallStays(_ i: Int) {
        let g = somebody(eight[i].0, eight[i].1), S = g.plan.S; var b = Beast(g, plain), s = [Stuff(1, .ball, at: V3(0, 0.25 * S, 1.6 * S), size: 0.25 * S, plain)], far = 0.0, rolled = 0.0
        for k in 0..<3600 { let t = Double(k) / 60; var n = Now(); n.performance = Performance("Action_Push", age: t, thing: 1); b.step(1 / 60, t, n, plain, &s); Stuff.step(&s, 1 / 60, t, plain); far = max(far, hypot(s[0].at.x, s[0].at.z) / S); rolled += length(s[0].speed) / 60 / S }; #expect(far < 5.5, "\(eight[i].0) \(far)"); #expect(rolled > 5, "\(eight[i].0) \(rolled)")
    }
    /// How it is done shows who does it.
    @Test func manners() {
        func time(_ m: Manner) -> Double { let g = somebody("pip"), S = g.plan.S; var b = Beast(g, plain), stuff = [Stuff(3, .cloth, at: V3(0, 0, 5 * S), size: 0.6 * S, plain)]; for k in 0..<3600 { let t = Double(k) / 60; var n = Now(); n.performance = Performance("Action_BringForComfort", age: t, manner: m, thing: 3, other: .init(at: V3(5 * S, 0, 0), head: V3(5 * S, S, 0), player: true)); b.step(1 / 60, t, n, plain, &stuff); if b.performing.stage == 8 { return t } }; return 60 }
        let usual = time(Manner()), eager = time(Manner(eager: 1)), tired = time(Manner(eager: 0.3, tired: 1)), wary = time(Manner(wary: 0.9)), new = time(Manner(sure: 0.1)), hurt = time(Manner(hurt: 1)); #expect(eager < usual && usual < tired && usual < wary && usual < new && usual < hurt); #expect(hurt < 60); print("seconds the blanket takes, eager, as usual, tired, wary, new at it, hurt: \([eager, usual, tired, wary, new, hurt])")
        var c = Components(); c.hatched = 0; c.traits = ["life:Trait_Tumbling": 0.9, "life:Trait_MuscleStrength": 0.7]; c.states = ["life:State_Tiredness": 1, "life:State_Injury": 1]; let m = c.manner(for: "life:Action_Tumble", at: 3 * 86400); #expect(m.skill == 0.9 && m.strong == 0.7 && m.tired == 1 && m.hurt == 1 && m.sure < 0.3 && c.manner(for: "Action_Tumble", at: 30 * 86400).sure == 1); #expect(c.manner(for: "Action_Cuddle", at: 0, trust: 0).wary > 0.6 && c.manner(for: "Action_Cuddle", at: 0, trust: 1).wary == 0)
        let n = Now(c, acting: Activity("life:Action_Tumble", from: 10, to: 20), at: 14); #expect(n.performance?.action == "Action_Tumble" && n.performance?.age == 4 && n.performance?.left == 6)
    }
    /// Who has done something and does nothing now comes to the web version's numbers again.
    @Test func afterwards() {
        let g = somebody("pip"); var a = Beast(g, plain), none: [Stuff] = [], b = Beast(g, plain); for k in 0..<1200 { let t = Double(k) / 60; var n = Now(); if k < 300 { n.performance = Performance("Action_Praise", itself: false, age: t) }; a.step(1 / 60, t, n, plain, &none); b.step(1 / 60, t, Now(), plain) }; #expect(!a.performing.settling); #expect(abs(a.head.y - b.head.y) < 0.02 * g.plan.S); #expect(a.rig.v[.crouch] - b.rig.v[.crouch] < 0.01)
    }
    /// Cloth keeps its size, stays above the ground, and comes to rest.
    @Test func cloth() {
        var s = [Stuff(1, .cloth, at: V3(0, 1, 0), size: 0.5, hilly)]; s[0].cloth!.spread(over: V3(0, 1, 0), along: AHEAD, high: 0, 1); for k in 0..<600 { Stuff.step(&s, 1 / 60, Double(k) / 60, bodies: [SIMD4(0, 0.2, 0, 0.25)], hilly) }; let c = s[0].cloth!, n = Cloth.n
        for k in c.p.indices { #expect(c.p[k].y >= hilly.y(c.p[k].x, c.p[k].z) - 1e-6); if k % n < n - 1 { let l = length(c.p[k] - c.p[k + 1]); #expect(l < c.d * 1.35) } }; let was = c.p; for _ in 0..<30 { Stuff.step(&s, 1 / 60, 20, bodies: [SIMD4(0, 0.2, 0, 0.25)], hilly) }; #expect(zip(was, s[0].cloth!.p).allSatisfy { length($0 - $1) < 0.02 }); #expect(c.corners.count == n * n && Cloth.marks.count == n * n && Cloth.indices.max()! < UInt32(n * n) && MemoryLayout<Seen.Place>.stride == 24)
    }
}
