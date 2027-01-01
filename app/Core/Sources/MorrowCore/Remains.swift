// What comes up where somebody lay, in each country something else: flowers where there is earth for them, shells on the floor of the sea, lichen on bare stone.
// Always in the two colors they had, thick where they lay and thinner round it, and always the same ones for the same somebody. What never changes either: it
// is what would really grow or lie there, and it stays.
//
// It is the same mesh as the flowers of Wind country (Shells.swift), so whoever draws those draws this. Nothing here asks who it was.
import Foundation
import MorrowBeasts

extension FlowerMesh {
    /// As `init(_:along:high:many:seed:_:)`, and what belongs to that country. water: nobody needs it, for it all stands on the ground.
    public init(_ egg: Egg, along line: [SIMD3<Double>], high: Double = 1, seed: UInt32 = 5, country: String, _ ground: Ground) {
        guard let many = Sprouting.many[country], !line.isEmpty else { self.init(egg, along: line, high: high, seed: seed, ground); return }
        var s = Sprouting(egg, seed)
        for i in 0..<many {
            let l = line[min(line.count - 1, Int(s.r.next() * Double(line.count)))], a = s.r.next() * 6.283, d = l.z * s.r.next().squareRoot() * 1.15, x = l.x + cos(a) * d, z = l.y + sin(a) * d
            s.i = i; s.foot = SIMD3(x, ground.y(x, z), z); s.high = high
            switch country {
            case "tide": s.shell()
            case "marsh": s.lantern()
            case "canyon": s.lichen(ground)
            case "snow": s.frost()
            case "wood": s.toadstool()
            case "heath": s.heather()
            case "rain": s.leaf()
            case "bones": s.rose()
            default: s.cushion()
            }
        }
        self.init(); corners = s.all; indices = s.all.indices.map(UInt32.init)
    }
}

private struct Sprouting {
    typealias V = SIMD3<Double>; typealias Two = (SIMD3<Float>, SIMD3<Float>)
    /// How many of them come up. Wind country isn't here: it has its flowers.
    static let many = ["tide": 84, "marsh": 54, "canyon": 150, "snow": 84, "wood": 60, "heath": 120, "rain": 34, "bones": 52, "high": 34]

    var r: MorrowBeasts.Chance, all: [FlowerCorner] = [], i = 0, foot = V.zero, high = 1.0
    /// What they were mostly, and the rest of it: each in the light, and out of it.
    private let own: [Two]

    init(_ e: Egg, _ seed: UInt32) { r = MorrowBeasts.Chance(seed); func rgb(_ c: SIMD4<Float>) -> SIMD3<Float> { SIMD3(c.x, c.y, c.z) }; own = [(rgb(e.shell.lit), rgb(e.shell.dim)), (rgb(e.shell.blot), rgb(e.shell.blotDim))] }
    /// Three of five in the first color, two in the second.
    private var mine: Two { own[i % 5 < 3 ? 0 : 1] }
    private var other: Two { own[i % 5 < 3 ? 1 : 0] }

    private static func light(_ rgb: UInt32) -> SIMD3<Float> { func c(_ s: UInt32) -> Float { let x = Double((rgb >> s) & 255) / 255; return Float(x < 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)) }; return SIMD3(c(16), c(8), c(0)) }
    private static func two(_ a: UInt32, _ b: UInt32) -> Two { (light(a), light(b)) }
    private static func mix(_ a: Two, _ b: Two, _ k: Float) -> Two { (a.0 + (b.0 - a.0) * k, a.1 + (b.1 - a.1) * k) }
    private static let stalk = two(0x7fae4c, 0x2f6f5c), pale = two(0xfff1cf, 0xe2a88e), gold = two(0xffd25a, 0xd9713c), bone = two(0xf6e8d4, 0xa98fa0), ice = two(0xf4fbff, 0x9db8e6), sand = two(0xf0cf9a, 0xb07a6c), moss = two(0x6fae5a, 0x2c6b58), twig = two(0x6a5a3c, 0x38304a)

    /// high: how far over the ground a corner is, for the wind. 0: it doesn't move.
    private mutating func triangle(_ a: V, _ b: V, _ c: V, _ k: Two, sways: Bool = true, up: V? = nil) {
        let u = b - a, v = c - a; var n = V(u.y * v.z - u.z * v.y, u.z * v.x - u.x * v.z, u.x * v.y - u.y * v.x); let l = (n * n).sum().squareRoot(); n = l > 0 ? n / l : V(0, 1, 0); let to = up ?? (n.y < 0 ? -n : n), turned = (n * to).sum() < 0; n = to // its front is where it looks
        for p in turned ? [a, c, b] : [a, b, c] { all.append(FlowerCorner(x: Float(p.x), y: Float(p.y), z: Float(p.z), nx: Float(n.x), ny: Float(n.y), nz: Float(n.z), r: k.0.x, g: k.0.y, b: k.0.z, r2: k.1.x, g2: k.1.y, b2: k.1.z, high: sways ? Float(max(0, p.y - foot.y)) : 0)) }
    }
    private mutating func stem(to top: V, _ wide: Double, _ k: Two, sways: Bool = true) { let w = V(wide, 0, 0), q = V(0, 0, wide), d = V(0, -0.02, 0); triangle(foot - w + d, foot + w + d, top, k, sways: sways); triangle(foot - q + d, foot + q + d, top, k, sways: sways) }
    /// Turned about x and z, and then round.
    private mutating func tipped(_ much: Double) -> Placing { Placing(turnY: r.next(0, 6.283)) * Placing(turnX: r.next(-much, much)) * Placing(turnZ: r.next(-much, much)) }

    /// The floor of the sea: shells. Ribs run out from where it was hinged. Most lie on the sand, and some stand in it.
    mutating func shell() {
        let size = r.next(0.07, 0.15) * (0.6 + 0.4 * high), stands = i % 4 == 0, t = Placing(at: foot + V(0, stands ? 0.1 * size : 0.02, 0)) * Placing(turnY: r.next(0, 6.283)) * Placing(turnX: stands ? r.next(-1.25, -0.9) : r.next(-0.15, 0.1)), n = 8, light = Self.mix(mine, Self.bone, 0.3)
        func at(_ a: Double, _ out: Double, _ up: Double) -> V { t.at + t.turn(V(sin(a) * out, up, cos(a) * out) * size) }
        for j in 0..<n {
            let a = (Double(j) / Double(n) - 0.5) * 2.5, b = a + 2.5 / Double(n), m = (a + b) / 2, k = j % 2 == 0 ? mine : light, e = 1 - 0.12 * abs(m)
            triangle(at(0, 0, 0.12), at(a, 0.6, 0.3), at(b, 0.6, 0.3), k, sways: false); triangle(at(a, 0.6, 0.3), at(m, e * 1.1, 0.02), at(b, 0.6, 0.3), k, sways: false); triangle(at(a, 0.6, 0.3), at(a, e * 0.96, 0), at(m, e * 1.1, 0.02), k, sways: false); triangle(at(b, 0.6, 0.3), at(m, e * 1.1, 0.02), at(b, e * 0.96, 0), k, sways: false)
        }
    }
    /// The marsh: the big pale flowers, small, and in other colors. Petals stand round something warm.
    mutating func lantern() {
        let h = r.next(0.22, 0.56) * high, top = foot + V(r.next(-0.06, 0.06), h, r.next(-0.06, 0.06)), size = r.next(0.1, 0.17) * high, t = tipped(0.35), open = r.next(0.3, 0.75); stem(to: top, 0.011 * high, Self.stalk)
        func at(_ a: Double, _ out: Double, _ up: Double) -> V { top + t.turn(V(cos(a) * out, up, sin(a) * out) * size) }
        for j in 0..<6 { let a = Double(j) / 6 * 6.283, w = 0.42, tip = at(a, open + 0.25, 1.15), l = at(a - w, 0.3 + open * 0.45, 0.55), m = at(a + w, 0.3 + open * 0.45, 0.55), k = j % 2 == 0 ? mine : Self.mix(mine, Self.pale, 0.35); triangle(at(a, 0, 0), l, tip, k); triangle(at(a, 0, 0), tip, m, k) }
        for j in 0..<5 { let a = Double(j) / 5 * 6.283; triangle(at(0, 0, 0.55), at(a, 0.2, 0.2), at(a + 1.257, 0.2, 0.2), Self.gold) }
    }
    /// The canyon: lichen, flat on bare stone. Each has a rim in one color, and lives for a few hundred years.
    mutating func lichen(_ ground: Ground) {
        let size = r.next(0.05, 0.19) * (0.5 + 0.5 * high), n = 11, lift = 0.008 + 0.00006 * Double(i), from = r.next(0, 6.283); var rim: [Double] = []; for _ in 0..<n { rim.append(r.next(0.74, 1.12)) }; let up = V(0, 1, 0), f = foot
        func at(_ j: Int, _ k: Double, _ l: Double) -> V { let a = from + Double(j % n) / Double(n) * 6.283, x = f.x + cos(a) * size * rim[j % n] * k, z = f.z + sin(a) * size * rim[j % n] * k; return V(x, ground.y(x, z) + lift + l, z) }
        let mid = V(f.x, f.y + lift + 0.004, f.z)
        for j in 0..<n { triangle(at(j, 1, 0), at(j, 0.7, 0.003), at(j + 1, 1, 0), mine, sways: false, up: up); triangle(at(j + 1, 1, 0), at(j, 0.7, 0.003), at(j + 1, 0.7, 0.003), mine, sways: false, up: up); triangle(at(j, 0.7, 0.003), mid, at(j + 1, 0.7, 0.003), i % 3 == 0 ? other : Self.mix(mine, Self.bone, 0.45), sways: false, up: up) }
    }
    /// Snow country: flowers of frost. Long crystals from one point, and something of them in the ice.
    mutating func frost() {
        let n = 5 + i % 4, size = r.next(0.13, 0.36) * high, k = Self.mix(mine, Self.ice, 0.42), f = foot
        for j in 0..<n {
            let a = Double(j) / Double(n) * 6.283 + r.next(-0.3, 0.3), l = r.next(0.25, 0.85), way = V(cos(a) * sin(l), cos(l), sin(a) * sin(l)), long = size * r.next(0.55, 1.1), side = V(-sin(a), 0, cos(a)) * (size * 0.085), up = V(-cos(a) * cos(l), sin(l), -sin(a) * cos(l)) * (size * 0.085), mid = f + way * (long * 0.42), tip = f + way * long
            for (p, q, c) in [(side, up, k), (up, -side, Self.ice), (-side, -up, k), (-up, side, Self.mix(k, Self.ice, 0.5))] { triangle(f, mid + p, mid + q, c, sways: false); triangle(mid + p, tip, mid + q, c, sways: false) }
        }
    }
    /// The wood: toadstools, in companies.
    mutating func toadstool() {
        let h = r.next(0.08, 0.26) * high, size = r.next(0.06, 0.14) * high, n = 9, top = foot + V(r.next(-0.03, 0.03), h, r.next(-0.03, 0.03)), t = tipped(0.16), w = size * 0.2
        func at(_ j: Int, _ out: Double, _ up: Double) -> V { let a = Double(j) / Double(n) * 6.283; return top + t.turn(V(cos(a) * out, up, sin(a) * out) * size) }
        for j in 0..<5 { let a = Double(j) / 5 * 6.283, b = a + 1.257, p = V(cos(a) * w, 0, sin(a) * w), q = V(cos(b) * w, 0, sin(b) * w), d = V(0, -0.02, 0); triangle(foot + p * 1.3 + d, foot + q * 1.3 + d, top + p, Self.pale, sways: false); triangle(foot + q * 1.3 + d, top + q, top + p, Self.pale, sways: false) }
        for j in 0..<n { triangle(at(j, 1, 0), at(j + 1, 1, 0), at(j, 0.66, 0.46), mine, sways: false); triangle(at(j + 1, 1, 0), at(j + 1, 0.66, 0.46), at(j, 0.66, 0.46), mine, sways: false); triangle(at(j, 0.66, 0.46), at(j + 1, 0.66, 0.46), at(0, 0, 0.66), j % 3 == 0 ? other : mine, sways: false); triangle(at(j, 1, 0), at(j + 1, 1, 0), at(0, 0, 0.05), Self.bone, sways: false, up: V(0, -1, 0)) }
    }
    /// The heath: heather, as it grows there, and no other heather is of that color.
    mutating func heather() {
        for _ in 0..<3 {
            let h = r.next(0.24, 0.52) * high, out = V(r.next(-0.14, 0.14), h, r.next(-0.14, 0.14)), f = foot, d = V(0.006, 0, 0.004); triangle(f - d, f + d, f + out, Self.twig)
            for j in 0..<8 { let q = 0.3 + 0.7 * Double(j) / 7, a = Double(j) * 2.4, s = 0.044 * high * (1.25 - 0.6 * q), p = f + V(out.x * q, out.y * q, out.z * q) + V(cos(a), 0.1, sin(a)) * (s * 0.8), u = V(0, s * 1.2, 0), x = V(-sin(a), 0, cos(a)) * s, z = V(cos(a), 0, sin(a)) * s, k = j % 3 == 2 ? other : mine
                triangle(p + u, p + x, p + z, k); triangle(p + u, p + z, p - x, k); triangle(p - u, p + x, p + z, k); triangle(p - u, p + z, p - x, k) }
        }
    }
    /// The terraces: leaves like small roofs, painted as leaves there can be.
    mutating func leaf() {
        let h = r.next(0.2, 0.62) * high, size = r.next(0.17, 0.33) * high, yaw = r.next(0, 6.283), top = foot + V(sin(yaw) * 0.08, h, cos(yaw) * 0.08), t = Placing(turnY: yaw) * Placing(turnX: r.next(0.1, 0.35)); stem(to: top, 0.011 * high, Self.stalk)
        let rim: [(Double, Double, Double)] = [(0, 1.1, -0.28), (0.3, 0.72, -0.14), (0.52, 0.28, -0.1), (0.5, -0.14, -0.1), (0.26, -0.42, -0.08), (0, -0.16, 0)]
        func at(_ p: (Double, Double, Double), _ s: Double, _ k: Double = 1) -> V { top + t.turn(V(p.0 * s * k, p.2 * k + 0.05 * abs(p.0) * k, p.1 * k) * size) }
        for s in [-1.0, 1] { for j in 0..<5 { triangle(at(rim[j], s), at(rim[j + 1], s), at(rim[j], s, 0.68), Self.moss); triangle(at(rim[j + 1], s), at(rim[j + 1], s, 0.68), at(rim[j], s, 0.68), Self.moss); triangle(at(rim[j], s, 0.68), at(rim[j + 1], s, 0.68), top, j < 2 ? mine : Self.mix(mine, other, 0.5)) } }
    }
    /// The desert: roses that sand and old water make under the ground. Petals of stone in three rings, and no wind moves them.
    mutating func rose() {
        let size = r.next(0.1, 0.2) * (0.5 + 0.5 * high), from = r.next(0, 6.283), mid = foot + V(0, 0.01, 0), own = Self.mix(mine, Self.sand, 0.1), rim = Self.mix(mine, Self.sand, 0.45)
        for (many, lean, long) in [(7, 0.35, 1.0), (5, 0.8, 0.82), (3, 1.2, 0.62)] as [(Int, Double, Double)] {
            for j in 0..<many {
                let a = from + (Double(j) + lean) / Double(many) * 6.283, l = lean + r.next(-0.1, 0.1), u = V(cos(a) * cos(l), sin(l), sin(a) * cos(l)) * (size * long), w = V(-sin(a), 0, cos(a)) * (size * long)
                let p = mid + u * 0.6 + w * 0.42, q = mid + u * 0.6 - w * 0.42, s = mid + u + w * 0.2, t = mid + u * 1.04 - w * 0.16
                triangle(mid, p, q, own, sways: false); triangle(p, s, q, own, sways: false); triangle(s, t, q, rim, sways: false)
            }
        }
    }
    /// The high meadow: cushions, close to the ground where the wind doesn't get, with a great many flowers that don't stand up for anybody.
    mutating func cushion() {
        let size = r.next(0.1, 0.22) * (0.5 + 0.5 * high), n = 9, f = foot; var rim: [Double] = []; for _ in 0..<n { rim.append(r.next(0.86, 1.1)) }
        func at(_ j: Int, _ k: Double) -> V { let a = Double(j % n) / Double(n) * 6.283, q = rim[j % n] * k; return f + V(cos(a) * size * q, size * 0.62 * (1 - k * k) - 0.01, sin(a) * size * q) }
        for j in 0..<n { triangle(at(j, 1), at(j + 1, 1), at(j, 0.62), Self.moss, sways: false); triangle(at(j + 1, 1), at(j + 1, 0.62), at(j, 0.62), Self.moss, sways: false); triangle(at(j, 0.62), at(j + 1, 0.62), at(0, 0), Self.moss, sways: false) }
        for q in 0..<13 {
            let a = Double(q) * 2.4, d = (Double(q) / 13).squareRoot() * 0.92, p = f + V(cos(a) * size * d, size * 0.62 * (1 - d * d) + 0.014, sin(a) * size * d), s = size * r.next(0.2, 0.29), k = q % 5 < 3 ? mine : other, tip = Placing(turnY: a) * Placing(turnX: 0.6 * d)
            for j in 0..<5 { let b = Double(j) / 5 * 6.283; func o(_ g: Double, _ w: Double) -> V { p + tip.turn(V(cos(g) * w, 0.12 * w, sin(g) * w) * s) }; triangle(p, o(b - 0.5, 0.8), o(b, 1.1), k, sways: false); triangle(p, o(b, 1.1), o(b + 0.5, 0.8), k, sways: false) }
            triangle(p + V(0.22 * s, 0.1 * s, 0), p + V(-0.12 * s, 0.1 * s, 0.2 * s), p + V(-0.12 * s, 0.1 * s, -0.2 * s), Self.gold, sways: false)
        }
    }
}
