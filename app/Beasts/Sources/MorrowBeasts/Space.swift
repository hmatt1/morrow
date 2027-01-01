// Vectors, turns and bones: what the web version takes from three.js, and no more. `simd` exists only at Apple's.
import Foundation

public typealias V3 = SIMD3<Double>
public typealias F4 = SIMD4<Float>

@inline(__always) func dot(_ a: V3, _ b: V3) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }
@inline(__always) func cross(_ a: V3, _ b: V3) -> V3 { V3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }
@inline(__always) func length(_ a: V3) -> Double { dot(a, a).squareRoot() }
/// Nothing stays nothing.
@inline(__always) func normalize(_ a: V3) -> V3 { let l = length(a); return l > 0 ? a * (1 / l) : a }
@inline(__always) func lerp(_ a: V3, _ b: V3, _ k: Double) -> V3 { a + (b - a) * k }
@inline(__always) func hypot3(_ x: Double, _ y: Double, _ z: Double) -> Double { (x * x + y * y + z * z).squareRoot() }
let UP = V3(0, 1, 0), AHEAD = V3(0, 0, 1)

/// v turned round an axis of length 1.
func rotate(_ v: V3, axis: V3, by a: Double) -> V3 { Quat(axis: axis, angle: a).apply(v) }

/// A turn in space: x, y, z, w.
struct Quat: Sendable {
    var v = SIMD4<Double>(0, 0, 0, 1)
    init() {}
    init(axis: V3, angle: Double) { let s = sin(angle / 2); v = [axis.x * s, axis.y * s, axis.z * s, cos(angle / 2)] }
    /// First round z, then x, then y: nod, turn and tilt of a head.
    init(nod x: Double, turn y: Double, tilt z: Double) {
        let c1 = cos(x / 2), c2 = cos(y / 2), c3 = cos(z / 2), s1 = sin(x / 2), s2 = sin(y / 2), s3 = sin(z / 2)
        v = [s1 * c2 * c3 + c1 * s2 * s3, c1 * s2 * c3 - s1 * c2 * s3, c1 * c2 * s3 - s1 * s2 * c3, c1 * c2 * c3 + s1 * s2 * s3]
    }
    func apply(_ p: V3) -> V3 { let q = V3(v.x, v.y, v.z), t = cross(q, p) * 2; return p + t * v.w + cross(q, t) }
    /// First b, then a.
    static func * (a: Quat, b: Quat) -> Quat { let p = V3(a.v.x, a.v.y, a.v.z), q = V3(b.v.x, b.v.y, b.v.z), c = q * a.v.w + p * b.v.w + cross(p, q); var r = Quat(); r.v = [c.x, c.y, c.z, a.v.w * b.v.w - dot(p, q)]; return r }
}

/// Three axes and a place: where a bone is. As a matrix its columns are x, y, z and at, over a last row of 0 0 0 1.
public struct Bone: Sendable, Equatable {
    public var x, y, z, at: V3
    public init(x: V3 = V3(1, 0, 0), y: V3 = V3(0, 1, 0), z: V3 = V3(0, 0, 1), at: V3 = .zero) { self.x = x; self.y = y; self.z = z; self.at = at }
    /// The axes, broad and high as much as it says.
    init(at p: V3, _ x: V3, _ y: V3, _ z: V3, broad: Double = 1, high: Double? = nil) { self.init(x: x * broad, y: y * (high ?? broad), z: z, at: p) }
    init(at p: V3, _ q: Quat) { self.init(x: q.apply(V3(1, 0, 0)), y: q.apply(V3(0, 1, 0)), z: q.apply(V3(0, 0, 1)), at: p) }
    /// From p to q, looking forwards.
    init(from p: V3, to q: V3, looking f: V3) {
        let y = normalize(q - p); var z = f - y * dot(f, y); if dot(z, z) < 1e-5 { z = UP - y * y.y }
        z = normalize(z); self.init(x: cross(y, z), y: y, z: z, at: p)
    }
    @inline(__always) func turn(_ v: V3) -> V3 { x * v.x + y * v.y + z * v.z }
    @inline(__always) func place(_ p: V3) -> V3 { turn(p) + at }
    static func * (a: Bone, b: Bone) -> Bone { Bone(x: a.turn(b.x), y: a.turn(b.y), z: a.turn(b.z), at: a.place(b.at)) }
    /// The way back.
    var inverse: Bone {
        let c0 = cross(y, z), c1 = cross(z, x), c2 = cross(x, y), d = 1 / dot(x, c0)
        let r0 = c0 * d, r1 = c1 * d, r2 = c2 * d // the rows
        return Bone(x: V3(r0.x, r1.x, r2.x), y: V3(r0.y, r1.y, r2.y), z: V3(r0.z, r1.z, r2.z), at: V3(-dot(r0, at), -dot(r1, at), -dot(r2, at)))
    }
}

/// Put into a large struct it makes the compiler hand that on by its address. Without it a debug build loads the whole of it for every small thing that
/// is asked of it, and each of these copies has its own place in the frame: one play took 190 KB of stack like that, and Apple gives a thread 512.
/// What makes the difference is that nobody knows how large an `any` is before the program runs. There is never anything in it.
struct ByAddress: Sendable { private let nothing: (any Sendable)? = nil }
