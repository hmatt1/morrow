// Ground: a height for every place, kept in a grid, and what feet leave behind on it. base/land.js of the web version.
import Foundation

/// Smooth noise over the ground, 0..1.
func rough(_ x: Double, _ z: Double) -> Double {
    let i = x.rounded(.down), j = z.rounded(.down), f = x - i, g = z - j
    let u = f * f * f * (f * (f * 6 - 15) + 10), v = g * g * g * (g * (g * 6 - 15) + 10)
    func h(_ x: Double, _ y: Double) -> Double { sinChance(x * 127.1 + y * 311.7) }
    return (h(i, j) * (1 - u) + h(i + 1, j) * u) * (1 - v) + (h(i, j + 1) * (1 - u) + h(i + 1, j + 1) * u) * v
}
/// Hills: several sizes of it, about -1..1.
func hills(_ x: Double, _ z: Double, _ octaves: Int = 4) -> Double {
    var a = 0.5, s = 0.0, f = 1.0
    for i in 0..<octaves { s += a * (rough(x * f + Double(i) * 17.3, z * f - Double(i) * 9.1) * 2 - 1); a *= 0.5; f *= 2.03 }
    return s
}

public struct Land: Sendable {
    /// The world is a square this wide around 0, and its heights are kept at n by n points.
    public let size: Double, n: Int
    public let d: [Float]

    public init(size: Double, cells n: Int, height: (Double, Double) -> Double) {
        self.size = size; self.n = n
        d = [Float](unsafeUninitializedCapacity: n * n) { to, count in
            for j in 0..<n { for i in 0..<n { to[j * n + i] = Float(height((Double(i) / Double(n - 1) - 0.5) * size, (Double(j) / Double(n - 1) - 0.5) * size)) } }
            count = n * n
        }
    }

    /// The height at a place. The same between the points of the grid as the shader sees it, so feet stand on what is drawn.
    public func y(_ x: Double, _ z: Double) -> Double {
        let m = Double(n - 1), u = clamp((x / size + 0.5) * m, 0, m - 0.001), v = clamp((z / size + 0.5) * m, 0, m - 0.001)
        let i = Int(u), j = Int(v), f = u - Double(i), g = v - Double(j), k = j * n + i
        return (Double(d[k]) * (1 - f) + Double(d[k + 1]) * f) * (1 - g) + (Double(d[k + n]) * (1 - f) + Double(d[k + n + 1]) * f) * g
    }
    public func normal(_ x: Double, _ z: Double, _ e: Double = 0.25) -> V3 {
        normalize(V3(y(x - e, z) - y(x + e, z), 2 * e, y(x, z - e) - y(x, z + e)))
    }
    /// Where somebody looks at the ground, from a place along a way, or nil if that is the sky.
    func hit(_ o: V3, _ d: V3, far: Double = 90) -> V3? {
        var t = 0.5, was = 0.0
        func under(_ t: Double) -> Double { o.y + d.y * t - y(o.x + d.x * t, o.z + d.z * t) }
        while t < far {
            let h = under(t)
            if h < 0 { for _ in 0..<12 { let m = (was + t) / 2; if under(m) < 0 { t = m } else { was = m } }; let p = o + d * t; return V3(p.x, y(p.x, p.z), p.z) }
            was = t; t += max(0.12, h * 0.5)
        }
        return nil
    }
    /// For shaders, four numbers a point: height, slope along x, slope along z, and 1.
    public func slopes() -> [Float] {
        var t = [Float](repeating: 1, count: n * n * 4); let e = size / Double(n - 1) * 2
        func q(_ a: Int, _ b: Int) -> Double { Double(d[min(max(b, 0), n - 1) * n + min(max(a, 0), n - 1)]) }
        for j in 0..<n { for i in 0..<n {
            let k = (j * n + i) * 4
            t[k] = d[j * n + i]; t[k + 1] = Float((q(i + 1, j) - q(i - 1, j)) / e); t[k + 2] = Float((q(i, j + 1) - q(i, j - 1)) / e)
        } }
        return t
    }
    /// The ground as a mesh that is fine near the middle and coarse far off.
    func mesh(rings: Int, around: Int, far: Double, near: Double = 0.3, power: Double = 1.55, center: (Double, Double)) -> Mesh {
        var m = Mesh()
        for r in 0...rings { for a in 0..<around {
            let R = r == 0 ? 0 : near + (far - near) * pow(Double(r) / Double(rings), power), t = Double(a) / Double(around) * .pi * 2 + Double(r % 2) * (.pi / Double(around))
            let x = center.0 + cos(t) * R, z = center.1 + sin(t) * R
            m.vertices.append(Vertex(V3(x, y(x, z), z), normal(x, z, max(0.2, R * 0.02))))
        } }
        for r in 0..<rings { for a in 0..<around {
            let b = (a + 1) % around, i = r * around + a, j = r * around + b, k = i + around, l = j + around
            m.indices += (r % 2 == 1 ? [i, l, k, i, j, l] : [i, j, k, j, l, k]).map(UInt32.init)
        } }
        return m
    }
}

/// What feet leave behind, for the grass and the ground to read: pressed down just now (it rises again), and worn for good (paths).
public struct Tracks: Sendable {
    public static let n = 512
    /// Two bytes a place: pressed, worn.
    public private(set) var bytes = [UInt8](repeating: 0, count: n * n * 2)
    private var fresh = [Float](repeating: 0, count: n * n), live: [Int] = []
    let size: Double, heal: Double
    /// Rows and columns that changed since `taken()`.
    private var dirty: (x0: Int, y0: Int, x1: Int, y1: Int)?

    init(size: Double, heal: Double = 9) { self.size = size; self.heal = heal }

    private func each(_ x: Double, _ z: Double, _ r: Double, _ f: (Int, Double) -> Void) {
        let n = Self.n, s = Double(n) / size, u = (x + size / 2) * s, v = (z + size / 2) * s, k = r * s
        let i0 = max(0, Int((u - k).rounded(.down))), i1 = min(n - 1, Int((u + k).rounded(.down))), j0 = max(0, Int((v - k).rounded(.down))), j1 = min(n - 1, Int((v + k).rounded(.down)))
        guard i0 <= i1, j0 <= j1 else { return }
        for j in j0...j1 { for i in i0...i1 {
            let a = Double(i) + 0.5 - u, b = Double(j) + 0.5 - v, d = (a * a + b * b).squareRoot() / k
            if d < 1 { f(j * n + i, 1 - d * d) }
        } }
    }
    mutating func press(_ x: Double, _ z: Double, _ r: Double, _ how: Double = 1) {
        var found: [(Int, Float)] = []; each(x, z, r) { found.append(($0, Float($1 * how))) }
        for (k, w) in found { if fresh[k] == 0 { live.append(k) }; fresh[k] = max(fresh[k], w) }
    }
    /// A path from point to point.
    mutating func wear(_ points: [(Double, Double)], _ r: Double) {
        var found: [(Int, Double)] = []
        for (p, q) in zip(points, points.dropFirst()) {
            let dx = q.0 - p.0, dz = q.1 - p.1, n = Int(((dx * dx + dz * dz).squareRoot() / (r * 0.4)).rounded(.up))
            for k in 0...n { let t = Double(k) / Double(n); each(p.0 + dx * t, p.1 + dz * t, r) { found.append(($0, $1)) } }
        }
        for (k, w) in found { wear(at: k, UInt8(max(Double(bytes[k * 2 + 1]), min(1, w * 1.6) * 255))) }
    }
    mutating func wear(at i: Int, _ worn: UInt8) { bytes[i * 2 + 1] = worn; touch(i) }
    /// Whoever draws this may still have the tracks of another world that was here before.
    mutating func all() { dirty = (0, 0, Self.n - 1, Self.n - 1) }
    /// Nobody has ever gone there.
    mutating func forget() { for i in 0..<(Self.n * Self.n) where bytes[i * 2 + 1] > 0 { wear(at: i, 0) } }
    mutating func step(_ dt: Double) {
        let k = Float(exp(-dt / heal))
        for i in live {
            fresh[i] *= k; if fresh[i] < 0.01 { fresh[i] = 0 }
            set(i, UInt8(fresh[i] * 255))
        }
        live.removeAll { fresh[$0] == 0 }
    }
    /// Something takes them: so much of each a second, by where it is.
    mutating func fade(_ dt: Double, _ much: (Double, Double) -> Double) {
        let n = Double(Self.n); for i in live { let k = much(((Double(i % Self.n) + 0.5) / n - 0.5) * size, ((Double(i / Self.n) + 0.5) / n - 0.5) * size); if k > 0 { fresh[i] *= Float(exp(-dt * k)) } }
    }
    mutating func set(_ i: Int, _ pressed: UInt8) {
        bytes[i * 2] = pressed; touch(i)
    }
    private mutating func touch(_ i: Int) {
        let x = i % Self.n, y = i / Self.n, d = dirty ?? (x, y, x, y)
        dirty = (min(d.x0, x), min(d.y0, y), max(d.x1, x), max(d.y1, y))
    }
    /// The part that changed, once.
    mutating func taken() -> Patch? {
        guard let d = dirty else { return nil }
        dirty = nil; var b: [UInt8] = []; b.reserveCapacity((d.x1 - d.x0 + 1) * (d.y1 - d.y0 + 1) * 2)
        for y in d.y0...d.y1 { b += bytes[((y * Self.n + d.x0) * 2)..<((y * Self.n + d.x1 + 1) * 2)] }
        return Patch(x: d.x0, y: d.y0, width: d.x1 - d.x0 + 1, height: d.y1 - d.y0 + 1, bytes: b)
    }
    public struct Patch: Sendable { public let x, y, width, height: Int; public let bytes: [UInt8] }
}
