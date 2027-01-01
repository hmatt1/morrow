// The coat: maker/hair.js. Few, broad locks. Each is a short rope with a will of its own. It wants to lie as it grew, it falls, and the wind
// takes it. A thin coat is only a ruff. A thick one lies in rows, like thatch, the lowest first, and may hang before a face and part for somebody.
import Foundation

struct Lock: Sendable {
    /// On which piece of the spine it grows, or on the head. Where, which way, and what its outside is, at rest in the space of the body.
    var node: Int?
    var at: V3, dir: V3, out: V3, len: Double, wide: Double, paint: Tones
    var stiff = 0.2, fall = 1.0, take = 1.0, own = 0.4, part = 0.0
}

extension Plan {
    /// Which locks it has.
    func locks(_ seed: UInt32 = 5) -> [Lock] {
        let c = coat; if c < 0.18 && age.aged <= 0.3 { return [] }
        var rand = Chance(seed), out: [Lock] = []; let T = rest.T, D = rest.D, up = leaning < 0.45, nt = Double(NT)
        /// `more` says what is particular about it. Which color it has is drawn, also where that is settled already: the order of chance is part of it.
        func put(_ node: Int?, _ at: V3, _ dir: V3, _ o: V3, _ len: Double, _ wide: Double, marked: Bool = false, _ more: (inout Lock) -> Void = { _ in }) {
            let p = marked ? paint.second : rand.next() < 0.34 ? paint.lock : paint.body, long = len * mix(0.88, 1.12, rand.next()), broad = wide * mix(0.88, 1.15, rand.next())
            var l = Lock(node: node, at: at, dir: normalize(dir), out: normalize(o), len: long, wide: broad, paint: p); more(&l); out.append(l)
        }
        // Fur is marked like the skin under it, if the data says what its marks are like: more of it, because every lock hides a part of the next.
        func mark(_ u: Double, _ v: Double) -> Bool { marking.map { marked(u, v, much: min(1, pattern * 1.25), like: $0, bands: bands) } ?? false }
        func on(_ t: Double, _ a: Double, _ k: Double) -> (n: Int, o: V3, p: V3) {
            let n = min(NT - 1, Int(t.rounded(.down))), f = t - Double(n), o = D[n] * cos(a) + cross(D[n], T[n]) * sin(a); return (n, o, lerp(rest.p[n], rest.p[n + 1], f) + o * (mix(r[n], r[n + 1], f) * k))
        }
        // The old have a white beard, and brows over their eyes, if they have any.
        if age.aged > 0.3 {
            let w = paint.cream, m = mouthAt ?? V3(headC.x, headC.y - headR * 0.5, headC.z + headR * 0.6), r1 = snout?.r1 ?? headR * 0.5, l = headR * mix(0.5, 1.35, age.aged)
            for k in 0..<5 { let x = Double(k - 2) / 2, ax = abs(x); put(nil, V3(m.x + x * r1 * 0.72, m.y - r1 * (0.72 - 0.2 * ax), m.z - r1 * (0.25 + 0.5 * ax)), V3(x * 0.3, -1, 0.12), V3(x * 0.7, 0.1, 1), l * (1 - 0.34 * ax), headR * 0.4) { $0.stiff = 0.24; $0.paint = w; $0.own = 0.3 } }
            for e in eyes.prefix(4) { if let d = e.d, pool[e.part].side != 0 { let s = pool[e.part].side; put(nil, headC + d * e.out + V3(-s * e.r * 0.5, e.r * 1.05, e.r * 0.25), V3(s, -0.16, 0.25), V3(s * 0.3, 0.5, 1), e.r * 2.1, e.r * 0.72) { $0.stiff = 0.6; $0.fall = 0.5; $0.paint = w; $0.own = 0.3 } } }
        }
        if c < 0.18 { return out }
        if c < 0.58 { // a ruff
            let n = 7, l = S * mix(0.16, 0.36, smooth(0.18, 0.58, c))
            for k in 0..<n { let a = .pi + mix(-1.25, 1.25, Double(k) / Double(n - 1)), q = on(nt * 0.985, a, 0.92), d: V3 = q.o * 0.6 + V3(0, -0.8, 0) + T[q.n] * -0.15; put(q.n, q.p, d, q.o, l * (k % 2 == 1 ? 0.86 : 1), l * 0.72) { $0.stiff = 0.7; $0.fall = 0.6; $0.own = 0.3 } }
            return out
        }
        // Thatch.
        let rows = Int(clamp(round(L / (R * (up ? 0.72 : 0.46))), 4, long ? 12 : 8)), l = S * mix(0.34, up ? 1.25 : 0.46, smooth(0.5, 1, c)), w = R * (up ? 0.95 : 0.72), rings: [(Double, Double)] = up ? [(2.9, 0.8), (2.2, 0.95), (1.5, 1), (0.8, 1), (0.15, 0.95)] : [(1.95, 0.9), (1.4, 1), (0.86, 1), (0.34, 0.92)]
        for i in 0..<rows {
            let f = Double(i) / Double(rows - 1), t = mix(0.04, 1, f) * nt * 0.999
            for (a, k) in rings {
                for s in a > 2.7 || a < 0.2 ? [rand.next() < 0.5 ? 1.0 : -1] : [-1, 1] {
                    let q = on(t, a * s + (rand.next() - 0.5) * 0.1, 0.94), d: V3 = q.o * 0.45 + V3(0, -(up ? 0.75 : 0.55 + 0.4 * sin(a)), 0) + T[q.n] * (up ? 0 : -0.5)
                    put(q.n, q.p, d, V3(q.o.x, max(0.05, q.o.y), q.o.z), l * k * (up ? mix(0.62, 1, f) : 1), w, marked: mark(t / Double(N), cos(a)))
                }
            }
        }
        // Round the neck, and over the head.
        for k in 0..<9 { let a = mix(-2.3, 2.3, Double(k) / 8), n = N - 1, o = D[n] * cos(a) + cross(D[n], T[n]) * sin(a); put(n, rest.p[n] + o * (r[n] * 0.9), o * 0.5 + V3(0, -1, 0), o + V3(0, 0.1, 0), S * mix(0.3, 0.62, c), R * 0.5) }
        if detail < 1 { out = out.enumerated().filter { $0.offset % 5 < 3 }.map { var l = $0.element; l.wide *= 1.45; return l } } // fewer and broader
        let veil = smooth(0.7, 0.95, c)
        for k in 0..<9 {
            let x = mix(-0.8, 0.8, Double(k) / 8), ax = abs(x), before = ax < 0.62, long = headR * mix(before ? 0.8 : 1.3, before ? 2.3 : up ? 4.2 : 2.6, veil) * (1 - ax * 0.2)
            put(nil, headC + V3(x * headR * 0.9, headR * (0.86 - ax * 0.3), headR * mix(0.36, 0, ax)), V3(x * 0.7, -0.35 - ax * 0.5, before ? 0.85 * veil + 0.15 : 0.1), V3(x * 0.9, 0.3, 1), long, headR * (before ? 0.5 : 0.8)) { $0.part = before ? (x < 0 ? -1 : 1) * (1.15 - ax) : 0; $0.stiff = 0.06; $0.take = 2; $0.fall = 0.8; $0.own = 0.5 }
        }
        return out
    }
}

/// The locks as they move. Their points are kept in Float, as in the web version.
struct Hair: Sendable {
    let locks: [Lock], n: Int
    private let a: [V3], d: [V3], u: [V3]
    private(set) var p: [Float], o: [Float]
    /// How far it has parted before its face.
    var part = 0.0
    private var fresh = true
    /// Two corners for each point of each lock: where, and which way they look.
    private(set) var at: [SIMD3<Float>], out: [SIMD3<Float>]

    init?(_ P: Plan) {
        locks = P.locks(); if locks.isEmpty { return nil }; n = (P.size > 0.6 ? 6 : 5) + 1
        func own(_ l: Lock, _ v: V3) -> V3 { guard let k = l.node else { return v }; let T = P.rest.T[k], D = P.rest.D[k]; return V3(dot(v, cross(D, T)), dot(v, D), dot(v, T)) }
        a = locks.map { l in own(l, l.at - (l.node.map { P.rest.p[$0] } ?? P.headC)) }; d = locks.map { own($0, $0.dir) }; u = locks.map { own($0, $0.out) }
        p = Array(repeating: 0, count: locks.count * n * 3); o = p; at = Array(repeating: .zero, count: locks.count * n * 2); out = at
    }

    /// balls: what hair can't go into, x, y, z and how large.
    mutating func step(_ dt: Double, _ t: Double, _ wind: SIMD2<Double>, _ balls: [SIMD4<Double>], _ rig: Rig, _ ground: Ground, puffed: Double) {
        let h = min(dt, 1 / 30), h2 = h * h, first = fresh, W = (wind.x * wind.x + wind.y * wind.y).squareRoot(), m = rig.headM, n = n, last = Double(n - 1); fresh = false
        p.withUnsafeMutableBufferPointer { p in o.withUnsafeMutableBufferPointer { o in
            func at(_ i: Int) -> V3 { V3(Double(p[i]), Double(p[i + 1]), Double(p[i + 2])) }
            func set(_ i: Int, _ v: V3) { p[i] = Float(v.x); p[i + 1] = Float(v.y); p[i + 2] = Float(v.z) }
            for (i, l) in locks.enumerated() {
                let sg = l.len / last, b: Bone; if let k = l.node { b = Bone(x: rig.X[k], y: rig.D[k], z: rig.T[k], at: rig.spine[k]) } else { b = Bone(x: m.x, y: m.y, z: m.z, at: rig.head) }
                let A = b.turn(a[i]) + b.at, B = b.turn(d[i]), r = i * n * 3, flut = 1 + 0.35 * sin(t * 9 + Double(i) * 1.7) * min(1, W), pt = l.part != 0 ? l.part * part * 48 * h2 : 0; set(r, A)
                for k in 1..<n {
                    let q = r + k * 3, f = Double(k) / last; if first { set(q, A + B * (sg * Double(k))); for c in 0..<3 { o[q + c] = p[q + c] }; continue }
                    if pt != 0 { set(q, at(q) + V3(b.x.x * pt * f, 0.2 * abs(pt) * f, b.x.z * pt * f)) }
                    let now = at(q), v = (now - V3(Double(o[q]), Double(o[q + 1]), Double(o[q + 2]))) * 0.9, take = 26 * f * l.take; for c in 0..<3 { o[q + c] = p[q + c] }
                    let lift = -9 * l.fall + W * W * 9 * f + W * 5 * sin(t * 7 + Double(i + k)); set(q, now + V3(v.x + wind.x * take * flut * h2, v.y + lift * h2, v.z + wind.y * take * flut * h2))
                }
                for again in [false, true] { for k in 1..<n {
                    let q = r + k * 3, s = (l.stiff + (0.85 - l.stiff) * puffed * 0.55) * (1 - 0.75 * (Double(k) / Double(n))) * 0.55, before = at(q - 3); var x = at(q); x += (before + B * sg - x) * s
                    for b in balls { let c = V3(b.x, b.y, b.z), o = x - c, l = dot(o, o); if l < b.w * b.w { x = c + o * (b.w / (l + 1e-6).squareRoot()) } }
                    let e = x - before; x = before + e * (sg / (dot(e, e).squareRoot() + 1e-6)); if again && Double(k) > Double(n) / 2 { x.y = max(x.y, ground.y(x.x, x.z) + 0.02) }; set(q, x)
                } }
                // A ribbon along it. It is lit as part of the whole body, with a little of its own.
                let U = b.turn(u[i])
                for k in 0..<n {
                    let q = r + k * 3, a = k < n - 1 ? q : q - 3, tv = at(a + 3) - at(a), t1 = Double(k) / last; var s = cross(tv, U); s *= (l.wide * 0.5 * pow(sin(.pi * min(1, 0.24 + t1 * 0.76)), 0.62)) / (dot(s, s).squareRoot() + 1e-6)
                    let c = at(q), v = (i * n + k) * 2; self.at[v] = SIMD3<Float>(c - s); self.at[v + 1] = SIMD3<Float>(c + s)
                    let w = cross(s, tv), o = SIMD3<Float>(U + w * (l.own / (dot(w, w).squareRoot() + 1e-6) * (dot(w, U) < 0 ? -1 : 1))); out[v] = o; out[v + 1] = o
                }
            }
        } }
    }
}

/// Skin between two parts that have joined: a sheet from one line of bones to the other, hollow at its edge. `Web` in maker/skin.js.
struct Web: Sendable {
    static let I = 9, J = 6
    /// Which of the rig's `hanging` it lies between.
    let a: Int, b: Int
    private(set) var at = [SIMD3<Float>](repeating: .zero, count: 70), out = [SIMD3<Float>](repeating: .zero, count: 70)
    init(_ a: Int, _ b: Int) { self.a = a; self.b = b }

    /// Two of the same row: those the body says have joined, or if it says nothing those near each other with enough skin that went the same way.
    static func between(_ rig: Rig) -> [Web] {
        let j = rig.hanging.indices.filter { let q = rig.hanging[$0].q; return (q.joining >= 0.5 || rig.P.data.joined != nil) && q.host == nil }.smallestFirst { rig.hanging[$0].q.along }; var all: [Web] = []
        for (i, a) in j.enumerated() { let q = rig.hanging[a].q; if let b = j[(i + 1)...].first(where: { let o = rig.hanging[$0].q; return o.region == q.region && o.way == q.way && (o.side == q.side || o.side == 0 || q.side == 0) && (rig.P.data.joined?.contains([o.id, q.id]) ?? (abs(o.along - q.along) < 0.45)) }) { all.append(Web(a, b)) } }
        return all
    }
    mutating func step(_ rig: Rig) {
        let A = rig.hanging[a].pts, B = rig.hanging[b].pts, I = Self.I, J = Self.J
        func on(_ l: [V3], _ t: Double) -> V3 { let x = min(Double(l.count) - 1.0001, t * Double(l.count - 1)), i = Int(x); return lerp(l[i], l[i + 1], x - Double(i)) }
        for i in 0...I { for j in 0...J { let v = Double(j) / Double(J), u = (Double(i) / Double(I)) * (0.94 - 0.55 * sin(.pi * v) * 0.42); at[i * (J + 1) + j] = SIMD3<Float>(lerp(on(A, u), on(B, u), v)) } }
        for i in 0...I { for j in 0...J {
            func k(_ x: Int, _ y: Int) -> V3 { V3(at[min(I, max(0, x)) * (J + 1) + min(J, max(0, y))]) }
            var n = normalize(cross(k(i + 1, j) - k(i - 1, j), k(i, j + 1) - k(i, j - 1))); if n.y < 0 { n = -n }; out[i * (J + 1) + j] = SIMD3<Float>(n)
        } }
    }
}
