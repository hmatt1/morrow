// The same for everything that moves: skeleton, feelings, pose, face, hair and webs, step by step for a sixtieth of a second each.
import Foundation
import Testing
@testable import MorrowBeasts

let bumpy = Ground { 0.1 * sin($0) * cos($1) }
func grown(_ c: Case) -> Grown { Grown(body(c), day: c.day) }
/// Three numbers of each place, as the web version hands them to a buffer.
func places(_ l: [Seen.Place]) -> [Double] { l.flatMap { [Double($0.x), Double($0.y), Double($0.z)] } }
func four(_ v: F4) -> [Double] { [Double(v.x), Double(v.y), Double(v.z), Double(v.w)] }
/// All sixteen numbers of a bone, column by column.
func sixteen(_ b: Bone) -> [Double] { [b.x.x, b.x.y, b.x.z, 0, b.y.x, b.y.y, b.y.z, 0, b.z.x, b.z.y, b.z.z, 0, b.at.x, b.at.y, b.at.z, 1] }

/// Its lids as the web version has them: there none leans so as not to look like a scowl (NewbornTests.swift).
func lids(_ b: Beast) -> Double { sum(b.seen.eyes.flatMap { e in var l = four(e.lid); l[1] -= Double(b.level(e)); return l }) }

/// Everything about one moment against what the web version said of it.
func same(_ b: Beast, _ asked: Asked, _ w: J, _ n: String, off: Double) {
    let r = b.rig, s = b.seen; var names = Dictionary(uniqueKeysWithValues: Move.allCases.map { ($0.name, asked.pose[$0]) }); names["up"] = asked.pose.up
    for (k, v) in names { same(v, w["asked"][k].isNone ? .number(0) : w["asked"][k], n + "asked " + k) }; same([asked.breath, asked.tremble, asked.slow], [w["breath"].v, w["tremble"].v, w["slow"].v], n + "breath, tremble, slow")
    for m in Move.allCases { same(r.v[m], w["pose"][m.name].isNone ? .number(0) : w["pose"][m.name], n + "pose " + m.name) }
    same(r.pos, w["place"], n + "place", off); same([r.heading, r.speed, r.phase, r.up], [w["heading"].v, w["speed"].v, w["phase"].v, w["up"].v], n + "heading, speed, phase, up", off)
    same(xyz(r.spine), flat(w["spine"]), n + "spine", off); same(r.head, w["head"], n + "head", off); same([r.headQ.v.x, r.headQ.v.y, r.headQ.v.z, r.headQ.v.w], w["head turned"].l, n + "head turned", off); same(xyz(r.legs.map(\.w)), flat(w["feet"]), n + "feet", off)
    same(xyz(r.bones.map(\.at)), flat(w["bones, where"]), n + "bones", off); same(sum(r.bones.flatMap(sixteen)), w["bones, all of them"], n + "all of the bones", off); same(xyz(r.hanging.map { $0.pts.last! }), flat(w["tips"]), n + "tips", off)
    if s.eyes.isEmpty { #expect(w["eyes"].isNone) } else { let e = w["eyes"]; same([lids(b), sum(s.eyes.flatMap { four($0.gaze) }), sum(s.eyes.flatMap { four($0.at).prefix(3) })], [e["lid"].v, e["gaze"].v, e["at"].v], n + "eyes", off) }
    same([Double(s.skin.mouth.x), Double(s.skin.mouth.y), Double(s.skin.mouth.z), 0], w["mouth"].l, n + "mouth"); same([Double(s.skin.fade), Double(s.skin.cold), Double(s.skin.ribs)], [w["painted"]["fade"].v, w["painted"]["cold"].v, w["painted"]["ribs"].v], n + "painted")
    if let h = b.hair { same(sum(h.p.map(Double.init)), w["hair"], n + "hair", off) } else { #expect(w["hair"].isNone) }
    if b.webs.isEmpty { #expect(w["webs"].isNone) } else { same(sum(places(s.webs + s.clearWebs)), w["webs"], n + "webs", off) }
}

@Suite struct Moving {
    @Test(arguments: cases) func skeleton(_ c: Case) {
        let b = Beast(grown(c), bumpy), r = b.rig, w = steps["bodies"][c.name]["skeleton"]; same([Double(r.bones.count), Double(r.P.N), Double(r.P.N)], [w["bones"].v, w["spine"].v, w["head"].v], "bones")
        same([r.run, r.wide, r.stride.x, r.stride.y, r.lift, r.noseReach], [w["run"].v, w["wide"].v, w["stride"][0].v, w["stride"][1].v, w["lift"].v, w["noseReach"].v], "how it goes"); #expect(r.ball == w["ball"].yes && r.ring == w["ring"].yes); same([Double(b.hair?.locks.count ?? 0), Double(b.webs.count)], [w["locks"].v, w["webs"].v], "locks, webs")
        #expect(r.legs.count == w["legs"].list.count); for (l, v) in zip(r.legs, w["legs"].list) { #expect(l.bones.map(Double.init) == v["bones"].l && l.s == v["s"].v && Double(l.i) == v["i"].v && (l.limb != nil) == v["limb"].yes && l.sore == v["sore"].yes) }
        #expect(r.hanging.count == w["parts"].list.count); for (o, v) in zip(r.hanging, w["parts"].list) { #expect(o.q.id == v["id"].text && o.q.bones.map(Double.init) == v["bones"].l); same(o.at, v["at"], o.q.id + " at"); same(o.F0, v["W"], o.q.id + " W"); same(o.F1, v["U"], o.q.id + " U") }
    }
    /// After a second to within 0.0001, after six to within 0.001.
    @Test(arguments: cases) func pose(_ c: Case) {
        let g = grown(c)
        for (act, doing, feel) in [("ease", nil, [:]), ("walking", nil, [:]), ("asleep", .nap, [:]), ("afraid", nil, [.cowering: 1])] as [(String, Doing?, Feelings)] {
            var b = Beast(g, bumpy); b.put(0, 0, heading: 0.6, bumpy); if act == "walking" { b.go(1.5, 2, speed: 0.9) }
            for i in 0...360 {
                let t = Double(i) / 60, now = Now(doing, age: t, feel: feel, wind: [0.2, 0.1]), (asked, mood) = b.ask(1 / 60, t, now, bumpy); b.rig.step(1 / 60, t, asked, bumpy); b.show(1 / 60, t, now, asked.signs, mood, bumpy)
                if [0, 60, 360].contains(i) { same(b, asked, steps["bodies"][c.name]["pose"][act]["\(i / 60) s"], "\(act), \(i / 60) s: ", off: i < 360 ? 1e-4 : 1e-3) }
            }
        }
    }
    /// All 42, grown and newborn, walk over hills for six seconds and grow hungry on the way.
    @Test(arguments: Body.samples.map(\.id)) func everybody(_ id: String) {
        let data = Body.samples.first { $0.id == id }!, land = Heights.hilly
        for (name, day) in [(id, nil), (id + ", newborn", 0)] as [(String, Double?)] where day == nil || !ownNewborn(data) {
            let P = Grown(data, day: day).plan, w = numbers[name]; var rand = Chance(7), r = Rig(P, land, &rand), sense = Senses(Chance(3), heavy: P.heavy); r.put(0, 0, heading: 0.6, land); r.go(1.5, 2, speed: 0.9)
            same([Double(r.legs.count), Double(P.locks().count)], [w["legs"].v, w["locks"].v], name)
            for i in 1...360 {
                var p = Pose(), o = Signs(); p[.headUp] = 0.1
                sense.apply(1 / 60, i > 200 ? [.hunger: 0.6] : [:], &p, &o, .init(long: P.long, legless: P.legless, one: P.one, ring: r.ring, fierce: false, young: P.age.young, aged: P.age.aged, moving: false, poked: 99, busy: false, S: P.S, many: r.many))
                r.step(1 / 60, Double(i) / 60, Asked(pose: p, look: V3(0, 1, 9), wind: [0.2, 0.1], signs: o), land); guard i == 60 || i == 360 else { continue }
                let v = w["\(i / 60) s"], n = "\(name), \(i / 60) s: ", off = i == 60 ? 1e-4 : 1e-3; same(r.pos, v["place"], n + "place", off); same(r.heading, v["heading"], n + "heading", off); same(xyz(r.spine), flat(v["spine"]), n + "spine", off); same(r.head, v["head"], n + "head", off); same(xyz(r.legs.map(\.w)), flat(v["feet"]), n + "feet", off)
            }
        }
    }
}

@Suite struct Exchanging {
    /// Growing somebody has no side effects: many at once, off the main thread, come to the same as one alone.
    @Test func growsAnywhere() async {
        let b = Body.samples[0], alone = Grown(b, day: 3); let many = await withTaskGroup(of: Grown.self) { g in for _ in 0..<8 { g.addTask { Grown(b, day: 3) } }; return await g.reduce(into: [Grown]()) { $0.append($1) } }
        #expect(many.count == 8); for g in many { #expect(g.solid.corners == alone.solid.corners && g.solid.indices == alone.solid.indices && g.pieces == alone.pieces && g.hair.corners == alone.hair.corners) }
    }
    /// It grows on its way somewhere, and goes on: in the same place, at the same pace, with as many bones as its new mesh asks for.
    @Test(arguments: ["pip", "eddy", "umber", "casement", "shingle"]) func becomes(_ id: String) {
        let b = Body.samples.first { $0.id == id }!; var c = Beast(Grown(b, day: 2), bumpy), far = 0.0; c.put(0, 0, heading: 0.6, bumpy); c.go(4, 5, speed: 1)
        for i in 0..<240 {
            let was = c.at, speed = c.speed; if i == 120 { c.become(Grown(b, day: 2.5), bumpy); #expect(c.at == was && c.speed == speed && c.going) }; c.step(1 / 60, Double(i) / 60, Now(feel: [.hunger: 0.7], see: V3(4, 1, 5)), bumpy); far = max(far, length(c.at - was))
            #expect(c.seen.bones.count == c.grown.plan.bones && c.seen.hair.count == c.grown.hair.corners.count && c.seen.webs.count == c.grown.webs.corners.count && c.seen.clearWebs.count == c.grown.clearWebs.corners.count && c.seen.eyes.count == c.grown.look.eyes.count)
        }
        #expect(length(c.at) > 0.1 && far < 0.05, "it jumped by \(far)")
    }
}

/// The land `numbers.json` was walked on: base/land.js.
struct Heights: Sendable {
    let size: Double, n: Int, d: [Float]
    init(size: Double, cells: Int, _ y: (Double, Double) -> Double) { self.size = size; n = cells; d = (0..<(cells * cells)).map { Float(y((Double($0 % cells) / Double(cells - 1) - 0.5) * size, (Double($0 / cells) / Double(cells - 1) - 0.5) * size)) } }
    func y(_ x: Double, _ z: Double) -> Double {
        let m = Double(n), u = clamp((x / size + 0.5) * (m - 1), 0, m - 1.001), v = clamp((z / size + 0.5) * (m - 1), 0, m - 1.001), i = Int(u), j = Int(v), f = u - Double(i), g = v - Double(j), k = j * n + i
        return (Double(d[k]) * (1 - f) + Double(d[k + 1]) * f) * (1 - g) + (Double(d[k + n]) * (1 - f) + Double(d[k + n + 1]) * f) * g
    }
    static func hills(_ x: Double, _ z: Double, _ octaves: Int) -> Double {
        func h(_ x: Double, _ y: Double) -> Double { let s = sin(x * 127.1 + y * 311.7) * 43758.5453; return s - s.rounded(.down) }
        func rough(_ x: Double, _ z: Double) -> Double { let i = x.rounded(.down), j = z.rounded(.down), f = x - i, g = z - j, u = f * f * f * (f * (f * 6 - 15) + 10), v = g * g * g * (g * (g * 6 - 15) + 10); return (h(i, j) * (1 - u) + h(i + 1, j) * u) * (1 - v) + (h(i, j + 1) * (1 - u) + h(i + 1, j + 1) * u) * v }
        var a = 0.5, s = 0.0, f = 1.0; for i in 0..<octaves { s += a * (rough(x * f + Double(i) * 17.3, z * f - Double(i) * 9.1) * 2 - 1); a *= 0.5; f *= 2.03 }; return s
    }
    static let hilly: Ground = { let h = Heights(size: 60, cells: 128) { 0.4 * hills($0 * 0.2, $1 * 0.2, 2) }; return Ground { h.y($0, $1) } }()
}
