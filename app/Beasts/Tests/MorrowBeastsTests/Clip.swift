// How deep something is in somebody, by the skin that is drawn, and not by what moves things out of it.
import Foundation
@testable import MorrowBeasts

struct Skin {
    var p: [V3], t: [SIMD3<Int32>], low: V3, high: V3
    init(_ b: Beast) {
        let s = b.seen.bones; p = b.grown.solid.corners.map { c -> V3 in
            var at = V3.zero; for k in 0..<4 where c.weights[k] > 0 { let r = s[Int(c.bones[k])], m = Double(c.weights[k]), x = Double(c.x), y = Double(c.y), z = Double(c.z); at += V3(Double(r.x.x) * x + Double(r.x.y) * y + Double(r.x.z) * z + Double(r.x.w), Double(r.y.x) * x + Double(r.y.y) * y + Double(r.y.z) * z + Double(r.y.w), Double(r.z.x) * x + Double(r.z.y) * y + Double(r.z.z) * z + Double(r.z.w)) * m }; return at
        }
        let ix = b.grown.solid.indices; t = stride(from: 0, to: ix.count, by: 3).map { SIMD3(Int32(ix[$0]), Int32(ix[$0 + 1]), Int32(ix[$0 + 2])) }
        low = V3(1e9, 1e9, 1e9); high = -low; for q in p { low = V3(min(low.x, q.x), min(low.y, q.y), min(low.z, q.z)); high = V3(max(high.x, q.x), max(high.y, q.y), max(high.z, q.z)) }
    }
    /// Which piece of somebody is nearest there.
    func nearest(_ c: V3, _ b: Beast) -> String {
        let i = p.indices.min { dot(p[$0] - c, p[$0] - c) < dot(p[$1] - c, p[$1] - c) }!, q = b.grown.solid.corners[i], bone = Int(q.bones[0]), P = b.grown.plan; if let n = P.parts.first(where: { P.pool[$0].bones.contains(bone) }) { let x = P.pool[n]; return "\(x.id) (\(x.region), \(x.tail ? "tail" : x.limb ? "limb" : x.sheet ? "sheet" : "")) at \(q.along)" }
        return q.head > 0.5 ? "its head" : bone < P.N ? "its trunk \(bone) of \(P.NT), \(P.N)" : "a leg \(P.legs.first { $0.bones.contains(bone) }?.bones.firstIndex(of: bone) ?? -1), bone \(bone) of \(P.N), \(P.pool.first { $0.bones.contains(bone) }.map { "\($0.id) \($0.region) hat \($0.hat)" } ?? "nobody's"), at \((p[i] - b.head) / P.headR)"
    }
    /// How deep a ball there is in it: less than 0 if it is beside it.
    func deep(_ c: V3, _ r: Double) -> Double {
        if c.x + r < low.x || c.y + r < low.y || c.z + r < low.z || c.x - r > high.x || c.y - r > high.y || c.z - r > high.z { return -1 }
        var least = 1e9, winds = [0, 0, 0, 0, 0]; let ways = [normalize(V3(0.13, 0.96, 0.21)), normalize(V3(0.71, -0.37, 0.6)), normalize(V3(-0.52, 0.31, -0.79)), normalize(V3(0.33, -0.81, -0.47)), normalize(V3(-0.86, -0.44, 0.27))]
        for q in t {
            let a = p[Int(q.x)], u = p[Int(q.y)] - a, v = p[Int(q.z)] - a, w = c - a
            // Nearest place of a triangle.
            let uu = dot(u, u), uv = dot(u, v), vv = dot(v, v), wu = dot(w, u), wv = dot(w, v), D = uu * vv - uv * uv; if D > 1e-18 { var s = (vv * wu - uv * wv) / D, k = (uu * wv - uv * wu) / D; if s < 0 || k < 0 || s + k > 1 {
                let s0 = clamp(wu / max(uu, 1e-18)), k0 = clamp(wv / max(vv, 1e-18)), e = v - u, m = clamp(dot(w - u, e) / max(dot(e, e), 1e-18)); let all = [(s0, 0.0), (0.0, k0), (1 - m, m)]; var best = 1e18; for (x, y) in all { let d = w - u * x - v * y, l = dot(d, d); if l < best { best = l; (s, k) = (x, y) } } }
                let d = w - u * s - v * k; least = min(least, dot(d, d)) }
            // And how often one leaves it on the way out, five ways: one or two of them can run along an edge.
            for (i, way) in ways.enumerated() { let h = cross(way, v), k = dot(u, h); if abs(k) > 1e-14 { let x = dot(w, h) / k; if x >= 0, x <= 1 { let g = cross(w, u), y = dot(way, g) / k; if y >= 0, x + y <= 1, dot(v, g) / k > 0 { winds[i] += k > 0 ? -1 : 1 } } } }
        }
        return winds.filter { $0 != 0 }.count > 2 ? r + least.squareRoot() : r - least.squareRoot()
    }
}
/// The worst of something, and how much of the time it was worse than a little.
struct Worst { var deep = 0.0, often = 0, looks = 0, when = "", part = ""; mutating func add(_ d: Double, _ limit: Double, _ w: String, _ of: () -> String = { "" }) { looks += 1; if d > deep { deep = d; when = w; if d > limit { part = of() } }; if d > limit { often += 1 } }; var share: Double { looks == 0 ? 0 : Double(often) / Double(looks) } }
