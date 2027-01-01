// Numbers that move like something alive, and repeatable chance. base/motion.js and the hash of wild/kit/wind.js of the web version.
// Everything is reckoned in Double, as JavaScript does, and becomes Float only for the graphics card.
import Foundation

public typealias V3 = SIMD3<Double>

func clamp(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { x < a ? a : x > b ? b : x }
func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t) }
/// Goes to a target by a share per second that doesn't depend on the frame rate.
func toward(_ x: Double, _ to: Double, _ rate: Double, _ dt: Double) -> Double { x + (to - x) * (1 - exp(-rate * dt)) }

/// Repeatable chance. The same seed gives the same numbers as `random(seed)` in the web version.
public struct Chance: Sendable {
    private var s: UInt32
    public init(_ seed: UInt32 = 1) { s = seed }
    /// 0..1
    public mutating func next() -> Double {
        s &+= 0x6d2b_79f5
        var t = (s ^ (s >> 15)) &* (1 | s)
        t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }
    public mutating func next(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
}

/// Chance of a place, 0..1, made of whole numbers only, so that the shaders (`chance` in Look.h) come to the same on every graphics card.
/// Places nearer to each other than 1/256 get the same number.
func hash(_ x: Double, _ y: Double) -> Double {
    let a = UInt32(truncatingIfNeeded: Int64((x * 256 + 0.5).rounded(.down))) &* 1_597_334_677
    let b = UInt32(truncatingIfNeeded: Int64((y * 256 + 0.5).rounded(.down))) &* 3_812_015_801
    var n = (a ^ b) &* 1_597_334_677
    n ^= n >> 15
    n = n &* 2_246_822_519
    return Double(n >> 8) / 16_777_216
}

/// Chance from sin, as the web version has it where only the processor asks.
func sinChance(_ x: Double) -> Double { let s = sin(x) * 43758.5453; return s - s.rounded(.down) }

/// Smooth wandering between -1 and 1.
func wander(_ t: Double, _ seed: Double = 0) -> Double {
    let i = t.rounded(.down), f = t - i, u = f * f * (3 - 2 * f)
    return (sinChance((i + seed * 57.3) * 127.1) * (1 - u) + sinChance((i + 1 + seed * 57.3) * 127.1) * u) * 2 - 1
}

/// A spring. `hz` is how quick it is, `damp` how soon it is still: 1 never overshoots. Exact for any dt, so it can't explode.
public struct Spring: Sendable {
    public var x: Double, v = 0.0, to: Double, hz: Double, damp: Double
    public init(_ x: Double = 0, hz: Double = 2, damp: Double = 0.5) { self.x = x; to = x; self.hz = hz; self.damp = damp }
    public mutating func set(_ x: Double) { self.x = x; to = x; v = 0 }
    @discardableResult public mutating func step(_ dt: Double, _ goal: Double? = nil) -> Double {
        if let goal { to = goal }
        let w = hz * 2 * .pi, z = damp, y = x - to
        if z < 0.999 {
            let d = w * (1 - z * z).squareRoot(), e = exp(-z * w * dt), c = cos(d * dt), s = sin(d * dt)
            x = to + e * (y * c + (v + z * w * y) / d * s)
            v = e * (v * c - (z * w * v + w * w * y) / d * s)
        } else {
            let e = exp(-w * dt), b = v + w * y
            x = to + (y + b * dt) * e
            v = (v - w * b * dt) * e
        }
        return x
    }
}

/// Smooth noise as a picture, 256 by 256, one number each, 64 cells across and without a seam: for `soft` in Look.h.
public func noisePicture() -> [Float] {
    let n = 256, cells = 64
    func h(_ x: Int, _ y: Int) -> Double { sinChance(Double(x % cells) * 41.3 + Double(y % cells) * 289.1) }
    return (0..<(n * n)).map { k in
        let x = Double(k % n) / 4, y = Double(k / n) / 4, a = Int(x), b = Int(y), s = { (v: Double) in v * v * (3 - 2 * v) }, u = s(x - Double(a)), v = s(y - Double(b))
        return Float((h(a, b) * (1 - u) + h(a + 1, b) * u) * (1 - v) + (h(a, b + 1) * (1 - u) + h(a + 1, b + 1) * u) * v)
    }
}

// Vectors and matrices, no more than is needed here. `simd` exists only at Apple's.
@inline(__always) func dot(_ a: V3, _ b: V3) -> Double { (a * b).sum() }
func cross(_ a: V3, _ b: V3) -> V3 { V3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }
func length(_ a: V3) -> Double { dot(a, a).squareRoot() }
func normalize(_ a: V3) -> V3 { let l = length(a); return l > 0 ? a / l : a }

/// Four columns, as the shaders have them.
public struct Matrix: Sendable, Equatable {
    public var a, b, c, d: SIMD4<Double>
    public init(_ a: SIMD4<Double>, _ b: SIMD4<Double>, _ c: SIMD4<Double>, _ d: SIMD4<Double>) { self.a = a; self.b = b; self.c = c; self.d = d }
    public static func * (m: Matrix, v: SIMD4<Double>) -> SIMD4<Double> { m.a * v.x + m.b * v.y + (m.c * v.z + m.d * v.w) }
    public static func * (m: Matrix, n: Matrix) -> Matrix { Matrix(m * n.a, m * n.b, m * n.c, m * n.d) }
    /// From the world to an eye that looks along -back.
    public static func view(eye: V3, right r: V3, up u: V3, back b: V3) -> Matrix {
        Matrix([r.x, u.x, b.x, 0], [r.y, u.y, b.y, 0], [r.z, u.z, b.z, 0], [-dot(r, eye), -dot(u, eye), -dot(b, eye), 1])
    }
}

/// A turn in space.
public struct Turn: Sendable {
    public var v: SIMD4<Double>
    public init(_ v: SIMD4<Double> = [0, 0, 0, 1]) { self.v = v }
    public init(axis: V3, angle: Double) { let s = sin(angle / 2); v = [axis.x * s, axis.y * s, axis.z * s, cos(angle / 2)] }
    /// First b, then a.
    public static func * (a: Turn, b: Turn) -> Turn {
        let p = V3(a.v.x, a.v.y, a.v.z), q = V3(b.v.x, b.v.y, b.v.z), c = q * a.v.w + p * b.v.w + cross(p, q), w = a.v.w * b.v.w - dot(p, q)
        let r = SIMD4(c.x, c.y, c.z, w); return Turn(r / (r * r).sum().squareRoot())
    }
    public func apply(_ p: V3) -> V3 { let q = V3(v.x, v.y, v.z), t = cross(q, p) * 2; return p + t * v.w + cross(q, t) }
}
