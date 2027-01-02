// The blanket, on everybody, in everything they do with it: what one sees of it as a mistake, in numbers. The pictures are small ones without any color, from three sides: what
// of a body is nearest to us, and whether cloth lies inside of it there. Then that came through the cloth.
import Foundation
import Testing
@testable import MorrowBeasts

private let flat = Ground { _, _ in 0 }

/// What one sees of somebody and their blanket from one side.
struct Look3 {
    static let n = 110
    /// How many pixels there are of cloth, and how many where a body sticks through it.
    var cloth = 0, through = 0, where_ = [Int: Int]()
    init(_ b: Beast, _ c: Cloth, _ free: [Bool], turned: Double, up: Double, _ ground: Ground) {
        let n = Self.n, g = b.grown, P = g.plan, size = max(g.size, P.R * 2.2) * 2.6, w = V3(sin(turned) * cos(up), sin(up), cos(turned) * cos(up)), x = normalize(cross(UP, w)), y = cross(w, x), mid = b.middle; var first = [Double](repeating: -1e9, count: n * n), last = first, sheet = [[Double]](repeating: [], count: n * n), whose = [Int](repeating: -1, count: n * n)
        func see(_ p: V3) -> V3 { let d = p - mid; return V3((dot(d, x) / size + 0.5) * Double(n), (dot(d, y) / size + 0.5) * Double(n), dot(d, w)) }
        func fill(_ A: V3, _ B: V3, _ C: V3, _ f: (Int, Double) -> Void) {
            let area = (B.x - A.x) * (C.y - A.y) - (B.y - A.y) * (C.x - A.x); if abs(area) < 1e-9 { return }; let x0 = max(0, Int(min(A.x, B.x, C.x))), x1 = min(n - 1, Int(max(A.x, B.x, C.x))), y0 = max(0, Int(min(A.y, B.y, C.y))), y1 = min(n - 1, Int(max(A.y, B.y, C.y))); if x0 > x1 || y0 > y1 { return }
            for j in y0...y1 { for i in x0...x1 { let px = Double(i) + 0.5, py = Double(j) + 0.5, u = ((B.x - px) * (C.y - py) - (B.y - py) * (C.x - px)) / area, v = ((C.x - px) * (A.y - py) - (C.y - py) * (A.x - px)) / area; if u >= 0, v >= 0, u + v <= 1 { f(j * n + i, A.z * u + B.z * v + C.z * (1 - u - v)) } } }
        }
        // The body as it is drawn: its skin over its bones. What comes first, and behind that where it ends again.
        let s = b.seen.bones, pts = g.solid.corners.map { c -> V3 in var at = V3.zero; for k in 0..<4 where c.weights[k] > 0 { let r = s[Int(c.bones[k])], m = Double(c.weights[k]); at += V3(Double(r.x.x * c.x + r.x.y * c.y + r.x.z * c.z + r.x.w), Double(r.y.x * c.x + r.y.y * c.y + r.y.z * c.z + r.y.w), Double(r.z.x * c.x + r.z.y * c.y + r.z.z * c.z + r.z.w)) * m }; return see(at) }, ix = g.solid.indices
        for pass in 0..<2 { for t in stride(from: 0, to: ix.count, by: 3) { let a = Int(ix[t]), b = Int(ix[t + 1]), c = Int(ix[t + 2]), who = Int(g.solid.corners[a].piece); if pass == 1 && free[who] { continue }; fill(pts[a], pts[b], pts[c]) { k, z in if pass == 0 { if z > first[k] { first[k] = z; whose[k] = who } } else if z < first[k] - 1e-6, z > last[k] || last[k] > first[k] { last[k] = z } } } }
        if let h = b.hair { let q = b.seen.hair.map { see(V3(Double($0.x), Double($0.y), Double($0.z))) }, m = h.n * 2; for l in 0..<h.locks.count where h.locks[l].node != nil && h.locks[l].node! < P.NT { for k in 0..<(h.n - 1) { let a = l * m + k * 2; for (i, j, e) in [(a, a + 1, a + 2), (a + 1, a + 3, a + 2)] { fill(q[i], q[j], q[e]) { k, z in if z > first[k] { first[k] = z; whose[k] = -2; if last[k] < -1e8 { last[k] = z - 0.3 * P.R } } } } } } }
        let p = c.corners.map { see(V3(Double($0.x), Double($0.y), Double($0.z))) }, cx = Cloth.indices; for t in stride(from: 0, to: cx.count, by: 3) where !(0..<3).allSatisfy({ let q = c.p[Int(cx[t + $0])]; return q.y - ground.y(q.x, q.z) < 0.05 * P.S + 0.012 }) { /* what lies flat on the ground is stood on */ fill(p[Int(cx[t])], p[Int(cx[t + 1])], p[Int(cx[t + 2])]) { k, z in sheet[k].append(z) } }
        for k in 0..<(n * n) where !sheet[k].isEmpty {
            let top = sheet[k].max()!; if top > first[k] { cloth += 1; continue }; if whose[k] >= 0 && free[whose[k]] { continue }
            // It is the body that one sees. Is there cloth within it, just below its skin?
            if sheet[k].contains(where: { $0 < first[k] - 0.006 * P.S && $0 > max(last[k], first[k] - 0.5 * P.R) }) { through += 1; where_[whose[k], default: 0] += 1 }
        }
    }
    /// What of somebody may stick out: its head with all that is on it, tails, limbs that rise beside its back, eyes, and feet.
    static func free(_ g: Grown) -> [Bool] {
        let P = g.plan; var head = [Int: (Double, Double)](), bones = [Int: Set<Int>](), loose = Set<Int>(); let slits = Cape.through(g)
        for c in g.solid.corners { let k = Int(c.piece), (h, m) = head[k] ?? (0, 0); head[k] = (h + Double(c.head), m + 1); for j in 0..<4 where c.weights[j] > 0.5 { bones[k, default: []].insert(Int(c.bones[j])) } }
        for i in P.parts { let q = P.pool[i], looks = P.eyes.contains { e in e.part == i || P.pool[e.part].host == i }; if q.tail || q.limb || q.region != .back || looks || slits.contains(i) { loose.formUnion(q.bones) } }; for l in P.legs { loose.formUnion(l.arch ? l.bones : Array(l.bones.dropFirst())) }
        return g.pieces.indices.map { i in let (h, m) = head[i] ?? (0, 1); return h / m > 0.9 || !(bones[i] ?? []).isDisjoint(with: loose) }
    }
}

/// Somebody gets a blanket of the size the game has, and lives with it. Every quarter of a second one looks at both.
struct Wrapped {
    var b: Beast, s: [Stuff], t = 0.0, worst = 0.0, sum = 0.0, looks = 0, low = 0.0, leap = 0.0, when = "", was: [V3] = [], ground: Ground, free: [Bool]
    init(_ g: Grown, _ ground: Ground = flat) { b = Beast(g, ground); self.ground = ground; free = Look3.free(g); b.put(0, 0, ground); let S = g.plan.S; s = [Stuff(1, .cloth, at: V3(0.6 * S, ground.y(0.6 * S, S), 1.2 * S + 0.5), size: 0.5, ground)] }
    mutating func live(_ what: String, _ seconds: Double, look: Bool = true, _ now: (Double) -> Now) {
        for k in 0..<Int(seconds * 60) {
            b.step(1 / 60, t, now(Double(k) / 60), ground, &s); Stuff.step(&s, 1 / 60, t, bodies: b.balls, ground); t += 1 / 60; let c = s[0].cloth!
            if !was.isEmpty { leap = max(leap, zip(was, c.p).map { length($0 - $1) }.max()! * 60 / b.grown.plan.S) }; was = c.p
            for p in c.p { low = max(low, ground.y(p.x, p.z) - p.y) }; if !look || k % 15 != 0 { continue }
            for (a, up) in [(0.5, 0.35), (1.9, 0.3), (-2.4, 0.5)] { let l = Look3(b, c, free, turned: b.heading + a, up: up, ground); if l.cloth + l.through < 60 { continue }; let x = Double(l.through) / Double(l.cloth + l.through); sum += x; looks += 1; if x > worst { worst = x; when = "\(what) after \(Double(k) / 60) s from \(a): \(l.where_)" } }
        }
    }
    mutating func wrap() { b.wrap(in: 1, &s) }
    var usual: Double { looks == 0 ? 0 : sum / Double(looks) }
}
private func act(_ a: String, itself: Bool = true, thing: Int? = nil, _ S: Double, feel: Feelings = [:], left: Double? = nil) -> (Double) -> Now { { t in var n = Now(feel: feel); n.performance = Performance(a, itself: itself, age: t, left: left.map { $0 - t }, thing: thing, other: .init(at: V3(0.4 * S, 0, 3 * S), head: V3(0.4 * S, 1.8 * S, 4 * S), player: true), hand: V3(0, 0.9 * S, 1.2 * S)); return n } }
/// Everything that somebody does in a blanket.
let inABlanket: [(String, @Sendable (inout Wrapped) -> Void)] = [
    ("put round", { w in let S = w.b.rig.P.S; w.live("put round", 4, act("Action_WrapUp", itself: false, thing: 1, S)) }),
    ("lies", { w in let S = w.b.rig.P.S; w.live("lies", 6, act("Action_WrapUp", itself: false, thing: 1, S, left: 90)) }),
    ("stands", { w in w.live("stands", 3) { _ in Now(.watch) } }),
    ("walks", { w in let S = w.b.rig.P.S; w.b.go(3 * S, 5 * S, speed: 0.8); w.live("walks", 5) { _ in Now() } }),
    ("sits", { w in let S = w.b.rig.P.S, at = w.b.at; w.live("sits", 12) { _ in var n = Now(); n.you = at + V3(0, 1.5 * S, 5 * S); n.temper = Temper(bold: 0.5, lively: 0, trusting: 0.7); return n } }),
    ("eats", { w in let S = w.b.rig.P.S; w.live("eats", 6, act("Action_Eat", S)) }),
    ("sleeps", { w in let S = w.b.rig.P.S; w.live("sleeps", 9, act("Action_Sleep", S, left: 999)) }),
    ("is afraid", { w in let S = w.b.rig.P.S; w.live("is afraid", 5, act("Action_SeekShelter", S, feel: [.cowering: 0.9])) }),
]
private let ages: [Double?] = [0, 3, nil, 110]
/// All of them take long without optimizing. `STRANGERS=200 swift test -Xswiftc -O` looks at everybody.
private let everybody = Body.samples.map(\.id).filter { many > 96 || ["pip", "eddy", "tatter", "cobble", "umber", "lull", "winkle"].contains($0) }

/// Something on its back stands off from that like a roof.
private func hasPlates(_ b: Beast) -> Bool { b.shell > 0 || b.rig.P.pool[b.rig.P.parts].contains { $0.region == .back && $0.way == .cover && $0.drawn && $0.len > 0.5 * b.rig.P.R } }

@Suite struct Blanket {
    /// Nothing comes through it, on nobody, in nothing they do; it doesn't go into the ground, and doesn't leap from one picture to the next.
    @Test(arguments: everybody) func nothingComesThrough(_ id: String) {
        let body = Body.samples.first { $0.id == id }!
        for d in many > 96 ? ages : [0, nil] {
            var w = Wrapped(Grown(body, day: d, detail: 0.5)); for (n, f) in inABlanket { f(&w); #expect(w.b.wears == 1, "\(id) has lost it: \(n)") }; let wears = (w.worst, w.usual, w.when)
            // And off.
            let S = w.b.rig.P.S; w.live("shakes it off", 4, act("Action_Hop", S)); #expect(w.b.wears == nil && !w.s[0].held, "\(id) still has it on")
            print("at most blanket \(id) \(d.map { "day \(Int($0))" } ?? "grown"): \(Int(wears.0 * 1000)) \(Int(wears.1 * 1000)) per mille; all \(Int(w.worst * 1000)), \(w.when); leaps \(w.leap.rounded())")
            // Whoever has plates has them a little way out from under its edge: there that lies on them, and this takes it for a mistake.
            let plates = hasPlates(w.b); #expect(wears.1 < (plates ? 0.07 : 0.02) && wears.0 < (plates ? 0.35 : 0.1), "\(id) \(d ?? -1): \(wears)"); #expect(w.worst < (plates ? 0.35 : 0.2), "\(id) \(d ?? -1): \(w.when)"); #expect(w.low < 0.001)
        }
    }
    /// It fetches it, drags it along, and lies down on it: while that is a cloth that nobody has on, its legs and its belly don't come through either, as far as one sees.
    @Test(arguments: everybody) func whileItIsCarried(_ id: String) {
        var w = Wrapped(Grown(Body.samples.first { $0.id == id }!, detail: 0.5)); let S = w.b.rig.P.S; w.s[0] = Stuff(1, .cloth, at: V3(-1.6 * S - 0.4, 0, 1.2 * S), size: 0.5, flat); w.live("brings it", 20, act("Action_BringForComfort", thing: 1, S)); print("at most blanket \(id) grown: \(Int(w.worst * 1000)) \(Int(w.usual * 1000)) per mille; all \(Int(w.worst * 1000)), \(w.when); leaps \(w.leap.rounded())")
        #expect(w.usual < 0.07 && w.worst < 0.4, "\(id): \(w.usual) \(w.worst) \(w.when)"); #expect(w.low < 0.001)
    }
    /// A finger takes it at a corner, lifts it over somebody, and lets go: they have it on. It takes a corner again and pulls: it slides off after the finger, and nobody has it on. And it never tears.
    @Test(arguments: everybody) func aFinger(_ id: String) {
        for d in [nil, 0] as [Double?] {
            var w = Wrapped(Grown(Body.samples.first { $0.id == id }!, day: d, detail: 0.5)); let P = w.b.rig.P, S = P.S, idle: (Double) -> Now = { _ in Now(.watch) }; w.live("waits", 0.5, look: false, idle); let mid = w.b.middle, c0 = w.s[0].cloth!, size = c0.d * Double(Cloth.n - 1), high = w.b.highest + size * 1.1
            w.s[0].take(at: c0.p[0]); let a = c0.p[0]; func go(_ p: V3, _ q: V3, _ seconds: Double, look: Bool = true, _ what: String) { for k in 0..<Int(seconds * 60) { w.s[0].move(to: lerp(p, q, smooth(0, 1, Double(k) / 60 / seconds))); w.live(what, 1.0 / 60 + 1e-9, look: look && k % 10 == 0, idle) } }
            let over = V3(mid.x + 0.3 * size, high, mid.z - 0.2 * size); go(a, V3(a.x, high, a.z), 1.2, "lifted"); go(V3(a.x, high, a.z), over, 1.4, "carried over them"); w.live("hangs", 0.3, idle)
            #expect(w.s[0].cloth!.p.allSatisfy { length($0 - w.s[0].cloth!.middle) < size * 1.3 }, "\(id): it has torn"); w.s[0].drop(); w.live("let go", 2.5, idle); let on = w.b.wears == 1
            // Whoever is thin or high up may have it fall beside them. Then it is put on.
            if !on { w.live("put round", 3, act("Action_WrapUp", itself: false, thing: 1, S)) }; #expect(w.b.wears == 1, "\(id) has no blanket")
            let corner = w.s[0].cloth!.p[0], out = V3(corner.x - mid.x, 0, corner.z - mid.z), way = length(out) > 1e-3 ? normalize(out) : V3(1, 0, 0), from = corner; w.s[0].take(at: corner); go(from, from + way * (P.R * 3 + S) + UP * (0.5 * S), 1.3, "pulled off"); #expect(w.b.wears == nil, "\(id) \(d ?? -1) still has it on"); go(w.s[0].finger!, w.s[0].finger! + way * S, 0.6, "taken away"); w.s[0].drop(); w.live("lies there", 1.5, idle); #expect(!w.s[0].held && w.b.wears == nil)
            print("at most blanket \(id) \(d == nil ? "grown" : "day 0"): \(Int(w.worst * 1000)) \(Int(w.usual * 1000)) per mille; all \(Int(w.worst * 1000)), \(on ? "" : "beside! ")\(w.when); leaps \(w.leap.rounded())"); #expect(w.worst < (hasPlates(w.b) ? 0.9 : 0.2) && w.usual < (hasPlates(w.b) ? 0.07 : 0.04), "\(id) \(d ?? -1): \(w.usual) \(w.worst) \(w.when)")
        }
    }
    /// Nobody has it on for ever. Whoever has something to do shakes it off first, and then does that. Who does nothing has had enough after some minutes. Who sleeps or is afraid keeps it, for as long as that lasts.
    @Test func nobodyIsStuckInIt() {
        func wrapped(_ id: String) -> Wrapped { var w = Wrapped(Grown(Body.samples.first { $0.id == id }!, detail: 0.5)); let S = w.b.rig.P.S; w.live("", 8, look: false, act("Action_WrapUp", itself: false, thing: 1, S)); return w }
        for id in many > 96 ? ["pip", "umber", "cobble", "eddy", "lull", "tatter"] : ["umber"] {
            var w = wrapped(id); let S = w.b.rig.P.S; #expect(w.b.wears == 1); w.live("", 1, look: false, act("Action_Romp", S)); #expect(w.b.performing.s < 0.75, "\(id) plays in it: \(w.b.performing.s)"); w.live("", 2, look: false, act("Action_Romp", S)); #expect(w.b.wears == nil, "\(id) plays in it"); let lies = w.s[0].cloth!.p; #expect(!w.s[0].held && lies.allSatisfy { $0.y < 1.3 * S }, "\(id): \(lies.map(\.y).max()! / S)")
            for idles in [true, false] { var w = wrapped(id), off = 0.0; for k in 0..<1800 where off == 0 { w.live("", 1, look: false) { _ in var n = Now(); if idles { n.you = V3(0, S, 5 * S); n.temper = Temper() }; return n }; if w.b.wears == nil { off = Double(k) } }; #expect(off > 60 && off < 500, "\(id) has it on for \(off) s") }
        }
        var w = wrapped("pip"); let S = w.b.rig.P.S; w.live("", 1200, look: false, act("Action_Sleep", S, left: 9999)); #expect(w.b.wears == 1, "it has lost it in its sleep"); w.live("", 60, look: false) { _ in Now() }; #expect(w.b.wears == nil, "it has slept, and still has it on")
        // And a finger takes it off at any time, also by asking for that alone.
        var v = wrapped("umber"); v.b.unwrap(toward: v.b.middle + V3(5, 0, 0)); v.live("", 1.2, look: false) { _ in Now() }; #expect(v.b.wears == nil && v.s[0].at.x > v.b.middle.x)
    }
    /// A ray through a finger finds it, and one beside it doesn't.
    @Test func aRayFindsIt() {
        var w = Wrapped(Grown(Body.samples.first { $0.id == "umber" }!, detail: 0.5)); w.live("", 5, look: false, act("Action_WrapUp", itself: false, thing: 1, 1)); let c = w.s[0].cloth!.p, n = Cloth.n, off = V3(0, 4, 3), way = -off / length(off)
        // In the middle of a triangle, on an edge, and through the corners themselves, where four or more meet. Something of it may lie before that, and never behind.
        for k in [n * n / 2, n + 1, n * 3 + 7] { for at in [(c[k] + c[k + n] + c[k + 1]) / 3, (c[k] + c[k + 1]) / 2, c[k]] { let d = w.s[0].hit(from: at + off, along: way); #expect(d != nil && d! < length(off) + 1e-6, "\(k): \(String(describing: d))") } }
        #expect(w.s[0].hit(from: w.s[0].at + off, along: V3(0, 1, 0)) == nil && w.s[0].hit(from: w.s[0].at + off + V3(9, 0, 0), along: way) == nil)
    }
    /// Its life says that it gets out of it. Then it does, also if that says at the same moment that it still has it on; and looks at what lies there.
    @Test func itGetsOutOfIt() { var w = Wrapped(Grown(Body.samples.first { $0.id == "pip" }!, detail: 0.5)); let S = w.b.rig.P.S; w.wrap(); w.live("", 1, look: false) { _ in Now() }; #expect(w.b.wears == 1); w.live("", 1.5, look: false) { t in var n = act("Action_PutOff", thing: 1, S)(t); n.wrapped = true; return n }; #expect(w.b.wears == nil && !w.s[0].held) }
    /// The same for those who come of these after many generations, and where the ground goes up and down.
    @Test(arguments: 0..<(many > 96 ? 12 : 2)) func lateOnesAndHills(_ i: Int) {
        let hilly = Ground { x, z in 0.09 * sin(x * 1.7) + 0.06 * cos(z * 2.3 + 1) }, g = Grown(strangers(valley: 77 + i / 6)[i % 6], detail: 0.5); var w = Wrapped(g, hilly); for (n, f) in inABlanket { f(&w); #expect(w.b.wears == 1, "\(i) has lost it: \(n)") }; let S = w.b.rig.P.S; w.live("shakes it off", 4, act("Action_Hop", S)); #expect(w.b.wears == nil)
        print("at most blanket late \(i): \(Int(w.worst * 1000)) \(Int(w.usual * 1000)) per mille; all \(Int(w.worst * 1000)), \(w.when); leaps \(w.leap.rounded())"); #expect(w.worst < 0.35 && w.usual < 0.05, "\(i): \(w.usual) \(w.worst) \(w.when)"); #expect(w.low < 0.001)
    }
    /// A game that knows by its rules who is wrapped up says so: then it keeps it on, whatever it does, and puts it off once that ends, also in its sleep.
    @Test func asLongAsItsLifeSays() {
        for asleep in [false, true] {
            var w = Wrapped(Grown(Body.samples.first { $0.id == "pip" }!, detail: 0.5)); let S = w.b.rig.P.S; w.wrap(); func live(_ says: Bool, _ a: String, _ seconds: Double) { w.live("", seconds, look: false) { t in var n = act(a, S, left: 9999)(t); n.wrapped = says; return n } }
            live(true, "Action_Hop", 30); #expect(w.b.wears == 1); live(true, "Action_Sleep", 900); #expect(w.b.wears == 1); live(false, asleep ? "Action_Sleep" : "Action_Romp", 4); #expect(w.b.wears == nil && !w.s[0].held)
        }
    }
}
