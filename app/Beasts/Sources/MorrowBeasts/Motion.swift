// Numbers that move like something alive, and repeatable chance: base/motion.js of the web version, and the hash of wild/kit/wind.js.
// Everything is reckoned in Double, as JavaScript does, and becomes Float only in what is handed to the graphics card.
import Foundation

@inline(__always) func clamp(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { x < a ? a : x > b ? b : x }
@inline(__always) func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
/// Also the wrong way round, a > b: then it falls.
@inline(__always) func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t) }
/// Goes to a target by a share per second that doesn't depend on the frame rate.
func toward(_ x: Double, _ to: Double, _ rate: Double, _ dt: Double) -> Double { x + (to - x) * (1 - exp(-rate * dt)) }
/// As `Math.round`: halves go up.
func round(_ x: Double) -> Double { (x + 0.5).rounded(.down) }
/// As `Math.sign`: 0 for 0.
func sign(_ x: Double) -> Double { x > 0 ? 1 : x < 0 ? -1 : 0 }
/// Where something is on a circle of 1, from 0.
func turn(_ x: Double) -> Double { (x.truncatingRemainder(dividingBy: 1) + 1).truncatingRemainder(dividingBy: 1) }
/// How far `around` is from the middle, -0.5 to 0.5.
func aside(_ around: Double) -> Double { (around + 0.5).truncatingRemainder(dividingBy: 1) - 0.5 }
/// An angle within half a turn to either side.
func angle(_ x: Double) -> Double { atan2(sin(x), cos(x)) }

/// Repeatable chance. The same seed gives the same numbers as `random(seed)` in the web version. The order in which it is asked is part of it.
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

private func whole(_ v: Double, _ k: UInt32) -> UInt32 { UInt32(truncatingIfNeeded: Int64((v * 256 + 0.5).rounded(.down))) &* k }
/// Chance of a place, 0..1, out of whole numbers, so that every graphics card comes to the same.
func hash(_ x: Double, _ y: Double) -> Double {
    var n = (whole(x, 1_597_334_677) ^ whole(y, 3_812_015_801)) &* 1_597_334_677
    n ^= n >> 15; n = n &* 2_246_822_519
    return Double(n >> 8) / 16_777_216
}
/// The same for a place in space: three numbers.
func hash(_ p: V3) -> V3 {
    var n = (whole(p.x, 1_597_334_677) ^ whole(p.y, 3_812_015_801) ^ whole(p.z, 2_798_796_415)) &* 1_597_334_677
    n ^= n >> 15
    func one(_ k: UInt32) -> Double { var o = n &* k; o ^= o >> 13; return Double(o >> 8) / 16_777_216 }
    return V3(one(2_246_822_519), one(3_266_489_917), one(668_265_263))
}

/// Smooth wandering between -1 and 1.
func wander(_ t: Double, _ seed: Double = 0) -> Double {
    func chance(_ n: Double) -> Double { let s = sin(n * 127.1) * 43758.5453; return s - s.rounded(.down) }
    let i = t.rounded(.down), f = t - i, u = f * f * (3 - 2 * f)
    return (chance(i + seed * 57.3) * (1 - u) + chance(i + 1 + seed * 57.3) * u) * 2 - 1
}

/// A spring. `hz` is how quick it is, `damp` how soon it is still: 1 never overshoots. Exact for any dt, so it can't explode.
struct Spring: Sendable {
    var x: Double, v = 0.0, to: Double, hz: Double, damp: Double
    init(_ x: Double = 0, hz: Double = 2, damp: Double = 0.5) { self.x = x; to = x; self.hz = hz; self.damp = damp }
    mutating func set(_ x: Double) { self.x = x; to = x; v = 0 }
    mutating func kick(_ v: Double) { self.v += v }
    @discardableResult mutating func step(_ dt: Double, _ goal: Double? = nil) -> Double {
        if let goal { to = goal }
        let w = hz * 2 * .pi, z = damp, y = x - to
        if z < 0.999 {
            let d = w * (1 - z * z).squareRoot(), e = exp(-z * w * dt), c = cos(d * dt), s = sin(d * dt), b = (v + z * w * y) / d
            x = to + e * (y * c + b * s)
            v = e * (v * c - ((z * w * v + w * w * y) / d) * s)
        } else {
            let e = exp(-w * dt), b = v + w * y
            x = to + (y + b * dt) * e
            v = (v - w * b * dt) * e
        }
        return x
    }
}

/// A drawn curve of time: eases from key to key and holds its ends.
struct Track: Sendable {
    let keys: [(t: Double, v: Double)]
    init(_ keys: [(Double, Double)]) { self.keys = keys.map { (t: $0.0, v: $0.1) } }
    func callAsFunction(_ t: Double) -> Double {
        if t <= keys[0].t { return keys[0].v }
        for i in 1..<keys.count where t < keys[i].t { return mix(keys[i - 1].v, keys[i].v, smooth(keys[i - 1].t, keys[i].t, t)) }
        return keys[keys.count - 1].v
    }
}

/// Breath from 0 (out) to 1 (in): in is quicker than out, with a rest at the bottom. `rate` is breaths a minute.
struct Breath: Sendable {
    var phase = 0.2
    mutating func step(_ dt: Double, rate: Double = 16) -> Double {
        phase = (phase + (dt * rate) / 60).truncatingRemainder(dividingBy: 1)
        return phase < 0.4 ? smooth(0, 0.4, phase) : phase < 0.88 ? 1 - smooth(0.4, 0.88, phase) : 0
    }
}

/// Lids: 1 open, 0 shut. Several eyes don't shut quite together. `rate` is blinks a minute.
struct Blinks: Sendable {
    private var next: Double, t = 9.0, twice = false, off: [Double]
    private(set) var open: [Double]
    init(_ r: inout Chance, eyes: Int = 2) {
        next = r.next(0.8, 3); off = []
        for i in 0..<eyes { off.append(i < 2 ? 0 : r.next(0.03, 0.22)) }
        open = off.map { _ in 1 }
    }
    private mutating func now(_ double: Bool) { t = 0; twice = double }
    mutating func step(_ dt: Double, _ r: inout Chance, rate: Double = 14) {
        t += dt; next -= dt
        if next <= 0 { now(r.next() < 0.18); next = (60 / rate) * r.next(0.45, 1.6) }
        if twice && t > 0.3 { now(false) }
        for (i, o) in off.enumerated() { let t = t - o; open[i] = t < 0 ? 1 : t < 0.065 ? 1 - t / 0.065 : t < 0.1 ? 0 : t < 0.24 ? smooth(0.1, 0.24, t) : 1 }
    }
}

/// Where eyes point, as eyes do: hold, then jump to a spot of their own choosing.
struct Glances: Sendable {
    private var left = 0.0, aim = SIMD2<Double>.zero
    private(set) var eye = SIMD2<Double>.zero
    mutating func step(_ dt: Double, _ r: inout Chance, nervous: Double = 0) {
        left -= dt
        if left <= 0 {
            if r.next() < 0.35 { aim = .zero } else { let x = r.next(-1, 1); aim = SIMD2(x, r.next(-1, 1) * 0.6) }
            left = r.next(0.7, 3.2) * (1 - 0.72 * nervous)
        }
        eye += (aim - eye) * (1 - exp(-dt * 34))
    }
}

extension Sequence {
    /// The largest first. What is equally large keeps its order, as it does in JavaScript.
    func largestFirst(_ much: (Element) -> Double) -> [Element] { smallestFirst { -much($0) } }
    func smallestFirst(_ much: (Element) -> Double) -> [Element] {
        let all = Array(self), key = all.map(much)
        return all.indices.sorted { key[$0] != key[$1] ? key[$0] < key[$1] : $0 < $1 }.map { all[$0] }
    }
}
