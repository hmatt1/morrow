// The Swift version has to come to the numbers of the web version, which its tools wrote: Numbers/steps.json for what comes out of every step
// with six bodies, Numbers/numbers.json for the end results of all 42. What each number is: wild/data/README.md in the web version.
import Foundation
import Testing
@testable import MorrowBeasts

/// Any JSON.
enum J: Decodable {
    case none, yes(Bool), number(Double), text(String), list([J]), row([String: J])
    init(from d: Decoder) throws {
        let c = try d.singleValueContainer()
        if c.decodeNil() { self = .none } else if let v = try? c.decode(Bool.self) { self = .yes(v) } else if let v = try? c.decode(Double.self) { self = .number(v) } else if let v = try? c.decode(String.self) { self = .text(v) } else if let v = try? c.decode([J].self) { self = .list(v) } else { self = .row(try c.decode([String: J].self)) }
    }
    subscript(_ k: String) -> J { if case .row(let r) = self { r[k] ?? .none } else { .none } }
    subscript(_ i: Int) -> J { if case .list(let l) = self, i < l.count { l[i] } else { .none } }
    var list: [J] { if case .list(let l) = self { l } else { [] } }
    var row: [String: J] { if case .row(let r) = self { r } else { [:] } }
    var v: Double { switch self { case .number(let v): v; case .yes(let b): b ? 1 : 0; default: .nan } }
    var l: [Double] { list.map(\.v) }
    var text: String? { if case .text(let s) = self { s } else { nil } }
    var yes: Bool { if case .yes(let b) = self { b } else { false } }
    var isNone: Bool { if case .none = self { true } else { false } }
    static func read(_ name: String) -> J { try! JSONDecoder().decode(J.self, from: data(name)) }
    static func data(_ name: String) -> Data { try! Data(contentsOf: Bundle.module.url(forResource: name, withExtension: "json")!) }
}
let steps = J.read("steps"), numbers = J.read("numbers"), more = J.read("more")

/// Agree to within 0.0001. The web version's numbers are rounded to five places.
func same(_ a: [Double], _ b: [Double], _ what: String, _ off: Double = 1e-4, _ at: SourceLocation = #_sourceLocation) {
    guard a.count == b.count else { Issue.record("\(what): \(a.count) numbers, and not \(b.count)", sourceLocation: at); return }
    for (i, (x, y)) in zip(a, b).enumerated() where !(abs(x - y) <= off) { Issue.record("\(what) [\(i)]: is \(x), should be \(y), off by \(abs(x - y))", sourceLocation: at); return }
}
func same(_ a: Double, _ b: J, _ what: String, _ off: Double = 1e-4, _ at: SourceLocation = #_sourceLocation) { same([a], [b.v], what, off, at) }
func same(_ a: V3?, _ b: J, _ what: String, _ off: Double = 1e-4, _ at: SourceLocation = #_sourceLocation) { same(xyz(a), b.l, what, off, at) }
func xyz(_ v: V3?) -> [Double] { v.map { [$0.x, $0.y, $0.z] } ?? [] }
func xyz(_ l: [V3]) -> [Double] { l.flatMap { [$0.x, $0.y, $0.z] } }
func flat(_ l: J) -> [Double] { l.list.flatMap(\.l) }
/// The checksum of a long list: it sees a swapped order, which a plain sum doesn't.
func sum(_ l: [Double]) -> Double { var s = 0.0; for (i, v) in l.enumerated() { s += v * Double(i % 97 + 1) }; return l.isEmpty ? 0 : s / Double(l.count) }

/// Whose newborn isn't the web version's any more: whoever doesn't lie level, has its eyes on top, or something other than a mouth before its face. What they are instead is in NewbornTests.swift.
func ownNewborn(_ b: Body) -> Bool {
    func x(_ p: Body.Part, _ k: Body.Channel) -> Double { p.levels[k] ?? 0 }; let eyes = b.parts.filter { x($0, .seeing) >= 0.3 }, before = b.parts.filter { $0.on == "muzzle" && (x($0, .opening) < 0.12 || x($0, .hardness) >= 0.5) }
    return b.leaning < 0.75 || !before.isEmpty || eyes.contains { $0.on == "crown" } || !eyes.isEmpty && !eyes.contains { $0.on == "brow" }
}
/// The six bodies, each grown, and newborn where that is to be the same.
struct Case: Sendable, CustomStringConvertible { let name: String, day: Double?; var description: String { name } }
let cases = ["pip", "eddy", "tatter", "casement", "cobble", "far descendant"].flatMap { [Case(name: $0 + ", grown", day: nil), Case(name: $0 + ", newborn", day: 0)] }.filter { $0.day == nil || !ownNewborn(body($0)) }
/// The grown one's data, as it goes in.
let bodies: [String: Body] = {
    struct Steps: Decodable { struct One: Decodable { let data: Named }; let bodies: [String: One] }
    struct Named: Decodable { let body: Body; init(from d: Decoder) throws { body = try Body(from: d) } }
    return try! JSONDecoder().decode(Steps.self, from: J.data("steps")).bodies.mapValues(\.data.body)
}()
func body(_ c: Case) -> Body { bodies[c.name.replacingOccurrences(of: ", newborn", with: ", grown")]! }
func planned(_ b: Body, _ day: Double?) -> Plan { let ref = Plan(b); guard let day, !Age(day: day).grown else { return ref }; return Plan(grown(b, day: day, ref: ref), age: Age(day: day), ref: ref) }

@Suite struct Tools {
    let t = steps["tools"]
    @Test func chance() {
        var r = Chance(7); same((0..<8).map { _ in r.next() }, t["random"].l, "random"); same(r.next(2, 5), t["random between 2 and 5"], "between")
        same([(0.0, 0.0), (1, 2), (-3.5, 7.25), (120, -40)].map { hash($0.0, $0.1) }, t["hash"].l, "hash")
    }
    @Test func curves() {
        let at = [0.1, 0.25, 0.5, 0.9]; same(at.map { smooth(0.2, 0.8, $0) }, t["smooth"].l, "smooth"); same(at.map { smooth(0.8, 0.2, $0) }, t["smooth, the wrong way round"].l, "smooth, turned")
        same(toward(1, 3, 4, 1 / 60), t["toward"], "toward"); same([0, 0.7, 3.1, 12.5].map { wander($0, 5) }, t["wander"].l, "wander")
        let hop = Track([(0, 0), (0.13, -0.16), (0.42, 1), (0.9, 0)]); same([0, 0.05, 0.2, 0.5, 0.8].map { hop($0) }, t["track"].l, "track")
        var s = Spring(0, hz: 2, damp: 0.5); same((0..<90).map { _ in s.step(1 / 60, 1) }.enumerated().filter { $0.offset % 15 == 14 }.map(\.element), t["spring"].l, "spring")
    }
    @Test func colors() {
        for (k, v) in t["tint"].row { let p = k.split(separator: " ").map { Double($0)! }; same(tint(p[0], p[1]), v, "tint \(k)") }
        let c = shade(of: tint(0.17, 0.62)); same(c, t["shade of tint .17 .62"], "shade"); same(unlab(c), t["unlab of it"], "unlab"); same(lab(rgb(0x7d1f4b)), t["lab of #7d1f4b"], "lab")
    }
}

@Suite struct Growing {
    @Test(arguments: cases) func body(_ c: Case) {
        let b = MorrowBeastsTests.body(c), w = steps["bodies"][c.name], mine = c.day.map { grown(b, day: $0, ref: Plan(b)) } ?? b, theirs = bodies[c.name]!, age = c.day.map { Age(day: $0) } ?? Age()
        same([age.young, age.aged, age.shell ? 1 : 0], [w["life"]["young"].v, w["life"]["aged"].v, w["life"]["shell"].v], "life"); same([mine.size, mine.coat, mine.leaning], [theirs.size, theirs.coat, theirs.leaning], "traits")
        func levels(_ l: [Body.Channel: Double]) -> [Double] { Body.Channel.allCases.map { l[$0] ?? -1 } }
        same(levels(mine.levels), levels(theirs.levels), "the body itself"); for (p, q) in zip(mine.parts, theirs.parts) { #expect(p.id == q.id); same(levels(p.levels), levels(q.levels), p.id) }
    }
    @Test(arguments: cases) func plan(_ c: Case) {
        let P = planned(MorrowBeastsTests.body(c), c.day); _ = P.build(); let w = steps["bodies"][c.name]["plan"]
        for (k, v) in [("S", P.S), ("R", P.R), ("L", P.L), ("a", P.a), ("heavy", P.heavy), ("tall", P.tall), ("NT", Double(P.NT)), ("NN", Double(P.NN)), ("N", Double(P.N)), ("H", P.H), ("anchor", P.anchor), ("headR", P.headR)] { same(v, w[k], k) }
        #expect(P.kind.rawValue == w["kind"].text); for (k, v) in [("long", P.long), ("low", P.low), ("legless", P.legless), ("one", P.one), ("flies", P.flies), ("told", P.told)] { #expect(v == w[k].yes, "\(k)") }
        same(P.e, w["e"].l, "e"); same(P.len, w["len"].l, "len"); same(P.r, w["r"].l, "r"); same(xyz(P.rest.p), flat(w["spine"]), "spine"); same(P.headC, w["headC"], "headC"); same(P.mouthAt, w["mouthAt"], "mouthAt")
        if let s = P.snout { same([s.long, s.r0, s.r1, s.hangs ? 1 : 0], ["long", "r0", "r1", "hangs"].map { w["snout"][$0].v }, "snout") } else { #expect(w["snout"].isNone) }
        if let m = P.mouth { same([m.w, m.open], [w["mouth"]["w"].v, w["mouth"]["open"].v], "mouth") } else { #expect(w["mouth"].isNone) }
        #expect(P.legs.count == w["legs"].list.count); for (l, v) in zip(P.legs, w["legs"].list) {
            let n = "leg \(l.s) \(l.i)"; #expect(l.kind.map { P.data.parts[$0].id } == v["of"].text); #expect(l.arch == (v["shape"].text == "arch") && l.front == v["front"].yes)
            same([l.s, Double(l.i), l.t, Double(l.node), l.rad, l.tilt], ["s", "i", "t", "node", "rad", "tilt"].map { v[$0].v }, n); same(l.hip, v["hip"], n + " hip"); same(l.foot, v["foot"], n + " foot"); same(l.knee.p, v["knee"], n + " knee"); same([l.knee.l1, l.knee.l2, l.knee.l3], v["lengths"].l, n + " lengths")
        }
        #expect(P.parts.count == w["parts"].list.count); for (q, v) in zip(P.pool[P.parts], w["parts"].list) {
            let n = "\(q.id) \(q.side)"; #expect(q.id == v["id"].text && q.side == v["side"].v && q.drawn == v["drawn"].yes, "\(n)"); #expect((q.host.map { P.pool[$0].id } ?? q.region.rawValue) == v["on"].text, "\(n)")
            let `is` = [("tail", q.tail), ("plate", q.plate), ("hat", q.hat), ("limb", q.limb), ("hero", q.hero), ("under", q.under)].filter(\.1).map(\.0); #expect(`is` == v["is"].list.map { $0.text! }, "\(n)")
            same([q.len, q.rad, Double(q.K), q.hang, q.plume], ["len", "rad", "K", "hang", "plume"].map { v[$0].v }, n); same(q.at, v["at"], n + " at"); same(q.F.W, v["W"], n + " W"); same(q.F.U, v["U"], n + " U"); same(q.turns, v["turns"].l, n + " turns"); same(q.pts[q.K], v["tip"], n + " tip")
            if let k = q.node { same(Double(k), v["node"], n + " node") } else { #expect(v["node"].isNone, "\(n)") }
        }
        #expect(P.eyes.count == w["eyes"].list.count); for (e, v) in zip(P.eyes, w["eyes"].list) { #expect(P.pool[e.part].id == v["of"].text && e.stalk == v["stalk"].yes); same([P.pool[e.part].side, e.r, e.out], [v["side"].v, v["r"].v, v["out"].v], "eye"); same(e.d, v["d"], "eye d"); if e.d != nil { same(e.n, v["n"], "eye n") } }
    }
    @Test(arguments: cases) func colors(_ c: Case) {
        let P = planned(MorrowBeastsTests.body(c), c.day), w = steps["bodies"][c.name]["colors"]
        func tones(_ t: Tones?, _ v: J, _ what: String) { guard let t else { #expect(v.isNone); return }; same(t.lit, v["lit"], what + " lit"); same(t.dim, v["dim"], what + " dim") }
        tones(P.paint.body, w["body"], "body"); tones(P.paint.second, w["second"], "second"); tones(P.paint.bare, w["bare"], "bare"); tones(P.paint.lock, w["lock"], "lock")
        for (q, v) in zip(P.pool[P.parts].filter(\.drawn), w["parts"].list) { #expect(q.id == v[0].text); tones(q.paint, v[2], q.id); tones(q.mark, v[3], q.id + " marks") }
        for (q, v) in zip(P.pool[P.legParts], w["legs"].list) { tones(q.paint, v[2], q.id) }; for (e, v) in zip(P.eyes, w["irises"].list) { tones(P.pool[e.part].iris, v, "iris") }
    }
    @Test(arguments: cases) func mesh(_ c: Case) {
        var P = planned(MorrowBeastsTests.body(c), c.day); let m = P.build(), w = steps["bodies"][c.name]["mesh"]
        /// What hangs on ties is compared with the web version after it has been told how to settle them: see tools/web.mjs.
        func check(_ g: Geo, _ v: J, _ ties: J) {
            #expect(Double(g.n) == v["vertices"].v && Double(g.ix.count / 3) == v["triangles"].v, "\(g.n) corners, \(g.ix.count / 3) triangles"); let p = g.piece.map { g.pieces[$0] }
            same(sum(g.ix.map(Double.init)), v["indices"], "indices"); same(sum(xyz(g.at)), v["position"], "position"); same(sum(xyz(g.out)), v["normal"], "normal"); same(sum(xyz(p.map(\.paint.lit))), v["color"], "color"); same(sum(xyz(p.map(\.paint.dim))), v["shade"], "shade"); same(sum(xyz(p.map(\.mark.lit))), v["color2"], "color2"); same(sum(xyz(p.map(\.mark.dim))), v["shade2"], "shade2")
            same(sum(p.indices.flatMap { [g.along[$0], g.around[$0], p[$0].much, p[$0].kind] }), ties["how"], "how"); same(sum(p.indices.flatMap { [p[$0].glow, p[$0].clearness, g.head[$0], p[$0].what] }), v["more"], "more")
            same(sum(g.bones.flatMap { b in (0..<4).map { Double(b[$0]) } }), ties["skinIndex"], "skinIndex"); same(sum(g.weights.flatMap { b in (0..<4).map { b[$0] } }), ties["skinWeight"], "skinWeight")
            same(g.at.reduce(V3(repeating: 1e9)) { pointwiseMin($0, $1) }, v["low"], "low"); same(g.at.reduce(V3(repeating: -1e9)) { pointwiseMax($0, $1) }, v["high"], "high")
        }
        check(m.solid, w["solid"], more["ties"][c.name]); if m.clear.n > 0 { check(m.clear, w["clear"], w["clear"]) } else { #expect(w["clear"].isNone) }
        let what = m.solid.piece.map { m.solid.pieces[$0].what }, trunk = what.filter { abs($0 - 1.5) < 0.01 }.count, legs = what.filter { $0 >= 3 }.count, by = w["solid by what it is"]; same([Double(trunk), Double(legs), Double(what.count - trunk - legs)], [by["trunk"].v, by["legs"].v, by["parts"].v], "what it is")
        P = planned(MorrowBeastsTests.body(c), c.day); P.detail = 0.5; let few = P.build().solid, v = w["with detail .5"]; same([Double(few.n), Double(few.ix.count / 3)], [v["vertices"].v, v["triangles"].v], "with less detail"); same(sum(xyz(few.at)), v["position"], "with less detail")
    }
    /// All 42, grown and newborn.
    @Test(arguments: Body.samples.map(\.id)) func everybody(_ id: String) {
        let b = Body.samples.first { $0.id == id }!
        for (name, day) in [(id, nil), (id + ", newborn", 0)] as [(String, Double?)] where day == nil || !ownNewborn(b) {
            let P = planned(b, day); let m = P.build(), w = numbers[name]; #expect(P.kind.rawValue == w["kind"].text, "\(name)")
            same([P.S, Double(P.bones), Double(P.pool[P.parts].filter(\.drawn).count), Double(P.eyes.count), Double(m.solid.n + m.clear.n), Double(m.solid.ix.count + m.clear.ix.count) / 3], ["size", "bones", "drawn", "eyes", "vertices", "triangles"].map { w[$0].v }, name)
            same(sum(xyz(m.solid.at)), w["positions"], name + " positions"); same(sum(xyz(m.solid.out)), w["normals"], name + " normals")
        }
    }
}
