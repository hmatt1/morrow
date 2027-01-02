// What the air carries, and what hangs in it: seeds, a few birds far off, and a blanket on the lowest bough. wild/kit/small.js and base/cloth.js of
// the web version. Where the numbers come from chance, only their kind is the same there.
import Foundation

/// How somebody feels, as far as the sky of Wind country shows it. 0 to 1 each, and all of it from what life says.
public struct Mood: Sendable, Equatable { public var fear = 0.0, glad = 0.0, low = 0.0; public init() {} }

struct Air: Sendable {
    private struct Seed { var at = V3.zero, size: Double, lost = true }
    private struct Bird { var at = V3.zero, turn = Turn(), size = V3.one, r, a, h, v: Double }
    private static let reach = 8.0, high = 3.6, away = 20.0
    private var chance = Chance(7), seeds: [Seed] = [], birds: [Bird] = [], t = 0.0, up = 0.0, near = 0.0, sits = 0.0
    /// Where the one that waits with somebody sits, hopping round a little now and then.
    private(set) var sat: V3?
    /// Which way it looks. heading: that of whom it sits on.
    func looks(_ heading: Double) -> Turn { Turn(axis: V3(0, 1, 0), angle: heading + 0.9 * sin((t * 0.7).rounded(.down) * 2.4)) }
    static let seedCount = 44, birdCount = 6

    init() {
        for _ in 0..<Self.seedCount { seeds.append(Seed(size: chance.next(0.6, 1.3))) }
        for _ in 0..<Self.birdCount { birds.append(Bird(r: chance.next(8, 18), a: chance.next(0, 6), h: chance.next(3.4, 7), v: chance.next(0.35, 0.6))) }
    }

    /// round: whom we look at. size: how tall they are. back: where on them a bird would sit.
    mutating func step(_ dt: Double, _ land: Land, _ wind: Wind, round c: V3, size: Double, back: V3, mood: Mood, hour: Double) {
        t += dt
        for i in seeds.indices {
            var p = seeds[i].at; let w = wind.at(p.x, p.z), y = land.y(p.x, p.z)
            p.x += w.x * dt * 3.6; p.z += w.z * dt * 3.6; p.y += (0.12 * wander(t * 0.6, Double(i)) + max(0, (w.x * w.x + w.z * w.z).squareRoot() - 0.5) * 1.1 - 0.05) * dt
            if p.y < y + 0.3 { p.y += dt * 0.4 }
            let dx = p.x - c.x, dz = p.z - c.z
            if seeds[i].lost || p.y > y + Self.high + 1 || p.y < y - 0.1 || dx * dx + dz * dz > Self.reach * Self.reach * 1.69 { // it is gone, and another one comes with the wind
                seeds[i].lost = false; let back = chance.next(0, Self.reach)
                p.x = c.x - wind.way.x * back + chance.next(-1, 1) * Self.reach * 0.8; p.z = c.z - wind.way.z * back + chance.next(-1, 1) * Self.reach * 0.8; p.y = land.y(p.x, p.z) + chance.next(0.4, Self.high)
            }
            seeds[i].at = p
        }
        sat = sits > 0.93 ? back + V3(0, max(0, sin(min(1, (t * 0.7 - (t * 0.7).rounded(.down)) * 5) * .pi)) * 0.03, 0) : nil
        // Glad, and the birds come near and go round above it. Afraid, and all of them are up and gone. Poorly or alone, and one stays: it comes down on
        // its back, and waits with it.
        let fear = smooth(0.3, 0.7, mood.fear); up = toward(up, fear, fear > up ? 1.1 : 0.25, dt); near = toward(near, mood.glad * (1 - fear), 0.5, dt); sits = toward(sits, mood.low > 0.45 && fear < 0.2 && hour < 0.7 ? 1 : 0, 0.55, dt)
        for i in birds.indices {
            var b = birds[i]; let n = Double(i), was = b.at; b.a += dt * b.v
            let x = c.x + sin(b.a) * b.r - 1, z = c.z - Self.away + cos(b.a * 1.3) * b.r * 0.7; b.at = V3(x, land.y(x, z) + b.h + sin(b.a * 2.1) * 1.1, z); b.size = .one
            b.at.y += up * (9 + n * 2); b.at.z -= up * (26 + n * 4)
            if near > 0.01 {
                let a = t * (0.75 + n * 0.07) + n * 1.05, r = 0.75 + size * 0.55 + 0.25 * sin(n * 2.3 + t * 0.4), to = V3(c.x + sin(a) * r, c.y + size * 1.15 + 0.75 + 0.16 * n + 0.25 * sin(t * 0.9 + n), c.z + cos(a) * r)
                b.at += (to - b.at) * (near * (1 - up)); b.size = .one * (1 - 0.35 * near)
            }
            if i == 0, sits > 0.01 { b.at += (back - b.at) * smooth(0, 1, sits); if sits > 0.93 { b.size = .zero } }
            let d = b.at - was
            if dot(d, d) > 1e-8, was != .zero {
                b.turn = Turn(axis: V3(0, 1, 0), angle: atan2(d.x, d.z)) * Turn(axis: V3(1, 0, 0), angle: -atan2(d.y, (d.x * d.x + d.z * d.z).squareRoot())) * Turn(axis: V3(0, 0, 1), angle: -0.5 * cos(b.a * 1.3))
            }
            birds[i] = b
        }
    }
    /// Where each is and how large, for the graphics card. Nothing floats right before the lens.
    func drawnSeeds(_ eye: V3) -> [F4] { seeds.map { F4(Float($0.at.x), Float($0.at.y), Float($0.at.z), Float($0.size * clamp((length($0.at - eye) - 1) / 2.5))) } }
    /// Three rows each: where, and how far its wings are open; its turn; how large, which one, and how much it beats them.
    func drawnBirds(_ hour: Double) -> [F4] {
        hour >= 0.7 ? [] : birds.enumerated().flatMap { i, b in [F4(Float(b.at.x), Float(b.at.y), Float(b.at.z), Float(b.size.x)), F4(b.turn.v), F4(Float(b.size.y), Float(i), 1, 0)] }
    }
}

/// A square of cloth, hung up by its upper edge. It is drawn from both sides.
struct Cloth: Sendable {
    static let n = 13, side = 1.15
    private var p: [V3], o: [V3]
    private let pins: [V3]

    /// Between two places on a bough, a little slack.
    init(from a: V3, to b: V3) {
        let n = Self.n, d = Self.side / Double(n - 1)
        pins = (0..<n).map { i in let t = Double(i) / Double(n - 1), q = a + (b - a) * t; return V3(q.x, q.y - 0.05 * sin(t * 3.14) - 0.06, q.z) }
        p = (0..<(n * n)).map { [pins] k in let q = pins[k % n]; return V3(q.x, q.y + 0.05 * sin(Double(k % n) / Double(n - 1) * 3.14) + 0.06 - Double(k / n) * d, q.z) }; o = p
    }
    /// wind: how hard it is pushed to x and to z.
    mutating func step(_ dt: Double, wind: (x: Double, z: Double)) {
        let n = Self.n, d = Self.side / Double(n - 1), h = min(dt, 1 / 40) / 2, force = V3(wind.x * 9, -8, wind.z * 9) * (h * h), pins = pins
        p.withUnsafeMutableBufferPointer { p in o.withUnsafeMutableBufferPointer { o in
            func tie(_ a: Int, _ b: Int, _ l: Double, _ soft: Double) { let v = p[b] - p[a], q = max(length(v), 1e-6), m = v * ((q - l) / q * 0.5 * soft); p[a] += m; p[b] -= m }
            for _ in 0..<2 {
                for k in 0..<(n * n) { let v = ((p[k] - o[k]) * 0.975).clamped(lowerBound: V3(repeating: -0.12), upperBound: V3(repeating: 0.12)); o[k] = p[k]; p[k] += v + force }
                for _ in 0..<5 {
                    for j in 0..<n { for i in 0..<n {
                        let k = j * n + i; if i < n - 1 { tie(k, k + 1, d, 1) }; if j < n - 1 { tie(k, k + n, d, 1) }
                        if i < n - 1, j < n - 1 { tie(k, k + n + 1, d * 1.414, 0.5); tie(k + 1, k + n, d * 1.414, 0.5) }
                        if i < n - 2 { tie(k, k + 2, d * 2, 0.16) }; if j < n - 2 { tie(k, k + 2 * n, d * 2, 0.16) }
                    } }
                    for i in 0..<n { p[i] = pins[i] }
                }
            }
        } }
    }
    /// Its corners as they hang now. Where a color would be it says where on the cloth that is.
    var corners: [Vertex] {
        let n = Self.n; var l = Mesh.sheet(n).vertices; func at(_ i: Int, _ j: Int) -> V3 { p[min(max(j, 0), n - 1) * n + min(max(i, 0), n - 1)] }
        for j in 0..<n { for i in 0..<n { l[j * n + i].p = p[j * n + i]; l[j * n + i].n = normalize(cross(at(i, j - 1) - at(i, j + 1), at(i - 1, j) - at(i + 1, j))) } }
        return l
    }
    var middle: V3 { p[p.count / 2] }
    /// All of it as it hangs, for whoever takes it down. And how far off it is along a ray, if that meets it.
    var points: [V3] { p }
    func hit(_ eye: V3, _ ray: V3) -> Double? { p.compactMap { q in let t = dot(q - eye, ray); return t > 0 && length(eye + ray * t - q) < Self.side / Double(Self.n - 1) * 1.2 ? t : nil }.min() }
    /// How far its lowest corner hangs from where it is fastened, for a test.
    var fall: Double { pins[0].y - p[(Self.n - 1) * Self.n].y }
}

extension Mesh {
    /// n by n corners of something soft, without a place yet.
    static func sheet(_ n: Int) -> Mesh {
        var m = Mesh(); let w = UInt32(n)
        for k in 0..<(n * n) { var v = Vertex(.zero, V3(0, 0, 1)); v.r = Float(k % n) / Float(n - 1); v.g = 1 - Float(k / n) / Float(n - 1); m.vertices.append(v) }
        for j in 0..<(w - 1) { for i in 0..<(w - 1) { let a = j * w + i; m.indices += [a, a + w, a + 1, a + w, a + w + 1, a + 1] } }
        return m
    }
    /// The same bird near by, when it sits on somebody's back.
    static let sitting: Mesh = {
        let round = sphere(1, 14, 10); func ball(_ x: Double, _ y: Double, _ z: Double, _ lit: String, _ dim: String, at: V3, turnX: Double = 0) -> Mesh { round.two(lit, dim, at: at, turnX: turnX, size: V3(x, y, z)) }
        let blue = "#1f6f72", dark = "#123f52", light = "#fff1d6"
        return together([ball(0.062, 0.058, 0.086, blue, dark, at: V3(0, 0.056, 0), turnX: -0.35), ball(0.05, 0.044, 0.05, light, "#e0a690", at: V3(0, 0.048, 0.034)), ball(0.042, 0.04, 0.042, blue, dark, at: V3(0, 0.128, 0.056)),
            limb([V3(0, 0, -0.025), V3(0, 0, 0), V3(0, 0, 0.025)], 0.014, 0.001, n: 2, around: 6, knots: 0).two("#f7983a", "#a1423c", at: V3(0, 0.122, 0.112)),
            block([(-0.022, -0.006), (0.022, -0.006), (0.022, 0.006), (-0.022, 0.006)], deep: 0.065).two(blue, dark, at: V3(0, 0.05, -0.122), turnX: 0.3)]
            + [-1, 1].map { ball(0.0075, 0.0085, 0.0075, light, light, at: V3($0 * 0.033, 0.135, 0.08)) })
    }()
    /// A bird of two folds, seen from far off.
    static let bird: Mesh = {
        let c: [V3] = [V3(0, 0, 0.2), V3(-0.05, 0, -0.05), V3(0.05, 0, -0.05), V3(0, 0, -0.05), V3(-0.07, 0, -0.32), V3(-0.015, 0, -0.1), V3(0, 0, -0.05), V3(0.015, 0, -0.1), V3(0.07, 0, -0.32),
            V3(0.02, 0, 0.09), V3(0.03, 0, -0.04), V3(0.5, 0, -0.16), V3(-0.02, 0, 0.09), V3(-0.5, 0, -0.16), V3(-0.03, 0, -0.04)]
        var m = Mesh(); m.vertices = c.map { Vertex($0, V3(0, 1, 0)) }; m.indices = c.indices.map(UInt32.init); return m
    }()
    static let seed: Mesh = { var m = sphere(0.02, 7, 5); for i in m.vertices.indices { m.vertices[i].p *= V3(1.3, 0.7, 1.3) }; return m }()
}
