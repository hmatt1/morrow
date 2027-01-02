// What goes through what, in the game as it is drawn: bodies by their skin, the country by its triangles, things by how large they are. For ClippingTests.swift.
import Foundation
@testable import class MorrowBeasts.Grown
@testable import struct MorrowBeasts.Seen
@testable import struct MorrowBeasts.Stuff
@testable import struct MorrowBeasts.Tube
@testable import MorrowCore

/// The worst of something, how much of the time it was worse than a little, and when that was.
struct Clip { var deep = 0.0, often = 0, looks = 0, when = "", what = ""
    mutating func add(_ d: Double, _ limit: Double, _ w: Double, _ of: String = "") { looks += 1; if d > deep { deep = d; when = String(format: "%.1f", w); what = of }; if d > limit { often += 1 } }
    var share: Double { looks == 0 ? 0 : Double(often) / Double(looks) }
}
/// Somebody's skin in this picture, and which part of them each corner belongs to.
struct Hide {
    var p: [V3] = [], part: [UInt8] = [], t: [UInt32], low = V3(repeating: 1e9), high = V3(repeating: -1e9)
    init(_ o: Outer, _ s: MorrowBeasts.Seen) {
        let g = o.grown!, P = g.plan; var of = [UInt8](repeating: 2, count: P.bones); for i in 0..<P.N { of[i] = 1 }; for n in P.parts { for b in P.pool[n].bones { of[b] = P.pool[n].limb ? 2 : 3 } }; of[P.N] = 0; t = g.solid.indices
        p.reserveCapacity(g.solid.corners.count)
        for c in g.solid.corners { var at = V3.zero; for k in 0..<4 where c.weights[k] > 0 { let r = s.bones[Int(c.bones[k])], q = SIMD4<Float>(c.x, c.y, c.z, 1), m = c.weights[k]; at += V3(Double((r.x * q).sum() * m), Double((r.y * q).sum() * m), Double((r.z * q).sum() * m)) }
            p.append(at); let a = of[Int(c.bones[0])]; part.append(c.head > 0.5 && a != 3 ? 0 : a); low = pointwiseMin(low, at); high = pointwiseMax(high, at) }
    }
    static let names = ["head", "trunk", "leg", "part"]
    /// Where a ray meets it first.
    func hit(_ o: V3, _ d: V3, _ until: Double) -> Double? {
        let safe = d + V3(repeating: 1e-9), a: V3 = (low - o) / safe, b: V3 = (high - o) / safe, n: V3 = pointwiseMin(a, b), f: V3 = pointwiseMax(a, b), into = Swift.max(Swift.max(n.x, n.y), Swift.max(n.z, 0)), out = Swift.min(Swift.min(f.x, f.y), Swift.min(f.z, until)); if into > out { return nil }
        var far = until, found = false; for k in stride(from: 0, to: t.count, by: 3) { if let x = across(o, d, p[Int(t[k])], p[Int(t[k + 1])], p[Int(t[k + 2])]), x < far { far = x; found = true } }; return found ? far : nil
    }
}
/// How far along d from o a triangle is.
@inline(__always) func across(_ o: V3, _ d: V3, _ a: V3, _ b: V3, _ c: V3) -> Double? {
    let e = b - a, f = c - a, n = cross(d, f), k = dot(e, n); if abs(k) < 1e-12 { return nil }; let s = o - a, u = dot(s, n) / k; if u < 0 || u > 1 { return nil }; let w = cross(s, e), v = dot(d, w) / k; if v < 0 || u + v > 1 { return nil }; let l = dot(f, w) / k; return l >= 0 ? l : nil
}
/// The nearest place of a triangle.
func nearest(_ q: V3, _ a: V3, _ b: V3, _ c: V3) -> V3 {
    let u = b - a, v = c - a, w = q - a, uu = dot(u, u), uv = dot(u, v), vv = dot(v, v), wu = dot(w, u), wv = dot(w, v), D = uu * vv - uv * uv
    if D > 1e-18 { let s = (vv * wu - uv * wv) / D, k = (uu * wv - uv * wu) / D; if s >= 0, k >= 0, s + k <= 1 { return a + u * s + v * k } }
    let e = v - u, m = min(1, max(0, dot(w - u, e) / max(dot(e, e), 1e-18))), all = [a + u * min(1, max(0, wu / max(uu, 1e-18))), a + v * min(1, max(0, wv / max(vv, 1e-18))), b + e * m]; return all.min { length($0 - q) < length($1 - q) }!
}

/// All that stands in a country and is hard, by where it is.
final class Hard {
    struct Side { let a, b, c: V3, name: String }
    private var sides: [Side] = [], cells: [SIMD2<Int32>: [Int32]] = [:]; private static let cell = 0.6
    init(_ w: World) {
        func add(_ m: Mesh, _ name: String) { for t in stride(from: 0, to: m.indices.count - 2, by: 3) {
            let a = m.vertices[Int(m.indices[t])].p, b = m.vertices[Int(m.indices[t + 1])].p, c = m.vertices[Int(m.indices[t + 2])].p, lo = pointwiseMin(a, pointwiseMin(b, c)), hi = pointwiseMax(a, pointwiseMax(b, c)); if lo.x > 30 || lo.z > 30 || hi.x < -30 || hi.z < -30 { continue }
            sides.append(Side(a: a, b: b, c: c, name: name)); for i in Int(max(-30, lo.x) / Self.cell) - 1...Int(min(30, hi.x) / Self.cell) + 1 { for k in Int(max(-30, lo.z) / Self.cell) - 1...Int(min(30, hi.z) / Self.cell) + 1 { cells[[Int32(i), Int32(k)], default: []].append(Int32(sides.count - 1)) } }
        } }
        if let s = w.place.setting { var done = Set<Int>(); for p in s.pieces { if case .mesh(let i) = p.of, Matter.kinds[p.way.color]?.how == .body, done.insert(i).inserted { add(s.meshes[i], p.way.color) } } } else { for q in w.place.solid { if let i = q.mesh, Matter.kinds[String(describing: q.surface)]?.how == .body { add(w.place.meshes[i], String(describing: q.surface)) } } }
    }
    func near(_ lo: V3, _ hi: V3) -> [Side] {
        var l = Set<Int32>(); for i in Int((lo.x / Self.cell).rounded(.down))...Int((hi.x / Self.cell).rounded(.down)) { for k in Int((lo.z / Self.cell).rounded(.down))...Int((hi.z / Self.cell).rounded(.down)) { l.formUnion(cells[[Int32(i), Int32(k)]] ?? []) } }
        return l.map { sides[Int($0)] }.filter { s in let a = pointwiseMin(s.a, pointwiseMin(s.b, s.c)), b = pointwiseMax(s.a, pointwiseMax(s.b, s.c)); return a.x <= hi.x && b.x >= lo.x && a.y <= hi.y && b.y >= lo.y && a.z <= hi.z && b.z >= lo.z }
    }
    /// How deep a round thing is in it.
    func deep(_ p: V3, _ r: Double) -> (Double, String) { var best = (0.0, ""); for s in near(p - V3(repeating: r), p + V3(repeating: r)) { let d = r - length(nearest(p, s.a, s.b, s.c) - p); if d > best.0 { best = (d, s.name) } }; return best }
}

/// Looks at a scene again and again, and keeps the worst of each pair.
struct Watch {
    let hard: Hard; var worst: [String: Clip] = [:]
    /// Also what stands before the eye. That takes longer.
    var eye = true
    init(_ w: World) { hard = Hard(w) }
    mutating func add(_ pair: String, _ d: Double, _ limit: Double, _ t: Double, _ of: String = "") { worst[pair, default: Clip()].add(d, limit, t, of) }
    /// All in centimeters.
    mutating func look(_ s: Encounter, _ t: Double) {
        let land = s.world.place.land, crowd = s.crowd, hides = crowd.map { f in f.parts.compactMap { p -> Hide? in if case .body(let o, let n) = p { Hide(o, n) } else { nil } }.first }
        for (i, h) in hides.enumerated() { guard let h else { continue }; let who = i == 0 ? "" : " (other)"
            var low = [Double](repeating: 0, count: 4); for (q, k) in zip(h.p, h.part) { let d = land.y(q.x, q.z) - q.y; if d > low[Int(k)] { low[Int(k)] = d } }; for k in 0..<4 { add("ground/" + Hide.names[k] + who, low[k] * 100, 3, t) }
            let sides = hard.near(h.low, h.high), tubes = crowd[i].tubes; var deep = (0.0, "")
            if !sides.isEmpty { for v in stride(from: 0, to: h.p.count, by: 2) { let q = h.p[v]; var c = q, near = 1e9; for u in tubes { let w = u.b - u.a, l = dot(w, w), x = l > 1e-12 ? min(1, max(0, dot(q - u.a, w) / l)) : 0, at = u.a + w * x, d = length(at - q); if d < near { near = d; c = at } }; let way = q - c; for z in sides { if let x = across(c, way, z.a, z.b, z.c), x < 1 { let d = near * (1 - x); if d > deep.0 { deep = (d, Hide.names[Int(h.part[v])] + " in " + z.name) } } } } }
            add("country/body" + who, deep.0 * 100, 3, t, deep.1)
            // Two bodies.
            for (j, o) in crowd.enumerated() where j != i { let u = o.tubes; var d = (0.0, 0); for (q, k) in zip(h.p, h.part) { for x in u { let w = x.b - x.a, l = dot(w, w), m = l > 1e-12 ? min(1, max(0, dot(q - x.a, w) / l)) : 0, r = (x.ra + (x.rb - x.ra) * m) * 0.95 - length(q - x.a - w * m); if r > d.0 { d = (r, Int(k)) } } }; add("body/body", d.0 * 100, 4, t, "its \(Hide.names[d.1]) of \(i)") }
            // The stones of a path and the two that stand upright.
            let tr = s.world.stones; var post = 0.0; for k in stride(from: 0, to: tr.posts.count, by: 4) { let r = tr.posts[k], b = V3(Double(r.x), Double(r.y), Double(r.z)), z = Double(r.w); if b.x + 0.3 < h.low.x || b.x - 0.3 > h.high.x || b.z + 0.3 < h.low.z || b.z - 0.3 > h.high.z { continue }; for q in h.p where q.y < b.y + z { post = max(post, 0.2 * z - hypot(q.x - b.x, q.z - b.z)) } }; add("post/body" + who, post * 100, 2, t)
            var tread = 0.0; for (k, c) in tr.under.enumerated() { let r = c.z / 1.5, y = Double(tr.rows[k * 4].y) + 0.42 * r; if c.x + r < h.low.x || c.x - r > h.high.x || c.y + r < h.low.z || c.y - r > h.high.z { continue }; for (q, a) in zip(h.p, h.part) where a == 2 || a == 1 { if hypot(q.x - c.x, q.z - c.y) < 0.8 * r { tread = max(tread, y - q.y) } } }; add("path stone/body" + who, tread * 100, 3, t)
if let w = s.world.water(crowd[i].at.x, crowd[i].at.z) { add("water/head" + who, max(0, w - crowd[i].head.y) * 100, 2, t) }
        }
        // Things.
        let things = s.lies.filter { $0.shown > 0.01 }
        for o in things where o.cloth == nil && [.ball, .food, .other].contains(o.kind) {
            let r = o.round, n = "\(o.kind)"; add(n + "/ground", max(0, land.y(o.at.x, o.at.z) + r - o.at.y) * 100, 1.5, t); let c = hard.deep(o.at, r); add(n + "/country", c.0 * 100, 1.5, t, c.1)
            for (i, h) in hides.enumerated() { guard let h else { continue }; if o.at.x + r < h.low.x || o.at.x - r > h.high.x || o.at.z + r < h.low.z || o.at.z - r > h.high.z || o.at.y - r > h.high.y { add(n + "/body", 0, 1.5, t); continue }; var d = 0.0; for k in stride(from: 0, to: h.t.count, by: 3) { d = max(d, r - length(nearest(o.at, h.p[Int(h.t[k])], h.p[Int(h.t[k + 1])], h.p[Int(h.t[k + 2])]) - o.at)) }; add(n + "/body", d * 100, 1.5, t, "of \(i)") }
            for q in things where q.id != o.id { if let c = q.cloth { add(n + "/blanket", max(0, r - (c.corners.map { length(V3(Double($0.x), Double($0.y), Double($0.z)) - o.at) }.min() ?? 9)) * 100, 1.5, t) } else if q.id > o.id, [.ball, .food, .other].contains(q.kind) { add(n + "/\(q.kind)", max(0, r + q.round - length(q.at - o.at)) * 100, 1.5, t) } }
            let tr = s.world.stones; var d = 0.0; for (k, c) in tr.under.enumerated() where hypot(o.at.x - c.x, o.at.z - c.y) < c.z / 1.5 * 0.8 { d = max(d, Double(tr.rows[k * 4].y) + 0.42 * c.z / 1.5 - (o.at.y - r)) }; add(n + "/path stone", d * 100, 2, t)
        }
        for o in things { guard let c = o.cloth else { continue }; let p = c.corners.map { V3(Double($0.x), Double($0.y), Double($0.z)) }, N = Int(Double(p.count).squareRoot()); add("blanket/ground", (p.map { land.y($0.x, $0.z) - $0.y }.max() ?? 0) * 100, 1, t)
            let lo = p.reduce(p[0]) { pointwiseMin($0, $1) }, hi = p.reduce(p[0]) { pointwiseMax($0, $1) }, sides = hard.near(lo, hi); var n = 0; if !sides.isEmpty { for i in 0..<N { for k in 0..<N { for q in [k + 1 < N ? i * N + k + 1 : -1, i + 1 < N ? (i + 1) * N + k : -1] where q >= 0 { let a = p[i * N + k], d = p[q] - a; if sides.contains(where: { across(a, d, $0.a, $0.b, $0.c).map { $0 < 1 } ?? false }) { n += 1 } } } } }; add("blanket/country", Double(n), 3, t, "threads") /* a star or a shell under it is nothing */ }
        guard eye else { return }
        // The eye: what is so near before it that it fills the picture, and whether anything is cut by the front of what it sees.
        let e = s.world.eye, rays = (0..<9).flatMap { i in (0..<17).map { k in s.world.follow.ray((Double(i) + 0.5) / 9, (Double(k) + 0.5) / 17) } }; var full = 0, rock = 0, least = 9.0
        let close = hides.compactMap { $0 }.filter { h in let n = pointwiseMax(h.low, pointwiseMin(h.high, e.at)); return length(n - e.at) < 1.5 }, meshes = s.world.place.setting?.meshes ?? s.world.place.meshes
        for d in rays { var far = 1.2; for h in close { if let x = h.hit(e.at, d, far) { far = x; least = min(least, x) } }; if far < 1.2 { full += 1 } else if let x = s.world.stands.hit(e.at, d, until: 1.6, meshes) { rock += 1; least = min(least, x.far) } else if let g = s.world.place.setting, s.world.stands.plant(e.at, d, until: 1.6, g.growths, land) != nil { rock += 1 } }
        add("eye/body", Double(full) / Double(rays.count) * 100, 35, t, "% of the picture"); add("eye/country", Double(rock) / Double(rays.count) * 100, 30, t, "% of the picture"); add("eye/too near", least < 0.2 ? (0.2 - least) * 100 : 0, 0, t)
        if s.who != nil, !s.world.walks { add("country hides them", s.hiddenNow * 100, 50, t, "% of them") }
    }
}
