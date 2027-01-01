// Bodies that nobody has chosen: many valleys, each from founders drawn by chance, 8 or 20 generations on. Every one of them is made and lives
// through every feeling, sleeping, jumping, drinking, being young and being old. Nobody may fall over, and no number may be none.
//
// All 2,000 of them take minutes without optimization. So an ordinary run meets 96, and this meets them all:
//     STRANGERS=2000 swift test -c release -Xswiftc -enable-testing --filter Strangers
import Foundation
import Testing
@testable import MorrowBeasts

/// Everybody that was thought up, and not who came of them.
let founders = Array(Body.samples.prefix { !["pip", "tansy"].contains($0.id) })
let many = ProcessInfo.processInfo.environment["STRANGERS"].flatMap(Int.init) ?? 96

struct NoNumber: Error, CustomStringConvertible { let description: String }

/// Who lives in this valley after so many generations.
func strangers(valley v: Int) -> [Body] {
    var rand = Chance(77 &+ UInt32(v) &* 7919), ids: [Int] = []; for _ in 0..<6 { let i = Int(rand.next() * Double(founders.count)); if !ids.contains(i) { ids.append(i) } }; if ids.count < 2 { ids.append((ids[0] + 1) % founders.count) }
    return valley(ids.map { genome(founders[$0]) }, generations: v % 2 == 0 ? 8 : 20, many: 8, "stranger \(v)").map(show)
}

/// Lives a little: each act for a moment, at a coarse step.
func live(_ data: Body, day: Double?, detail: Double) throws {
    let ground = Ground(y: { 0.1 * sin($0) * cos($1) }, water: { _, _ in 0.02 }), g = Grown(data, day: day, detail: detail); var b = Beast(g, ground, seed: 3), t = 0.0; let eye = V3(2, 1.5, 6), nose = V3(0.4, 0.05, 0.6)
    func fine(_ v: Float...) -> Bool { v.allSatisfy(\.isFinite) }; func fine(_ v: F4) -> Bool { v.x.isFinite && v.y.isFinite && v.z.isFinite && v.w.isFinite }
    for m in [g.solid] + (g.clear.map { [$0] } ?? []) {
        for c in m.corners where !fine(c.x, c.y, c.z, c.along, c.nx, c.ny, c.nz, c.around, c.head) || !fine(c.weights) || Int(c.piece) >= g.pieces.count || Int(c.bones.max()) >= g.plan.bones { throw NoNumber(description: "a corner of its mesh") }
        if m.indices.contains(where: { Int($0) >= m.corners.count }) { throw NoNumber(description: "a triangle of its mesh") }
    }
    func run(_ what: String, _ seconds: Double = 0.4, _ doing: Doing? = nil, _ feel: Feelings = [:], nose: V3? = nil) throws {
        for _ in 0..<Int(seconds * 20) { t += 0.05; b.step(0.05, t, Now(doing, age: t * 3, feel: feel, see: eye, nose: nose, wind: [0.3, 0.1]), ground); if !(b.middle.x + b.middle.y + b.middle.z).isFinite { throw NoNumber(description: what + ": its place") } }
        let s = b.seen; for r in s.bones where !fine(r.x) || !fine(r.y) || !fine(r.z) { throw NoNumber(description: what + ": a bone") }; for p in s.hair + s.webs + s.clearWebs where !fine(p.x, p.y, p.z, p.nx, p.ny, p.nz) { throw NoNumber(description: what + ": hair or web") }
        for e in s.eyes where !fine(e.x) || !fine(e.y) || !fine(e.z) || !fine(e.at) || !fine(e.lid) || !fine(e.gaze) { throw NoNumber(description: what + ": an eye") }; for p in s.puffs where !fine(p) { throw NoNumber(description: what + ": a puff") }
        if !fine(s.skin.wound.x) || !fine(s.skin.wound.y) || !fine(s.skin.wound.z) || !fine(s.skin.mouth.y, s.skin.mouth.z) { throw NoNumber(description: what + ": its skin") }
        let size = Double(g.size) + Double(g.plan.L) * 4 + 30; if s.bones.contains(where: { abs(Double($0.y.w)) > size * 4 }) { throw NoNumber(description: what + ": a bone is far off") }
    }
    try run("nothing"); for f in Feeling.allCases { try run("\(f)", 0.4, nil, [f: 1]) }; for d in Doing.allCases { try run("\(d)", 0.4, d, nose: [.drink, .graze, .nuzzle, .sniff].contains(d) ? nose : nil) }
    b.go(2, 2); try run("walking", 1); b.touch(); try run("touched")
}

@Suite struct Strangers {
    /// Breeding itself comes to the web version's numbers, so that these are strangers of the same kind.
    @Test func breeding() {
        func check(_ d: Body, _ w: J, _ n: String) {
            same([d.size, d.coat, d.leaning], [w["size"].v, w["coat"].v, w["body"]["leaning"].v], n); for (k, v) in w["body"].row where k != "leaning" { same(d.levels[Body.Channel(rawValue: k)!] ?? .nan, v, "\(n) \(k)") }; #expect(d.parts.map(\.id) == w["parts"].list.map { $0[0].text! })
            for (p, v) in zip(d.parts, w["parts"].list) { #expect(p.on == v[1].text && p.way?.rawValue == v[6].text, "\(p.id)"); same([p.along, p.around, p.levels[.length] ?? 0, p.levels[.width] ?? 0], [v[2].v, v[3].v, v[4].v, v[5].v], "\(n) \(p.id)") }
        }
        same([Words("a").draw, Words("whisk", "first", "which", "Back").draw, Words("3", "x", "0").draw], steps["tools"]["draw"].l, "draw")
        func g(_ id: String) -> Genome { genome(founders.first { $0.id == id }!) }; let w = steps["breeding"]; check(show(child(g("whisk"), g("vesper"), "whisk and vesper, 658.1")), w["child of Whisk and Vesper, \"whisk and vesper, 658.1\""], "child"); check(show(founded("first 0")), w["founded \"first 0\""], "founded")
        #expect(founders.count == 34)
    }
    /// All of the web version's own at five ages, and all strangers.
    @Test(arguments: Body.samples.map(\.id)) func ours(_ id: String) throws { for (i, day) in ([nil, 0, 4, 9, 116] as [Double?]).enumerated() { try live(Body.samples.first { $0.id == id }!, day: day, detail: i % 2 == 1 ? 1 : 0.5) } }
    @Test(arguments: 0..<((many + 7) / 8)) func strangers(_ v: Int) throws {
        for (i, d) in MorrowBeastsTests.strangers(valley: v).enumerated() where v * 8 + i < many { do { try live(d, day: ([nil, nil, 0, 5] as [Double?])[(v + i) % 4], detail: i % 2 == 1 ? 1 : 0.5) } catch { Issue.record("valley \(v), \(i): \(error)") } }
    }
    /// Triangles run counter-clockwise seen from outside, but for the inside of the shell that a newborn wears. A renderer turns normals round where it sees a back.
    @Test(arguments: cases) func whichWayTrianglesRun(_ c: Case) {
        let g = grown(c); for m in [g.solid] + (g.clear.map { [$0] } ?? []) {
            var out = 0.0, all = 0.0; for i in Swift.stride(from: 0, to: m.indices.count, by: 3) { let t = (0..<3).map { m.corners[Int(m.indices[i + $0])] }, piece = g.pieces[Int(t[0].piece)]; if piece.what == 1 && piece.kind == Marks.spots && piece.much == 0 { continue }; let p = t.map { V3(Double($0.x), Double($0.y), Double($0.z)) }, n = t.reduce(V3.zero) { $0 + V3(Double($1.nx), Double($1.ny), Double($1.nz)) }, f = cross(p[1] - p[0], p[2] - p[0]); all += length(f); if dot(f, n) >= 0 { out += length(f) } }
            #expect(out / all > 0.999, "\(out / all)")
        }
    }
}

/// How long it takes, on one processor:  TIMES=1 swift test -c release -Xswiftc -enable-testing --filter Times
@Suite(.enabled(if: ProcessInfo.processInfo.environment["TIMES"] != nil), .serialized) struct Times {
    private func ms(_ times: Int = 5, _ f: () -> Void) -> Double { let c = ContinuousClock(); return (0..<times).map { _ in Double(c.measure(f).components.attoseconds) / 1e15 }.sorted()[times / 2] }
    private func row(_ what: String, _ b: Body, _ day: Double?) -> Double {
        var g = Grown(b, day: day); let t = ms { g = Grown(b, day: day) }, half = ms { _ = Grown(b, day: day, detail: 0.5) }; var beast = Beast(g, bumpy), n = 0.0
        let frame = ms(300) { n += 1 / 60; beast.step(1 / 60, n, Now(.watch, age: n, feel: [.hunger: 0.5], see: V3(2, 1, 6), wind: [0.3, 0.1]), bumpy) }
        func f(_ x: Double) -> String { String(format: "%7.2f", x) }
        print("\(f(t)) ms to grow, \(f(half)) ms for company, \(f(frame)) ms a picture, \(g.triangles) triangles, \(g.solid.corners.count + (g.clear?.corners.count ?? 0)) corners, \(g.plan.bones) bones, \(g.pieces.count) pieces, \(g.look.eyes.count) eyes, \(beast.hair?.locks.count ?? 0) locks: \(what)"); return t
    }
    /// Acting, and a blanket.
    @Test func acting() {
        for id in ["pip", "eddy", "umber"] {
            let g = Grown(Body.samples.first { $0.id == id }!), flat = Ground { _, _ in 0 }; var b = Beast(g, flat), s = [Stuff(1, .cloth, at: V3(1, 0, 1), size: 0.4, flat)], t = 0.0
            func one(_ act: Bool) { t += 1 / 60; var n = Now(); if act { n.performance = Performance("Action_BringForComfort", age: t.truncatingRemainder(dividingBy: 12), thing: 1, other: .init(at: V3(-1, 0, 2), head: V3(-1, 1, 3), player: true)) }; b.step(1 / 60, t, n, flat, &s) }
            let old = ms(301) { one(false) }, new = ms(301) { one(true) }, cloth = ms(301) { Stuff.step(&s, 1 / 60, t, bodies: b.balls, flat) }; print("ms a step of \(id): \(old), acting \(new), its blanket \(cloth)")
        }
    }
    @Test func growing() {
        for id in ["pip", "cobble", "umber", "shingle"] { let b = Body.samples.first { $0.id == id }!; _ = row("\(id), newborn", b, 0); _ = row("\(id), grown", b, nil) }
        for (what, day) in [("newborn", 0), ("grown", nil)] as [(String, Double?)] { let t = Body.samples.map { b in ms(3) { _ = Grown(b, day: day) } }.sorted(); print("all 42, \(what): \(t[21]) ms in the middle, \(t[41]) ms at most") }
        var most: (Int, Body)?, bones = 0, pieces = 0, corners = 0, eyes = 0, hair = 0, webs = 0; for v in 0..<(many / 8) { for d in strangers(valley: v) { let g = Grown(d); if g.triangles > most?.0 ?? 0 { most = (g.triangles, d) }; bones = max(bones, g.plan.bones); pieces = max(pieces, g.pieces.count); corners = max(corners, g.solid.corners.count); eyes = max(eyes, g.look.eyes.count); hair = max(hair, g.hair.corners.count); webs = max(webs, g.webs.corners.count + g.clearWebs.corners.count) } }
        _ = row("the largest of \(many) descendants, grown", most!.1, nil); _ = row("the same, newborn", most!.1, 0); print("at most \(bones) bones, \(pieces) pieces, \(corners) corners in one mesh, \(eyes) eyes, \(hair) corners of hair, \(webs) of webs")
    }
}
