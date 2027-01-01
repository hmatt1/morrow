// One wind for grass, tree and clouds. `at` says the same as `wind_at` in Look.h tells the grass there.
import Foundation

public struct Wind: Sendable {
    public struct Kind: Codable, Sendable { public var angle, strength, speed, scale: Double }
    /// Somebody sends a wind from here, that way. It runs over the land for five seconds.
    public struct Gust: Sendable { var x, z, dx, dz, power: Double, age = 0.0 }
    static let gustsAtOnce = 3, pushers = 6

    public let kind: Kind
    private(set) var t = 0.0, now = 0.0, gusts: [Gust] = []
    /// Which way it blows, and how far the air has come since the beginning.
    public private(set) var way = (x: 1.0, z: 0.0), moved = (x: 0.0, z: 0.0)
    /// What moves plants aside: x, y, z, radius.
    public var push: [SIMD4<Double>] = []
    /// How much it holds its breath, 0 to 1: while somebody holds an egg.
    var hush = 0.0

    public init(_ kind: Kind) { self.kind = kind }

    public mutating func gust(x: Double, z: Double, dx: Double, dz: Double, power: Double = 1) {
        let l = max((dx * dx + dz * dz).squareRoot(), 1e-9)
        gusts.insert(Gust(x: x, z: z, dx: dx / l, dz: dz / l, power: power), at: 0)
        if gusts.count > Self.gustsAtOnce { gusts.removeLast() }
    }

    public mutating func step(_ dt: Double) {
        t += dt
        let a = kind.angle + 0.35 * wander(t * 0.07, 3)
        now = kind.strength * (0.75 + 0.45 * wander(t * 0.13, 5)) * (1 - 0.8 * hush)
        way = (cos(a), sin(a))
        moved.x += way.x * dt * kind.speed; moved.z += way.z * dt * kind.speed
        for i in gusts.indices { gusts[i].age += dt }
        gusts.removeAll { $0.age >= 5 }
    }

    private func noise(_ x: Double, _ y: Double) -> Double {
        let i = x.rounded(.down), j = y.rounded(.down), s = { (v: Double) in v * v * (3 - 2 * v) }, u = s(x - i), v = s(y - j)
        return (hash(i, j) * (1 - u) + hash(i + 1, j) * u) * (1 - v) + (hash(i, j + 1) * (1 - u) + hash(i + 1, j + 1) * u) * v
    }

    public func at(_ x: Double, _ z: Double) -> (x: Double, z: Double) {
        let n = noise((x - moved.x) * kind.scale, (z - moved.z) * kind.scale), k = now * (0.35 + 1.3 * n * n)
        var w = (x: way.x * k, z: way.z * k)
        for g in gusts {
            let px = x - g.x, pz = z - g.z, along = px * g.dx + pz * g.dz, off = -px * g.dz + pz * g.dx, q = (along - g.age * 9) / 2.6, side = off / (3 + along * 0.25)
            guard along > -2 else { continue }
            let p = g.power * clamp(1 - g.age / 5) * exp(-(q * q) * (q > 0 ? 3 : 0.35)) * exp(-side * side)
            w.x += g.dx * p; w.z += g.dz * p
        }
        return w
    }

    /// What the shaders are told.
    func tell(_ f: inout Frame) {
        f.wind = SIMD4(Float(way.x), Float(way.z), Float(now), Float(kind.scale))
        f.wind_moved = SIMD4(Float(moved.x), Float(moved.z), Float(t), 0)
        func gust(_ i: Int) -> (SIMD4<Float>, SIMD4<Float>) {
            guard i < gusts.count else { return (.zero, [1, 0, 0, 0]) }
            let g = gusts[i]
            return (SIMD4(Float(g.x), Float(g.z), Float(g.age * 9), Float(g.power * clamp(1 - g.age / 5) * clamp(g.age * 6))), SIMD4(Float(g.dx), Float(g.dz), 0, 0))
        }
        (f.gust.0, f.gust_way.0) = gust(0); (f.gust.1, f.gust_way.1) = gust(1); (f.gust.2, f.gust_way.2) = gust(2)
        func aside(_ i: Int) -> SIMD4<Float> { i < push.count ? SIMD4<Float>(push[i]) : [0, -99, 0, 0] }
        f.push = (aside(0), aside(1), aside(2), aside(3), aside(4), aside(5))
    }
}
