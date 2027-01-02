// Where in a country something hard stands or lies, by the triangles that are drawn. Once for each country, as it is made.
//
//   lies     what is flat and low, such as a stone in the grass or a cushion of moss, belongs to the ground: feet, a ball and a blanket are on it
//   free     what is higher is in the way: nobody is sent into it, and whoever comes into it is moved aside
import Foundation

/// The flat stones of the paths, for whoever steps on one.
final class FlatStones: Sendable {
    private let cells: [Int32: [SIMD4<Double>]]
    private static func cell(_ x: Double, _ z: Double) -> Int32 { Int32((x * 2).rounded(.down)) &* 4096 &+ Int32((z * 2).rounded(.down)) }
    /// Those that stand high out of the water aren't among them: there one wades.
    init(_ t: Treads, _ land: Land) {
        var c: [Int32: [SIMD4<Double>]] = [:]
        for (i, u) in t.under.enumerated() { let r = u.z / 1.5, high = Double(t.rows[i * 4].y) + 0.42 * r - land.y(u.x, u.y); if high > 0.24 || high < 0 { continue }; for k in Set([(-1.0, -1.0), (1, -1), (-1, 1), (1, 1), (0, 0)].map { Self.cell(u.x + $0.0 * r, u.y + $0.1 * r) }) { c[k, default: []].append(SIMD4(u.x, u.y, r, high)) } }
        cells = c
    }
    func lies(_ x: Double, _ z: Double) -> Double { guard let l = cells[Self.cell(x, z)] else { return 0 }; var y = 0.0; for s in l { let d = hypot(x - s.x, z - s.y); if d < s.z * 1.1 { y = max(y, s.w * smooth(s.z * 1.1, s.z * 0.84, d)) } }; return y }
}

final class Stones: Sendable {
    private static let cell = 0.1, half = 26.0, n = 520, high = 0.24, tall = 1.25
    /// How high something flat lies there over the land. And how far it is from there to what is in the way; within that less than 0.
    private let low: [Float], far: [Float]
    /// What one may walk in although it has triangles: leaves that swim.
    private static let soft: Set = ["marsh_pad"]

    init(_ p: Place) {
        let n = Self.n, land = p.land; var low = [Float](repeating: 0, count: n * n), hard = [Bool](repeating: false, count: n * n), above = hard, under = hard
        func take(_ m: Mesh) {
            for t in stride(from: 0, to: m.indices.count - 2, by: 3) {
                let a = m.vertices[Int(m.indices[t])].p, b = m.vertices[Int(m.indices[t + 1])].p, c = m.vertices[Int(m.indices[t + 2])].p, lo = pointwiseMin(a, pointwiseMin(b, c)), hi = pointwiseMax(a, pointwiseMax(b, c))
                if lo.x > Self.half || lo.z > Self.half || hi.x < -Self.half || hi.z < -Self.half { continue }
                let u = b - a, v = c - a, up = cross(u, v).y, k = Int((max(length(u), length(v), length(c - b)) / (Self.cell * 0.6)).rounded(.up)); if k > 500 { continue }
                for i in 0...k { for j in 0...(k - i) {
                    let q = a + u * (Double(i) / Double(k)) + v * (Double(j) / Double(k)), x = Int((q.x + Self.half) / Self.cell), z = Int((q.z + Self.half) / Self.cell); guard q.x > -Self.half, q.z > -Self.half, x < n, z < n else { continue }
                    let y = q.y - land.y(q.x, q.z), o = z * n + x; if y < 0.01 { continue }; if y < Self.high { low[o] = max(low[o], Float(y)) } else if y < Self.tall { hard[o] = true } else if up > 0 { above[o] = true } else { under[o] = true }
                } }
            }
        }
        if let s = p.setting { var done = Set<Int>(); for q in s.pieces { if case .mesh(let i) = q.of, Matter.kinds[q.way.color]?.how == .body, !Self.soft.contains(q.way.color), done.insert(i).inserted { take(s.meshes[i]) } } } else { for q in p.solid { if let i = q.mesh, Matter.kinds[String(describing: q.surface)]?.how == .body { take(p.meshes[i]) } } }
        // The middle of a large rock is as hard as its sides; under an arch one can walk.
        for o in hard.indices where above[o] && !under[o] { hard[o] = true }
        func away(_ from: (Int) -> Bool) -> [Float] {
            var d = (0..<(n * n)).map { from($0) ? Float(0) : 99 }; let s = Float(Self.cell), g = s * 1.4142
            for z in 0..<n { for x in 0..<n { let o = z * n + x; var m = d[o]; if x > 0 { m = min(m, d[o - 1] + s) }; if z > 0 { m = min(m, d[o - n] + s); if x > 0 { m = min(m, d[o - n - 1] + g) }; if x + 1 < n { m = min(m, d[o - n + 1] + g) } }; d[o] = m } }
            for z in (0..<n).reversed() { for x in (0..<n).reversed() { let o = z * n + x; var m = d[o]; if x + 1 < n { m = min(m, d[o + 1] + s) }; if z + 1 < n { m = min(m, d[o + n] + s); if x + 1 < n { m = min(m, d[o + n + 1] + g) }; if x > 0 { m = min(m, d[o + n - 1] + g) } }; d[o] = m } }; return d
        }
        let out = away { hard[$0] }, into = away { !hard[$0] }; self.low = low; far = zip(out, into).map { $0 > 0 ? $0 - Float(Self.cell) / 2 : Float(Self.cell) / 2 - $1 }
    }
    @inline(__always) private func at(_ l: [Float], _ x: Double, _ z: Double, _ none: Double) -> Double {
        let a = (x + Self.half) / Self.cell - 0.5, b = (z + Self.half) / Self.cell - 0.5; guard a > 0, b > 0, a < Double(Self.n - 1), b < Double(Self.n - 1) else { return none }
        let i = Int(a), k = Int(b), u = a - Double(i), v = b - Double(k), o = k * Self.n + i; return mix(mix(Double(l[o]), Double(l[o + 1]), u), mix(Double(l[o + Self.n]), Double(l[o + Self.n + 1]), u), v)
    }
    /// How high something flat lies there, over the land.
    func lies(_ x: Double, _ z: Double) -> Double { at(low, x, z, 0) }
    /// How far it is from there to what is in the way.
    func away(_ x: Double, _ z: Double) -> Double { at(far, x, z, 9) }
    /// The way out of it, or away from it.
    func out(_ x: Double, _ z: Double) -> (x: Double, z: Double) { let e = 0.12, a = away(x + e, z) - away(x - e, z), b = away(x, z + e) - away(x, z - e), l = (a * a + b * b).squareRoot(); return l < 1e-6 ? (0, 0) : (a / l, b / l) }
    /// The nearest place with so much room, and if there is none near by, the one that has most.
    func free(_ x: Double, _ z: Double, _ r: Double, within most: Double = 1.6) -> (x: Double, z: Double) {
        if away(x, z) >= r { return (x, z) }; var p = (x: x, z: z)
        for _ in 0..<10 { let d = r - away(p.x, p.z); if d <= 0.004 { return p }; let w = out(p.x, p.z); if w == (0, 0) { break }; p.x += w.x * (d + 0.01); p.z += w.z * (d + 0.01); if hypot(p.x - x, p.z - z) > most { break } }
        var best = (x: x, z: z, good: min(r, away(x, z))); for i in 1...16 { let f = Double(i) * most / 16; for k in 0..<20 { let a = Double(k) * .pi / 10, q = (x + sin(a) * f, z + cos(a) * f), g = min(r, away(q.0, q.1)) - 0.12 * f; if g > best.good + 1e-6 { best = (q.0, q.1, g) } }; if best.good >= r - 0.12 * f - 1e-6 { break } }
        return (best.x, best.z)
    }
}
