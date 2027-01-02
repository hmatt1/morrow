// What stands in the grass while a friend is called for, and what the two scrape together: sixteen signs, and a nest. Two tones and nothing printed on
// them, round where things are soft, as everything that one can hold here. They are drawn as the flowers of a goodbye are (CreatureRenderer), so
// light, shadow and night fall on them as on everything else.
//
// A sign is read by a child at arm's length, and compared with one on another phone. So each is known by its outline alone, without its color.
import Foundation
import MorrowBeasts
import MorrowCore
import MorrowFriends

/// Shapes out of soft pieces, each about 1 high, standing on 0 and looking along +z.
struct Clay: Sendable {
    typealias V = SIMD3<Double>
    struct Two: Sendable {
        let lit: SIMD3<Float>, dim: SIMD3<Float>
        init(_ lit: UInt32, _ dim: UInt32) {
            func one(_ c: UInt32, _ s: UInt32) -> Float { let x = Double((c >> s) & 255) / 255; return Float(x < 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)) }
            func all(_ c: UInt32) -> SIMD3<Float> { SIMD3(one(c, 16), one(c, 8), one(c, 0)) }; self.lit = all(lit); self.dim = all(dim)
        }
    }
    struct Corner: Sendable { var p: V, n: V, c: Two }
    /// Three in a row are a triangle.
    private(set) var corners: [Corner] = []

    static func unit(_ v: V) -> V { let l = (v * v).sum().squareRoot(); return l > 1e-9 ? v / l : V(0, 0, 1) }
    static func cross(_ a: V, _ b: V) -> V { V(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }

    /// A skin over rows of points that go round: `at` gives a place and which way it looks.
    private mutating func skin(_ rows: Int, _ round: Int, _ c: Two, _ at: (Int, Int) -> (V, V)) {
        let all = (0...rows).map { r in (0..<round).map { at(r, $0) } }
        for r in 0..<rows { for k in 0..<round {
            let l = (k + 1) % round, q = [all[r][k], all[r][l], all[r + 1][l], all[r + 1][k]]
            for t in [[0, 1, 2], [0, 2, 3]] {
                let p = t.map { q[$0] }, f = Self.cross(p[1].0 - p[0].0, p[2].0 - p[0].0); if (f * f).sum() < 1e-16 { continue }
                let out = (f * (p[0].1 + p[1].1 + p[2].1)).sum() > 0; for i in out ? [0, 1, 2] : [0, 2, 1] { corners.append(Corner(p: p[i].0, n: p[i].1, c: c)) }
            }
        } }
    }
    /// A ball, longer or flatter. low: everything below that part of its height is cut off flat.
    mutating func ball(_ at: V, _ r: V, _ c: Two, low: Double = -1, turned a: Double = 0, fine: Int = 12) {
        skin(fine, fine + 6, c) { i, k in
            let b = Double(i) / Double(fine) * .pi, u = Double(k) / Double(fine + 6) * 2 * .pi; var d = V(sin(b) * cos(u), cos(b), sin(b) * sin(u)), n = Self.unit(d / r)
            if d.y < low { let s = (1 - low * low).squareRoot() / max(1e-6, (d.x * d.x + d.z * d.z).squareRoot()), k = min(1, 1 / s); d = V(d.x * s * k, low, d.z * s * k); n = V(0, -1, 0) }
            let p = d * r; return (at + V(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a), p.z), V(n.x * cos(a) - n.y * sin(a), n.x * sin(a) + n.y * cos(a), n.z))
        }
    }
    /// Something long that lies in the plane of the picture: where its middle runs for t from 0 to 1, and how broad and deep it is there.
    mutating func band(_ c: Two, z: Double = 0, steps: Int = 14, _ way: (Double) -> (x: Double, y: Double), broad: (Double) -> Double, deep: (Double) -> Double) {
        skin(steps, 12, c) { i, k in
            let t = Double(i) / Double(steps), e = 0.004, a = way(max(0, t - e)), b = way(min(1, t + e)), m = way(t), l = max(1e-9, hypot(b.x - a.x, b.y - a.y)), over = V(-(b.y - a.y) / l, (b.x - a.x) / l, 0)
            let u = Double(k) / 12 * 2 * .pi, w = max(broad(t), 1e-4), d = max(deep(t), 1e-4); return (V(m.x, m.y, z) + over * (cos(u) * w) + V(0, 0, sin(u) * d), Self.unit(over * (cos(u) / w) + V(0, 0, sin(u) / d)))
        }
    }
    /// A straw through three points.
    mutating func straw(_ a: V, _ b: V, _ c: V, _ r: Double, _ color: Two) {
        skin(4, 5, color) { i, k in
            let t = Double(i) / 4, p = a * ((1 - t) * (1 - t)) + b * (2 * t * (1 - t)) + c * (t * t), f = Self.unit((b - a) * (1 - t) + (c - b) * t), x = Self.unit(Self.cross(V(0, 1, 0.01), f)), y = Self.cross(f, x), u = Double(k) / 5 * 2 * .pi, n = x * cos(u) + y * sin(u)
            return (p + n * (i == 0 || i == 4 ? r * 0.3 : r), n)
        }
    }

    /// As it stands in the world. grown: how far it has come up out of the grass. Nothing stands quite still in the wind.
    func standing(_ at: V, heading a: Double, size: Double, grown: Double = 1, leaning l: Double = 0, sways: Double = 0.16) -> FlowerMesh {
        func turn(_ v: V) -> V { let w = V(v.x * cos(l) - v.y * sin(l), v.x * sin(l) + v.y * cos(l), v.z); return V(w.x * cos(a) + w.z * sin(a), w.y, w.z * cos(a) - w.x * sin(a)) }
        var m = FlowerMesh(); m.corners = corners.map { c in
            let p = at + turn(c.p * V(1, grown, 1)) * size, n = Self.unit(turn(c.n / V(1, max(grown, 0.05), 1)))
            return FlowerCorner(x: Float(p.x), y: Float(p.y), z: Float(p.z), nx: Float(n.x), ny: Float(n.y), nz: Float(n.z), r: c.c.lit.x, g: c.c.lit.y, b: c.c.lit.z, r2: c.c.dim.x, g2: c.c.dim.y, b2: c.c.dim.z, high: Float(max(0, c.p.y) * size * sways))
        }
        m.indices = m.corners.indices.map(UInt32.init); return m
    }
}

// The signs.

extension Clay {
    // The colors of the hand and of the creatures: rose, coral, apricot, straw, leaf, jade, lagoon, sky, violet, cream, and ink for what is small.
    private static let rose = Two(0xf0406a, 0x8c2048), coral = Two(0xf0623f, 0x8e2c48), apricot = Two(0xf7983a, 0xa1423c), straw = Two(0xffd56a, 0xe8914a), leaf = Two(0x8dbb48, 0x2f6446), jade = Two(0x46b48c, 0x175a57), lagoon = Two(0x4aa6c0, 0x1d4f70), sky = Two(0xa8c9ee, 0x5a78b8), violet = Two(0x9a7ad0, 0x4a3278), cream = Two(0xfff3da, 0xdba292), ink = Two(0x3a2448, 0x241e30)
    /// Broad in the middle and pointed at both ends.
    private static func lens(_ t: Double, _ k: Double = 0.8) -> Double { pow(max(0, sin(.pi * t)), k) }

    /// By its name in `Signs.all`. A test asks for each of them.
    static func sign(_ name: String) -> Clay? {
        var m = Clay()
        func line(_ a: (Double, Double), _ b: (Double, Double)) -> (Double) -> (x: Double, y: Double) { { (a.0 + (b.0 - a.0) * $0, a.1 + (b.1 - a.1) * $0) } }
        func bow(_ a: (Double, Double), _ b: (Double, Double), _ c: (Double, Double)) -> (Double) -> (x: Double, y: Double) { { t in let u = 1 - t; return (a.0 * u * u + b.0 * 2 * t * u + c.0 * t * t, a.1 * u * u + b.1 * 2 * t * u + c.1 * t * t) } }
        func round(_ x: Double, _ y: Double, _ r: Double, _ from: Double, _ to: Double) -> (Double) -> (x: Double, y: Double) { { let a = (from + (to - from) * $0) * .pi / 180; return (x + r * cos(a), y + r * sin(a)) } }
        func stalk(_ c: Two, _ a: (Double, Double), _ b: (Double, Double), _ d: (Double, Double), _ r: Double, z: Double = 0) { m.band(c, z: z, steps: 8, bow(a, b, d), broad: { _ in r }, deep: { _ in r }) }
        func eye(_ x: Double, _ y: Double, _ z: Double, _ r: Double = 0.045) { m.ball(V(x, y, z), V(r, r, r * 0.6), ink, fine: 7) }
        switch name {
        case "sun":
            for i in 0..<9 { let a = Double(i) / 9 * 2 * .pi + 0.35, c = cos(a), s = sin(a); m.band(apricot, steps: 6, line((c * 0.27, 0.53 + s * 0.27), (c * 0.53, 0.53 + s * 0.53)), broad: { 0.1 * (1 - $0) + 0.012 }, deep: { 0.07 * (1 - $0) + 0.012 }) }
            m.ball(V(0, 0.53, 0), V(0.3, 0.3, 0.17), straw)
        case "moon":
            m.band(cream, steps: 24, round(0.1, 0.53, 0.35, 62, 298), broad: { 0.17 * lens($0, 0.75) }, deep: { 0.13 * lens($0, 0.6) })
            m.band(ink, z: 0.125, steps: 8, round(-0.235, 0.6, 0.06, 200, 340), broad: { _ in 0.014 }, deep: { _ in 0.014 }) // it is asleep
        case "star":
            for i in 0..<5 { let a = Double(i) / 5 * 2 * .pi + .pi / 2, c = cos(a), s = sin(a); m.band(straw, steps: 8, line((0, 0.5), (c * 0.53, 0.5 + s * 0.53)), broad: { 0.235 * (1 - $0) + 0.02 }, deep: { 0.14 * (1 - $0) + 0.02 }) }
        case "cloud":
            for (x, y, r) in [(-0.33, 0.4, 0.19), (-0.1, 0.55, 0.26), (0.2, 0.5, 0.23), (0.42, 0.37, 0.15), (0.04, 0.36, 0.2)] as [(Double, Double, Double)] { m.ball(V(x, y, 0), V(r, r, r * 0.75), Two(0xfff6e6, 0xa9a6cf), low: -0.55 * 0.2 / r) }
        case "leaf":
            stalk(jade, (-0.16, 0.0), (-0.12, 0.12), (-0.06, 0.24), 0.028)
            let rib = bow((-0.08, 0.2), (0.1, 0.5), (0.2, 1.02)); m.band(leaf, steps: 18, rib, broad: { 0.3 * pow(sin(.pi * pow($0, 0.72)), 0.9) }, deep: { 0.06 * lens($0, 0.5) })
            m.band(Two(0x2f6446, 0x1c4438), z: 0.06, steps: 10, { rib($0 * 0.9) }, broad: { 0.018 * (1 - $0 * 0.7) }, deep: { _ in 0.012 })
            for (t, s) in [(0.3, 1.0), (0.3, -1), (0.52, 1), (0.52, -1)] { let p = rib(t); m.band(Two(0x2f6446, 0x1c4438), z: 0.052, steps: 5, line((p.x, p.y), (p.x + s * 0.17, p.y + 0.12)), broad: { 0.012 * (1 - $0 * 0.6) }, deep: { _ in 0.01 }) }
        case "flower":
            stalk(jade, (0.02, 0), (-0.05, 0.2), (0, 0.5), 0.03); m.band(leaf, steps: 8, bow((0, 0.1), (0.16, 0.12), (0.3, 0.3)), broad: { 0.075 * lens($0) }, deep: { 0.03 * lens($0) })
            for i in 0..<6 { let a = Double(i) / 6 * 2 * .pi + 0.52; m.ball(V(cos(a) * 0.235, 0.68 + sin(a) * 0.235, 0), V(0.16, 0.115, 0.065), rose, turned: a, fine: 9) }
            m.ball(V(0, 0.68, 0.03), V(0.135, 0.135, 0.1), straw)
        case "mushroom":
            m.band(cream, steps: 10, line((0, 0), (0, 0.52)), broad: { 0.15 - 0.045 * $0 }, deep: { 0.13 - 0.04 * $0 }); m.ball(V(0, 0.5, 0), V(0.47, 0.42, 0.34), coral, low: 0)
            for (x, y, r) in [(-0.2, 0.66, 0.07), (0.05, 0.76, 0.085), (0.26, 0.62, 0.06), (-0.02, 0.57, 0.045)] as [(Double, Double, Double)] { let u = x / 0.47, v = (y - 0.5) / 0.42; m.ball(V(x, y, 0.34 * (1 - u * u - v * v).squareRoot()), V(r, r * 0.9, 0.03), cream, fine: 8) }
        case "acorn":
            m.band(straw, steps: 14, line((0, 0.02), (0, 0.66)), broad: { 0.27 * pow(sin(.pi * min(0.62, $0 * 0.6 + 0.02)), 0.6) }, deep: { 0.24 * pow(sin(.pi * min(0.62, $0 * 0.6 + 0.02)), 0.6) })
            m.ball(V(0, 0.58, 0), V(0.34, 0.28, 0.31), violet, low: -0.05); stalk(violet, (0, 0.82), (0.02, 0.92), (0.1, 1), 0.035)
        case "shell":
            for i in 0..<7 { let a = Double(i - 3) * 19 * .pi / 180, l = 0.84 - 0.03 * abs(Double(i - 3)); m.band(i % 2 == 0 ? apricot : cream, z: i % 2 == 0 ? 0 : 0.015, steps: 12, line((0, 0.14), (sin(a) * l, 0.14 + cos(a) * l)), broad: { 0.03 + 0.11 * $0 * ($0 < 0.9 ? 1 : 1 - pow(($0 - 0.9) * 10, 2) * 0.8) }, deep: { 0.05 + 0.07 * sin(.pi * min(1, $0 * 0.95)) }) }
            m.ball(V(0, 0.12, 0.02), V(0.2, 0.09, 0.07), apricot, fine: 8)
        case "feather":
            let quill = bow((-0.3, 0), (-0.14, 0.5), (0.3, 1.02)); m.band(sky, steps: 20, { quill(0.24 + 0.76 * $0) }, broad: { 0.17 * pow(lens(pow($0, 0.8), 0.6), 1) }, deep: { 0.035 * lens($0, 0.4) })
            for i in 0..<6 { let t = 0.36 + Double(i) * 0.1, p = quill(t); for s in [-1.0, 1] { m.band(lagoon, z: 0.034, steps: 5, line((p.x, p.y), (p.x + s * 0.13 + 0.05, p.y + 0.14 - s * 0.05)), broad: { 0.018 * (1 - $0 * 0.5) }, deep: { _ in 0.01 }) } }
            m.band(cream, z: 0.035, steps: 12, { quill($0 * 0.95) }, broad: { 0.022 * (1 - $0 * 0.8) }, deep: { 0.02 * (1 - $0 * 0.6) })
        case "egg":
            m.band(cream, steps: 18, line((0, 0), (0, 0.94)), broad: { 0.36 * pow(sin(.pi * pow($0, 0.86)), 0.62) * (1 - 0.06 * $0) }, deep: { 0.33 * pow(sin(.pi * pow($0, 0.86)), 0.62) })
            for (x, y, r) in [(-0.17, 0.3, 0.06), (0.1, 0.24, 0.045), (0.16, 0.5, 0.07), (-0.1, 0.56, 0.05), (0.03, 0.75, 0.05), (-0.01, 0.41, 0.035)] as [(Double, Double, Double)] { let w = pow(sin(.pi * pow(y / 0.94, 0.86)), 0.62); m.ball(V(x, y, 0.33 * w * max(0, 1 - pow(x / (0.36 * w), 2)).squareRoot()), V(r, r, 0.022), rose, fine: 7) }
        case "drop":
            m.band(lagoon, steps: 20, line((0, 0.03), (0, 1)), broad: { $0 < 0.34 ? 0.33 * pow(sin($0 / 0.34 * .pi / 2), 0.55) : 0.33 * pow(max(0, cos(($0 - 0.34) / 0.66 * .pi / 2)), 1.25) }, deep: { $0 < 0.34 ? 0.28 * pow(sin($0 / 0.34 * .pi / 2), 0.55) : 0.28 * pow(max(0, cos(($0 - 0.34) / 0.66 * .pi / 2)), 1.25) })
            m.band(Two(0xe9f6f2, 0x9ccfd6), z: 0.25, steps: 6, round(0.02, 0.36, 0.2, 150, 205), broad: { 0.035 * lens($0) + 0.004 }, deep: { _ in 0.02 })
        case "snail":
            m.band(straw, steps: 20, { t in t < 0.72 ? (-0.56 + 1.25 * t, 0.075) : (0.34 + 0.18 * sin((t - 0.72) / 0.28 * .pi / 2), 0.075 + 0.36 * (1 - cos((t - 0.72) / 0.28 * .pi / 2))) }, broad: { min(0.085, 0.01 + $0 * 0.3) * ($0 > 0.96 ? 0.8 : 1) }, deep: { min(0.12, 0.02 + $0 * 0.35) })
            for (x, z) in [(0.44, 0.04), (0.6, -0.02)] { stalk(straw, (0.5, 0.45), (x + 0.01, 0.54), (x, 0.66), 0.02, z: z); m.ball(V(x, 0.68, z), V(0.04, 0.04, 0.04), ink, fine: 7) }
            m.ball(V(-0.08, 0.42, 0), V(0.33, 0.33, 0.17), coral); m.band(cream, z: 0.13, steps: 44, { t in let a = (0.1 - t * 2.25) * 2 * .pi, r = 0.035 + 0.235 * t; return (-0.08 + r * cos(a), 0.42 + r * sin(a)) }, broad: { 0.014 + 0.018 * $0 }, deep: { 0.05 - 0.03 * $0 * $0 })
        case "bee":
            for (x, a) in [(-0.1, 0.5), (0.1, 0.1)] { m.ball(V(x - 0.06, 0.8, -0.03), V(0.115, 0.22, 0.03), Two(0xf3f7ff, 0xa8c9ee), turned: a, fine: 9) }
            m.ball(V(0, 0.48, 0), V(0.38, 0.25, 0.23), straw)
            for x in [-0.2, -0.02, 0.15] { let w = (1 - pow(x / 0.38, 2)).squareRoot(); m.band(ink, steps: 14, line((x, 0.48 - 0.252 * w), (x, 0.48 + 0.252 * w)), broad: { 0.06 * min(1, 0.3 + lens($0, 0.3)) }, deep: { 0.262 * w * pow(max(0, sin(.pi * $0)), 0.5) }) }
            m.band(ink, steps: 5, line((-0.35, 0.46), (-0.5, 0.42)), broad: { 0.035 * (1 - $0) + 0.004 }, deep: { 0.035 * (1 - $0) + 0.004 }); eye(0.28, 0.53, 0.155)
            for z in [-0.06, 0.08] { stalk(ink, (0.3, 0.62), (0.36, 0.78), (0.5, 0.78), 0.016, z: z) }
        case "fish":
            for s in [-1.0, 1] { m.band(coral, steps: 9, bow((-0.24, 0.5), (-0.42, 0.5 + s * 0.06), (-0.56, 0.5 + s * 0.27)), broad: { 0.03 + 0.085 * lens(0.15 + $0 * 0.8) }, deep: { 0.05 - 0.03 * $0 }) }
            m.band(coral, steps: 9, bow((0.16, 0.66), (0.0, 0.92), (-0.2, 0.74)), broad: { 0.07 * lens($0) + 0.01 }, deep: { _ in 0.035 }); m.ball(V(0.07, 0.5, 0), V(0.41, 0.25, 0.17), apricot)
            for x in [-0.08, 0.1] { let w = (1 - pow((x - 0.07) / 0.41, 2)).squareRoot(); m.band(cream, steps: 12, round(x - 0.5, 0.5, 0.5, -asin(0.245 * w / 0.5) * 180 / .pi, asin(0.245 * w / 0.5) * 180 / .pi), broad: { 0.045 * min(1, 0.3 + lens($0, 0.3)) }, deep: { 0.19 * w * pow(max(0, sin(.pi * $0)), 0.5) }) }
            eye(0.31, 0.56, 0.125, 0.05)
        case "flame":
            func lick(_ c: Two, _ k: Double, _ z: Double) { m.band(c, z: z, steps: 22, { t in (0.1 * k * sin(t * 4.4) * (0.3 + t), 0.02 + k * 0.99 * t) }, broad: { let t = $0; return k * (t < 0.3 ? 0.33 * pow(sin(t / 0.3 * .pi / 2), 0.55) : 0.33 * pow(max(0, cos((t - 0.3) / 0.7 * .pi / 2)), 1.15)) }, deep: { let t = $0; return k * (t < 0.3 ? 0.2 * pow(sin(t / 0.3 * .pi / 2), 0.55) : 0.2 * pow(max(0, cos((t - 0.3) / 0.7 * .pi / 2)), 1.15)) }) }
            lick(coral, 1, 0); lick(straw, 0.62, 0.11); lick(cream, 0.32, 0.19)
            m.band(coral, steps: 9, bow((0.18, 0.3), (0.38, 0.4), (0.31, 0.66)), broad: { 0.085 * (1 - $0) + 0.008 }, deep: { 0.08 * (1 - $0) + 0.008 })
        default: return nil
        }
        return m
    }

    /// Where a foot has been, or a hand: flat in the grass, its toes along +z.
    static let print: Clay = {
        var m = Clay(); let c = Two(0x3f8468, 0x245c50); m.ball(V(0, 0.03, -0.12), V(0.3, 0.05, 0.3), c, fine: 9); for (x, z) in [(-0.27, 0.27), (0, 0.38), (0.27, 0.27)] { m.ball(V(x, 0.03, z), V(0.105, 0.05, 0.14), c, fine: 7) }; return m
    }()
    /// A nest: a bowl, its rim at 1. ours, theirs: how far its left and its right side are built, 0 to 1. Each grows from the back round to the front, and where the other one's still
    /// has to come it is open. laid: how many handfuls each player has put on top, and how high above it their last one still is.
    static func nest(_ ours: Double, _ theirs: Double, laid: (Int, Int) = (0, 0), falls: (Double, Double) = (0, 0)) -> Clay {
        var m = Clay(), r = MorrowBeasts.Chance(11); let old = Two(0xe9b04e, 0x9c5a3c), colors = [straw, old, cream, straw, old, straw, cream, straw, old, straw, leaf]
        // What lies in its middle, this way and that, and the more of it there is the less grass comes through.
        for i in 0..<46 { let a = r.next(0, 6.283), d = 0.62 * r.next().squareRoot(), b = r.next(0, 3.14), l = r.next(0.2, 0.4), y = r.next(0.03, 0.09), p = V(cos(a) * d, y, sin(a) * d), w = V(cos(b) * l, 0, sin(b) * l); if Double(i) / 46 < (p.x < 0 ? ours : theirs) * 1.3 { m.straw(p - w, p + V(0, 0.04, 0), p + w, 0.026, colors[i % 11]) } }
        // Its wall: layer upon layer, each a little further out, and every straw a little askew. Some stick out.
        let many = 330; for i in 0..<many {
            let up = Double(i) / Double(many), from = r.next(0, 6.283), long = r.next(0.35, 0.95), thick = r.next(-1, 1), out = 0.7 + 0.2 * up.squareRoot() + 0.13 * thick * (1 - 0.35 * up), y = 0.03 + 0.4 * up * (1 - 0.25 * thick * thick), tilt = r.next(-0.07, 0.09), stray = r.next() < 0.1 ? r.next(0.08, 0.24) : 0.015, c = colors[Int(r.next() * 11) % 11]
            let mid = from + long / 2, done = cos(mid) < 0 ? ours : theirs, gone = abs(atan2(sin(mid + .pi / 2), cos(mid + .pi / 2))); if gone > done * 3.5 || (done < 0.9 && up > 0.35 + 0.9 * done - gone * 0.16) { continue }
            func at(_ a: Double, _ o: Double, _ h: Double) -> V { V(cos(a) * o, max(0.02, h), sin(a) * o) }
            m.straw(at(from, out + stray, y - tilt), at(from + long / 2, out / cos(long / 2), y + 0.02), at(from + long, out + stray * 0.4, y + tilt), r.next(0.02, 0.031), c)
        }
        // What was laid on it by hand: a few straws at a time, on one's own side, and they stick out as they fell.
        for (side, n, high) in [(-1.0, laid.0, falls.0), (1.0, laid.1, falls.1)] {
            var r = MorrowBeasts.Chance(side < 0 ? 23 : 29)
            for k in 0..<min(n, Self.handfuls) { let turn = r.next(-1, 1); for j in 0..<5 {
                let a = turn * 0.95 + r.next(-0.35, 0.35), d = r.next(0.72, 0.98), p = V(side * cos(a) * d, 0.34 + r.next(0, 0.12), sin(a) * d), b = a + r.next(0.7, 2.4), l = r.next(0.22, 0.42), w = V(cos(b) * side * l, r.next(-0.1, 0.12), sin(b) * l), up = V(0, k == min(n, Self.handfuls) - 1 ? high * (1 + 0.25 * Double(j)) : 0, 0)
                m.straw(p - w + up, p + V(0, 0.05, 0) + up, p + w + up, r.next(0.022, 0.032), colors[(k * 5 + j) % 11])
            } }
        }
        return m
    }
    /// More of them don't stay on it.
    static let handfuls = 7
}
