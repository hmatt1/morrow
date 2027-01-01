// What belongs to somebody and isn't their body: the egg and its shell in three pieces, how it hatches, and the flowers that come up where somebody
// lay. Plain lists of numbers and plain arithmetic; wild/pages/scene.js of the web version. Morrow/CreatureRenderer.swift draws them.
import Foundation
import MorrowBeasts

/// As the shaders read it: 32 bytes. inside: 1 on the pale inside of a shell.
public struct ShellCorner: Sendable { public var x: Float, y: Float, z: Float, inside: Float, nx: Float, ny: Float, nz: Float, spare: Float = 0 }
public struct ShellMesh: Sendable { public var corners: [ShellCorner] = [], indices: [UInt32] = [] }
/// As the shaders read it: 52 bytes. high: how far up its stalk, for the wind.
public struct FlowerCorner: Sendable { public var x: Float, y: Float, z: Float, nx: Float, ny: Float, nz: Float, r: Float, g: Float, b: Float, r2: Float, g2: Float, b2: Float, high: Float
    public init(x: Float, y: Float, z: Float, nx: Float, ny: Float, nz: Float, r: Float, g: Float, b: Float, r2: Float, g2: Float, b2: Float, high: Float) { self.x = x; self.y = y; self.z = z; self.nx = nx; self.ny = ny; self.nz = nz; self.r = r; self.g = g; self.b = b; self.r2 = r2; self.g2 = g2; self.b2 = b2; self.high = high }
}
public struct FlowerMesh: Sendable { public var corners: [FlowerCorner] = [], indices: [UInt32] = []; public init(corners: [FlowerCorner] = [], indices: [UInt32] = []) { self.corners = corners; self.indices = indices } }

/// An egg, or a piece of it, in this picture: 144 bytes.
public struct EggRows: Sendable {
    public var x: SIMD4<Float>, y: SIMD4<Float>, z: SIMD4<Float>, lit: SIMD4<Float>, dim: SIMD4<Float>, blot: SIMD4<Float>, blotDim: SIMD4<Float>, high_seed_much_crack: SIMD4<Float>, more = SIMD4<Float>.zero
    init(_ s: Egg.Shell, _ m: Placing, crack: Float? = nil) {
        func row(_ i: Int) -> SIMD4<Float> { SIMD4(Float(m.x[i]), Float(m.y[i]), Float(m.z[i]), Float(m.at[i])) }
        x = row(0); y = row(1); z = row(2); lit = s.lit; dim = s.dim; blot = s.blot; blotDim = s.blotDim; high_seed_much_crack = SIMD4(s.high, s.seed, s.much, crack ?? s.crack)
    }
    /// An egg as it lies there.
    public init(_ e: Egg, swell: Double = 1, crack: Float? = nil) { self.init(e.shell, Placing(e.place) * Placing(scale: swell), crack: crack) }
}

/// Three ways and a place: what turns, scales and moves.
public struct Placing: Sendable {
    typealias V = SIMD3<Double>
    var x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1), at = V.zero
    init() {}
    init(scale s: Double) { x *= s; y *= s; z *= s }
    init(at: V) { self.at = at }
    init(turnY a: Double) { x = V(cos(a), 0, -sin(a)); z = V(sin(a), 0, cos(a)) }
    init(turnZ a: Double) { x = V(cos(a), sin(a), 0); y = V(-sin(a), cos(a), 0) }
    init(turnX a: Double) { y = V(0, cos(a), sin(a)); z = V(0, -sin(a), cos(a)) }
    /// Leaning by an angle, that way over the ground.
    init(leaning w: V, _ a: Double) { let k = V(w.z, 0, -w.x), c = cos(a), s = sin(a); func t(_ v: V) -> V { v * c + MorrowCore.cross(k, v) * s + k * ((k * v).sum() * (1 - c)) }; x = t(x); y = t(y); z = t(z) }
    init(_ r: Rows) { func c(_ i: Int) -> V { V(Double(r.x[i]), Double(r.y[i]), Double(r.z[i])) }; x = c(0); y = c(1); z = c(2); at = c(3) }
    func turn(_ v: V) -> V { x * v.x + y * v.y + z * v.z }
    static func * (a: Placing, b: Placing) -> Placing { var o = Placing(); o.x = a.turn(b.x); o.y = a.turn(b.y); o.z = a.turn(b.z); o.at = a.turn(b.at) + a.at; return o }
}

private func unit(_ v: Placing.V) -> Placing.V { let l = (v * v).sum().squareRoot(); return l > 0 ? v / l : v }

extension ShellMesh {
    public init(_ e: Egg) { corners = e.corners.map { ShellCorner(x: $0.x, y: $0.y, z: $0.z, inside: 0, nx: $0.nx, ny: $0.ny, nz: $0.nz) }; indices = e.indices }
    /// How high the crack runs, -1 to 1, and its teeth.
    private static let crack = 0.58 * 2 - 1
    private static func tooth(_ a: Double) -> Double { let t = a * 2.4; return 0.07 * (abs(t - t.rounded(.down) - 0.5) * 4 - 1) }
    /// Where the hat of a newborn has its rim, in shares of the height of the egg.
    static let rim = (crack + 1) / 2

    /// Its shell in three, cut along the crack: both halves of what is below it, and the cap. All three lie as they lie in the egg.
    public static func pieces(_ e: Egg) -> (left: ShellMesh, right: ShellMesh, cap: ShellMesh) { (piece(e, 0, .pi, 18, cap: false), piece(e, .pi, .pi, 18, cap: false), piece(e, 0, .pi * 2, 36, cap: true)) }
    private static func piece(_ e: Egg, _ from: Double, _ arc: Double, _ N: Int, cap: Bool) -> ShellMesh {
        let h = Double(e.shell.high), w = h * 0.39, M = 8; var m = ShellMesh(), p: [Placing.V] = []
        for inner in [1.0, 0.93] { for j in 0...M { for i in 0...N {
            let a = from + Double(i) / Double(N) * arc, rim = crack + tooth(a), t = Double(j) / Double(M), y = cap ? rim + (0.995 - rim) * t : -0.995 + (rim + 0.995) * t, q = 1 - 0.17 * y - 0.05 * y * y, c = max(0, 1 - y * y).squareRoot()
            p.append(Placing.V(sin(a) * c * w * q * inner, (y + 1) * h * 0.5 * (cap ? 1 : inner) + (cap ? (inner - 1) * h * 0.5 : (1 - inner) * h * 0.3), cos(a) * c * w * q * inner))
        } } }
        let row = N + 1, half = (M + 1) * row
        for o in [0, half] { for j in 0..<M { for i in 0..<N { let a = UInt32(o + j * row + i), b = a + UInt32(row); m.indices += o > 0 ? [a, b, a + 1, a + 1, b, b + 1] : [a, a + 1, b, a + 1, b + 1, b] } } }
        var n = [Placing.V](repeating: .zero, count: p.count)
        for t in stride(from: 0, to: m.indices.count, by: 3) { let (a, b, c) = (Int(m.indices[t]), Int(m.indices[t + 1]), Int(m.indices[t + 2])), f = cross(p[b] - p[a], p[c] - p[a]); n[a] += f; n[b] += f; n[c] += f }
        m.corners = p.indices.map { i in let u = unit(n[i]), v = p[i]; return ShellCorner(x: Float(v.x), y: Float(v.y), z: Float(v.z), inside: i < half ? 0 : 1, nx: Float(u.x), ny: Float(u.y), nz: Float(u.z)) }
        return m
    }
}

/// A spring, as in the web version: how often a second it swings, and how soon it rests.
private struct Swing: Sendable {
    var x: Double, v = 0.0; let w: Double, damp: Double
    init(_ x: Double, _ hz: Double, _ damp: Double) { self.x = x; w = hz * 2 * .pi; self.damp = damp }
    mutating func step(_ dt: Double, to: Double) -> Double { let n = max(1, Int((dt * 240).rounded(.up))), h = dt / Double(n); for _ in 0..<n { v += ((to - x) * w * w - 2 * damp * w * v) * h; x += v * h }; return x }
}

/// An egg that opens. It shakes, faster and faster, while the crack runs round it. Then what is below the crack falls in two, and the cap stays on as a
/// hat, until whoever was in there shakes itself.
///
///     var h = Hatching(egg, toward: eye)                        // from the second knock on
///     h.step(dt, head: seen of the newborn, ground)             // every picture. The newborn is there from `.out` on, at `h.at`, heading `h.heading`
///     h.young                                                   // what it does then, and for how long it has: for `Now`
///     h.parts                                                   // what is to be drawn: the whole egg, or its three pieces
public struct Hatching: Sendable {
    public enum Moment: Sendable { case cracks, out, there }
    public enum Part: Sendable { case whole, left, right, cap }
    /// A fluffy newborn is larger than its egg, so the egg is drawn a little larger while it opens.
    static let swell = 1.2
    public private(set) var age = 0.0
    public private(set) var parts: [(part: Part, rows: EggRows)] = []
    public let at: SIMD3<Double>, heading: Double
    /// Where its right half goes, if it doesn't stay where it falls: x, z. It rolls there, and floats if there is water.
    private let goes: SIMD2<Double>?
    private var egg: Egg, rx = Swing(0, 1.7, 0.13), rz = Swing(0, 1.7, 0.13), hop = Swing(0, 3, 0.4), fall = Swing(0, 1.1, 0.5), from = SIMD3<Double>.zero, more = SIMD4<Float>.zero, hat: (p: SIMD3<Double>, v: SIMD3<Double>, turned: Double)?
    public var moment: Moment { age < 2.2 ? .cracks : age < 4.2 ? .out : .there }

    public init(_ egg: Egg, toward eye: SIMD3<Double>, goes: SIMD2<Double>? = nil) { self.egg = egg; self.goes = goes; at = egg.at; heading = atan2(eye.x - egg.at.x, eye.z - egg.at.z) + 0.25 }
    /// Whoever knocked back has just tapped it, so it opens out of that movement.
    public init(_ live: LiveEgg, toward eye: SIMD3<Double>, goes: SIMD2<Double>? = nil) {
        self.init(live.egg, toward: eye, goes: goes); let l = live.lean, c = cos(egg.heading), b = abs(c) > 0.2 ? -l.x / c : 0, a = l.z - b * sin(egg.heading), p = live.place.at, k = live.place.y * (Double(egg.shell.high) * 0.03)
        rx = Swing(a, 1.7, 0.13); rz = Swing(b, 1.7, 0.13); from = SIMD3(p.x - at.x, 0, p.z - at.z) + SIMD3(k.x, 0, k.z); more = live.rows.more
    }

    /// What the newborn does, and for how long already. Nil before it is there.
    public var young: (doing: Doing?, age: Double, joy: Double)? { let s = age - 2.2; if s < 0 { return nil }; return s < 1.9 ? (nil, s, 0) : s < 3.3 ? (.shake, s - 1.9, 0) : s < 6.2 ? (nil, s - 3.3, 0) : (.greet, s - 3.3, 0.5) }

    /// water: how high it stands where that half goes. head: where the newborn's head has gone from how it is at rest, as a bone has it, with its middle at rest and its radius.
    public mutating func step(_ dt: Double, head: (bone: Rows, middle: SIMD4<Float>)?, _ ground: Ground, water: Double? = nil) {
        let was = age; age += dt; let h = Double(egg.shell.high) * Self.swell
        if age < 2.2 {
            let q = age / 2.2, beat = { (t: Double) in Int(t * (2 + q * 5)) }
            if beat(was) != beat(age) { rx.v += (Int(age * 9) % 2 == 1 ? 1 : -1) * (0.8 + 1.6 * q); rz.v += (Int(age * 7) % 2 == 1 ? 1 : -1) * (0.7 + 1.4 * q); hop.v += 0.5 * q }
            let a = rx.step(dt, to: 0), b = rz.step(dt, to: 0), up = max(0, hop.step(dt, to: 0)), y = ground.y(at.x, at.z)
            let still = exp(-age * 5), grown = 1 + (Self.swell - 1) * smooth(0, 1.2, age), place = Placing(at: SIMD3(at.x + from.x * still, y + up * h * 0.12 - h * 0.03, at.z + from.z * still)) * Placing(turnX: min(0.5, max(-0.5, a))) * Placing(turnY: egg.heading) * Placing(turnZ: min(0.5, max(-0.5, b))) * Placing(scale: grown)
            var e = EggRows(egg.shell, place, crack: Float(0.62 + q)); e.more = more; e.more.y *= Float(exp(-age * 4)); parts = [(.whole, e)]; return
        }
        let s = age - 2.2, f = min(1.2, max(0, fall.step(dt, to: 1))), turn = heading - 0.1, c = cos(turn), q = sin(turn); parts = []
        for (part, side) in [(Part.left, 1.0), (.right, -1)] {
            let d = side * f * h * 0.62; var x = at.x + c * d + q * f * h * 0.1, z = at.z - q * d + c * f * h * 0.1
            if side < 0, let goes { // over its back, and out
                let t = min(1, max(0, (s - 0.5) / 2.6)), k = t * t * (3 - 2 * t); x += (goes.x - x) * k; z += (goes.y - z) * k; let g = ground.y(x, z), on = max(g, water ?? g), floats = on > g + 0.02 ? 1.0 : 0
                let y = on + h * (floats > 0 ? -0.14 + 0.012 * sin(s * 1.7) : 0.02 - 0.05 * f) + h * 0.1 * sin(.pi * t); parts.append((part, EggRows(egg.shell, Placing(at: SIMD3(x, y, z)) * Placing(turnY: turn + 1.9 * k + 0.12 * floats * sin(s * 0.5)) * Placing(turnZ: f * (0.5 + 0.25 * k) + 0.05 * floats * sin(s * 1.3)) * Placing(scale: Self.swell), crack: 0))); continue
            }
            parts.append((part, EggRows(egg.shell, Placing(at: SIMD3(x, ground.y(x, z) + h * (0.02 - 0.05 * f), z)) * Placing(turnY: turn) * Placing(turnZ: -side * f * 0.5) * Placing(scale: Self.swell), crack: 0)))
        }
        let low = Placing(at: SIMD3(0, -ShellMesh.rim * h, 0)) * Placing(scale: Self.swell)
        if s < 2.35, let head { // on its head
            let m = head.middle, on = Placing(head.bone) * Placing(at: SIMD3(Double(m.x), Double(m.y) + Double(m.w) * 0.5, Double(m.z))) * Placing(turnZ: 0.2)
            hat = (on.at, SIMD3(c * 0.9 + q * 0.35, 1.5, -q * 0.9 + c * 0.35), 0); parts.append((.cap, EggRows(egg.shell, on * low, crack: 0)))
        } else if var o = hat { // off it, and lying there
            o.v.y -= 5.2 * dt; o.p += o.v * dt; let g = ground.y(o.p.x, o.p.z) + h * 0.12; if o.p.y < g { o.p.y = g; o.v = .zero } else { o.turned += dt * 4.2 }
            hat = o; parts.append((.cap, EggRows(egg.shell, Placing(at: o.p) * Placing(turnY: turn) * Placing(turnZ: -o.turned) * low, crack: 0)))
        }
    }
}

extension Grown {
    /// Which bone carries the head: the one that holds alone what lies farthest in it.
    public var headBone: Int { solid.corners.max { $0.head * $0.weights.x < $1.head * $1.weights.x }.map { Int($0.bones.x) } ?? 0 }
}

extension FlowerMesh {
    /// Flowers in the two colors somebody had, thick where it lay and thinner round it. line: its outline as it slept, as x, z and how broad.
    /// The egg it once was knows its two colors. The same seed gives the same flowers, so they stay as they are. high: see below.
    public init(_ egg: Egg, along line: [SIMD3<Double>], high: Double = 1, many: Int = 120, seed: UInt32 = 5, _ ground: Ground) {
        var r = MorrowBeasts.Chance(seed); let e = egg.shell, stalk = (light(0x7fae4c), light(0x2f6f5c)), pale = (light(0xfff1cf), light(0xe2a88e)), gold = (light(0xffd25a), light(0xd9713c))
        typealias V = SIMD3<Double>; typealias Two = (SIMD3<Float>, SIMD3<Float>)
        func rgb(_ c: SIMD4<Float>) -> SIMD3<Float> { SIMD3(c.x, c.y, c.z) }
        let colors: [Two] = [(rgb(e.lit), rgb(e.dim)), (rgb(e.blot), rgb(e.blotDim))]; var all: [FlowerCorner] = []
        func triangle(_ p: [V], _ c: Two, _ high: [Double], out: [V]? = nil) {
            let n = unit(cross(p[1] - p[0], p[2] - p[0])); for i in 0..<3 { let m = out?[i] ?? n; all.append(FlowerCorner(x: Float(p[i].x), y: Float(p[i].y), z: Float(p[i].z), nx: Float(m.x), ny: Float(m.y), nz: Float(m.z), r: c.0.x, g: c.0.y, b: c.0.z, r2: c.1.x, g2: c.1.y, b2: c.1.z, high: Float(high[i]))) }
        }
        guard !line.isEmpty else { return }
        for i in 0..<many {
            let l = line[min(line.count - 1, Int(r.next() * Double(line.count)))], a = r.next() * 6.283, d = l.z * r.next().squareRoot() * 1.15, x = l.x + cos(a) * d, z = l.y + sin(a) * d, y = ground.y(x, z), h = r.next(0.3, 0.66) * high
            let top = V(x + r.next(-0.07, 0.07), y + h, z + r.next(-0.07, 0.07)), size = r.next(0.1, 0.17) * high
            triangle([V(x - 0.014 * high, y - 0.02, z), V(x + 0.014 * high, y - 0.02, z), top], stalk, [0, 0, h])
            let turned = Placing(turnX: r.next(-0.1, 0.75)) * Placing(turnZ: r.next(-0.4, 0.4)), petals = i % 5 < 3 ? colors[0] : colors[1]
            func at(_ a: Double, _ out: Double, _ up: Double) -> V { top + turned.turn(V(cos(a) * out, up, sin(a) * out)) * size }
            for j in 0..<5 { let e = Double(j) / 5 * 6.283 + Double(i), m = at(e, 1.12, 0.3); triangle([top, m, at(e - 0.5, 0.72, 0.16)], petals, [h, h, h]); triangle([top, at(e + 0.5, 0.72, 0.16), m], petals, [h, h, h]) }
            // Its middle: a low ball of few planes.
            let c = top + V(0, size * 0.16, 0), R = V(size * 0.3, size * 0.21, size * 0.3), heart = i % 4 > 0 ? pale : gold
            func ball(_ a: Int, _ b: Int) -> V { let p = Double(a) / 7 * 2 * .pi, t = Double(b) / 5 * .pi; return V(-cos(p) * sin(t), cos(t), sin(p) * sin(t)) }
            for b in 0..<5 { for a in 0..<7 { let q = [ball(a + 1, b), ball(a, b), ball(a, b + 1), ball(a + 1, b + 1)], p = q.map { c + $0 * R }; if b > 0 { triangle([p[0], p[1], p[3]], heart, [h, h, h], out: [q[0], q[1], q[3]]) }; if b < 4 { triangle([p[1], p[2], p[3]], heart, [h, h, h], out: [q[1], q[2], q[3]]) } } }
        }
        corners = all; indices = all.indices.map(UInt32.init)
    }
}
extension FlowerMesh {
    /// Smaller flowers for somebody small, so that they don't hide where it lay: 1 is for somebody as large as Umber.
    public static func high(_ g: Grown) -> Double { min(1, max(0.45, g.size / 1.1)) }
}
/// A color as light.
private func light(_ rgb: UInt32) -> SIMD3<Float> { func c(_ s: UInt32) -> Float { let x = Double((rgb >> s) & 255) / 255; return Float(x < 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)) }; return SIMD3(c(16), c(8), c(0)) }
