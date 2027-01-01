// One surface around soft volumes that run into each other: `skinOver` in maker/form.js. Nearly all the time it takes to grow somebody goes here,
// so this works on plain memory. Only what is near is ever asked.
//
// The field is kept in Float, as in the web version. In which order corners come follows from the order of the loops, and the numbers of the
// web version hold that fast.
import Foundation

/// A round thing: from a to b, thick there as ra and rb, or an egg of radius r at a.
struct Volume {
    let line: Bool, a: V3, d: V3, l2: Double, ra: Double, dr: Double, r: V3, r2: V3, k: Double
    /// Nothing of it is beyond these.
    let lo: V3, hi: V3
    /// Which bone moves it, and how far along the body it begins and ends.
    let bone: Int, at0: Double, at1: Double

    init(from a: V3, to b: V3, _ ra: Double, _ rb: Double, k: Double, bone: Int, at at0: Double, _ at1: Double) {
        let d = b - a, l = d.x * d.x + d.y * d.y + d.z * d.z, R = V3(repeating: max(ra, rb) + k)
        line = true; self.a = a; self.d = d; l2 = l == 0 ? 1e-9 : l; self.ra = ra; dr = rb - ra; r = .zero; r2 = .zero; self.k = k; lo = pointwiseMin(a, b) - R; hi = pointwiseMax(a, b) + R; self.bone = bone; self.at0 = at0; self.at1 = at1
    }
    init(at c: V3, _ r: V3, k: Double, bone: Int, along: Double) { let R = V3(repeating: r.max() + k); line = false; a = c; d = .zero; l2 = 1; ra = 0; dr = 0; self.r = r; r2 = r * r; self.k = k; lo = c - R; hi = c + R; self.bone = bone; at0 = along; at1 = along }

    /// How far off its surface is. Inside it is less than 0.
    @inline(__always) func far(_ p: V3) -> Double {
        let q = p - a
        if line { var t = (q.x * d.x + q.y * d.y + q.z * d.z) / l2; t = t < 0 ? 0 : t > 1 ? 1 : t; let o = q - d * t; return hypot3(o.x, o.y, o.z) - (ra + dr * t) }
        let u = q / r, v = q / r2, x = hypot3(u.x, u.y, u.z), y = hypot3(v.x, v.y, v.z); return y < 1e-6 ? -min(r.x, r.y, r.z) : (x * (x - 1)) / y
    }
}

/// How far off the surface around all of these is.
@inline(__always) func blend(_ ps: UnsafeBufferPointer<Volume>, _ l: [Int32], _ p: V3) -> Double { l.withUnsafeBufferPointer { blend(ps, $0, p) } }
@inline(__always) func blend(_ ps: UnsafeBufferPointer<Volume>, _ l: UnsafeBufferPointer<Int32>, _ p: V3) -> Double {
    var d = 1e3; for i in l { let q = ps[Int(i)].far(p), k = ps[Int(i)].k, h = max(k - abs(d - q), 0) / k; d = min(d, q) - h * h * k * 0.25 }; return d
}

/// put(place, normal, near) makes a corner and says its number; near is which volumes, and how close to it each is: 1 at it and 0 far off.
func skinOver(_ prims: [Volume], cell: Double, soft: Double, put: (V3, V3, [(Int, Double)]) -> UInt32, quad: (UInt32, UInt32, UInt32, UInt32) -> Void) {
    let B = 6; var lo = V3(repeating: 1e9), hi = V3(repeating: -1e9); for p in prims { lo = pointwiseMin(lo, p.lo); hi = pointwiseMax(hi, p.hi) }
    func cells(_ i: Int) -> Int { Int(((hi[i] - lo[i] + cell * 4) / cell / Double(B)).rounded(.up)) * B + 1 }
    let nx = cells(0), ny = cells(1), nz = cells(2), o = lo - V3(repeating: cell * 2), mx = (nx - 1) / B, my = (ny - 1) / B, mz = (nz - 1) / B, m = cell * 2.5, every = Array(0..<Int32(prims.count))
    func at(_ i: Double, _ j: Double, _ k: Double) -> V3 { o + V3(i, j, k) * cell }
    var blocks = [[Int32]?](repeating: nil, count: mx * my * mz)
    let v = UnsafeMutablePointer<Float>.allocate(capacity: nx * ny * nz), made = UnsafeMutablePointer<Int32>.allocate(capacity: nx * ny * nz); defer { v.deallocate(); made.deallocate() }
    v.initialize(repeating: 1, count: nx * ny * nz); made.initialize(repeating: -1, count: nx * ny * nz)
    prims.withUnsafeBufferPointer { ps in
        // The field, in blocks of six. What is far from the surface is only asked once.
        for c in 0..<mz { for b in 0..<my { for a in 0..<mx {
            let p0 = at(Double(a * B), Double(b * B), Double(c * B)) - V3(repeating: m), w = Double(B) * cell + m * 2
            let l = every.filter { let p = ps[Int($0)]; return p.lo.x < p0.x + w && p.hi.x > p0.x && p.lo.y < p0.y + w && p.hi.y > p0.y && p.lo.z < p0.z + w && p.hi.z > p0.z }; if l.isEmpty { continue }
            blocks[a + mx * (b + my * c)] = l
            l.withUnsafeBufferPointer { l in
                let mid = blend(ps, l, p0 + V3(repeating: w / 2)), far = abs(mid) > Double(B) * cell * 1.5 + m
                for k in (c * B)...(c * B + B) { for j in (b * B)...(b * B + B) { let row = nx * (j + ny * k); for i in (a * B)...(a * B + B) { v[row + i] = Float(far ? mid : blend(ps, l, at(Double(i), Double(j), Double(k)))) } } }
            }
        } } }
        // A corner in every cell that the surface goes through: in the middle of where it crosses the edges, and then moved onto it.
        let edges: [(Int, Int)] = [(0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7)], e = cell * 0.6
        let step = (0..<8).map { ($0 & 1) + nx * ((($0 >> 1) & 1) + ny * ($0 >> 2)) }
        var c = [Float](repeating: 0, count: 8), near: [(Int, Double)] = []
        for k in 0..<(nz - 1) { for j in 0..<(ny - 1) { for i in 0..<(nx - 1) {
            let id = i + nx * (j + ny * k); var s = 0; for q in 0..<8 where v[id + step[q]] < 0 { s += 1 }; if s == 0 || s == 8 { continue }
            for q in 0..<8 { c[q] = v[id + step[q]] }
            var x = V3.zero, w = 0.0
            for (a, b) in edges where (c[a] < 0) != (c[b] < 0) {
                let ca = Double(c[a]), t = ca / (ca - Double(c[b])), p = V3(Double(a & 1), Double((a >> 1) & 1), Double(a >> 2)), q = V3(Double(b & 1), Double((b >> 1) & 1), Double(b >> 2)); x += p + (q - p) * t; w += 1
            }
            var p = at(Double(i) + x.x / w, Double(j) + x.y / w, Double(k) + x.z / w), g = V3.zero; let l = blocks[min(mx - 1, i / B) + mx * (min(my - 1, j / B) + my * min(mz - 1, k / B))] ?? every
            l.withUnsafeBufferPointer { l in
                for again in [true, false] {
                    g = V3(blend(ps, l, p + V3(e, 0, 0)) - blend(ps, l, p - V3(e, 0, 0)), blend(ps, l, p + V3(0, e, 0)) - blend(ps, l, p - V3(0, e, 0)), blend(ps, l, p + V3(0, 0, e)) - blend(ps, l, p - V3(0, 0, e)))
                    let much = length(g), steep = much == 0 ? 1 : much; g /= steep; if again { p -= g * (clamp(blend(ps, l, p) / max(steep / (2 * e), 0.4), -cell, cell) * 0.8) }
                }
                let ds = l.map { ps[Int($0)].far(p) }, least = ds.min()!; near = zip(l, ds).map { (Int($0), exp((-($1 - least) / soft) * 3)) }.filter { $0.1 > 0.01 }.largestFirst { round($0.1 / TIE) }
            }
            made[id] = Int32(put(p, g, near))
        } } }
        func join(_ a: Int32, _ b: Int32, _ c: Int32, _ d: Int32, _ flip: Bool) { if a < 0 || b < 0 || c < 0 || d < 0 { return }; if flip { quad(UInt32(a), UInt32(c), UInt32(b), UInt32(d)) } else { quad(UInt32(a), UInt32(b), UInt32(c), UInt32(d)) } }
        let X = 1, Y = nx, Z = nx * ny
        for k in 1..<(nz - 1) { for j in 1..<(ny - 1) { for i in 1..<(nx - 1) {
            let n = i + nx * (j + ny * k), a = v[n] < 0
            if a != (v[n + X] < 0) { join(made[n - Y - Z], made[n - Z], made[n - Y], made[n], !a) }
            if a != (v[n + Y] < 0) { join(made[n - X - Z], made[n - X], made[n - Z], made[n], !a) }
            if a != (v[n + Z] < 0) { join(made[n - X - Y], made[n - Y], made[n - X], made[n], !a) }
        } } }
    }
}
